class_name FighterInput
extends RefCounted

## Gerenciador de inputs, buffer de comandos e detecção de combinações por jogador.
## Converte entradas brutas (D-Pad, Analógico ou Teclado) em direções relativas ao oponente
## e avalia comandos declarativos ordenados por prioridade.

enum RelDir {
	NEUTRAL,
	FORWARD,
	BACK,
	UP,
	DOWN,
	UP_FORWARD,
	UP_BACK,
	DOWN_FORWARD,
	DOWN_BACK,
}

enum AirState {
	ANY,
	GROUNDED,
	AIRBORNE,
}

const BASE_ACTIONS: Array[String] = [
	"left",
	"right",
	"up",
	"down",
	"high_punch",
	"low_punch",
	"high_kick",
	"low_kick",
	"block",
	"run",
	"start",
	"select",
]

const DOWN_DIRS: Array[int] = [RelDir.DOWN, RelDir.DOWN_FORWARD, RelDir.DOWN_BACK]
const BACK_DIRS: Array[int] = [RelDir.BACK]
const FORWARD_DIRS: Array[int] = [RelDir.FORWARD]

var player_id: int = 1
var buffer_window_sec: float = 0.28
var simultaneous_window_sec: float = 0.08

var _elapsed_time: float = 0.0
var _raw_dir: Vector2i = Vector2i.ZERO
var _rel_dir: RelDir = RelDir.NEUTRAL
var _commands: Array[Dictionary] = []
var _history: Array[Dictionary] = []
var _last_action_press_time: Dictionary = {}
var _prev_pressed: Dictionary = {}
var _just_pressed_this_tick: Dictionary = {}
var _just_released_this_tick: Dictionary = {}


func _init(p_player_id: int = 1) -> void:
	player_id = p_player_id


## Retorna o nome padronizado da ação no InputMap (ex.: "p1_high_punch", "p2_block").
func action_name(base_action: String) -> String:
	return "p%d_%s" % [player_id, base_action]


func is_pressed(base_action: String) -> bool:
	var full_name := action_name(base_action)
	if not InputMap.has_action(full_name):
		return false
	return Input.is_action_pressed(full_name)


func is_just_pressed(base_action: String) -> bool:
	if _just_pressed_this_tick.has(base_action):
		return bool(_just_pressed_this_tick[base_action])
	var full_name := action_name(base_action)
	if not InputMap.has_action(full_name):
		return false
	return Input.is_action_just_pressed(full_name)


func is_just_released(base_action: String) -> bool:
	if _just_released_this_tick.has(base_action):
		return bool(_just_released_this_tick[base_action])
	var full_name := action_name(base_action)
	if not InputMap.has_action(full_name):
		return false
	return Input.is_action_just_released(full_name)


## Atualiza o estado direcional e o buffer de inputs no frame físico atual.
func update(delta: float, facing_direction: int) -> void:
	_elapsed_time += delta

	var h := 0
	if is_pressed("right") and not is_pressed("left"):
		h = 1
	elif is_pressed("left") and not is_pressed("right"):
		h = -1

	var v := 0
	if is_pressed("down") and not is_pressed("up"):
		v = 1
	elif is_pressed("up") and not is_pressed("down"):
		v = -1

	_raw_dir = Vector2i(h, v)
	_rel_dir = to_relative_direction(_raw_dir, facing_direction)

	var just_pressed_actions: Array[String] = []
	for base_act in BASE_ACTIONS:
		var now_pressed := is_pressed(base_act)
		var prev_pressed := bool(_prev_pressed.get(base_act, false))
		var edge_pressed := now_pressed and not prev_pressed
		var edge_released := not now_pressed and prev_pressed

		_just_pressed_this_tick[base_act] = edge_pressed
		_just_released_this_tick[base_act] = edge_released
		_prev_pressed[base_act] = now_pressed

		if edge_pressed:
			just_pressed_actions.append(base_act)
			_last_action_press_time[base_act] = _elapsed_time

	_history.append({
		"time": _elapsed_time,
		"raw_dir": _raw_dir,
		"rel_dir": _rel_dir,
		"just_pressed": just_pressed_actions,
	})

	var cutoff := _elapsed_time - buffer_window_sec
	while not _history.is_empty() and _history[0]["time"] < cutoff:
		_history.pop_front()


func get_horizontal_axis() -> int:
	return _raw_dir.x


func get_vertical_axis() -> int:
	return _raw_dir.y


func get_raw_direction() -> Vector2i:
	return _raw_dir


func get_relative_direction() -> RelDir:
	return _rel_dir


static func to_relative_direction(raw_dir: Vector2i, facing_direction: int) -> RelDir:
	var dir_forward_sign := 1 if facing_direction >= 0 else -1
	var rel_x := raw_dir.x * dir_forward_sign
	var rel_y := raw_dir.y

	if rel_y < 0:
		if rel_x > 0:
			return RelDir.UP_FORWARD
		if rel_x < 0:
			return RelDir.UP_BACK
		return RelDir.UP
	elif rel_y > 0:
		if rel_x > 0:
			return RelDir.DOWN_FORWARD
		if rel_x < 0:
			return RelDir.DOWN_BACK
		return RelDir.DOWN
	else:
		if rel_x > 0:
			return RelDir.FORWARD
		if rel_x < 0:
			return RelDir.BACK
		return RelDir.NEUTRAL


## Registra um comando escalonável na tabela de prioridade.
## Campos suportados:
## - id: String (obrigatório) -> nome do golpe/comando (ex.: "sweep", "uppercut")
## - actions: Array[String] -> ações exigidas no disparo (ex.: ["low_kick"] ou ["high_punch", "high_kick"])
## - required_dirs: Array[int] -> RelDir aceitos no momento do golpe (vazio = qualquer direção)
## - sequence: Array[int] -> sequência direcional no buffer antes do botão (ex.: [RelDir.DOWN, RelDir.DOWN_FORWARD, RelDir.FORWARD])
## - air_state: int -> AirState.GROUNDED, AirState.AIRBORNE ou AirState.ANY
## - priority: int -> maior prioridade vence em caso de empate (combinações > básicos)
func register_command(command: Dictionary) -> void:
	var entry := {
		"id": String(command.get("id", "")),
		"actions": command.get("actions", []),
		"action_mode": String(command.get("action_mode", "all")), ## "all" (simultâneo) ou "any" (qualquer um dos botões)
		"required_dirs": command.get("required_dirs", []),
		"sequence": command.get("sequence", []),
		"air_state": int(command.get("air_state", AirState.ANY)),
		"air_diagonal_only": bool(command.get("air_diagonal_only", false)),
		"priority": int(command.get("priority", 100)),
	}
	if entry["id"].is_empty():
		return

	unregister_command(entry["id"])
	_commands.append(entry)
	_commands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["priority"] > b["priority"]
	)


func register_commands(commands: Array[Dictionary]) -> void:
	for cmd in commands:
		register_command(cmd)


func unregister_command(command_id: String) -> void:
	for i in range(_commands.size() - 1, -1, -1):
		if _commands[i]["id"] == command_id:
			_commands.remove_at(i)


func clear_commands() -> void:
	_commands.clear()


## Avalia todos os comandos registrados por prioridade e retorna o id do primeiro correspondente (ou "").
func poll_command(is_grounded: bool, is_diagonal_air: bool = false) -> String:
	for cmd in _commands:
		if _matches_command(cmd, is_grounded, is_diagonal_air):
			return cmd["id"]
	return ""


func _matches_command(cmd: Dictionary, is_grounded: bool, is_diagonal_air: bool) -> bool:
	var air_req: int = cmd["air_state"]
	if air_req == AirState.GROUNDED and not is_grounded:
		return false
	if air_req == AirState.AIRBORNE and is_grounded:
		return false
	if bool(cmd.get("air_diagonal_only", false)) and (is_grounded or not is_diagonal_air):
		return false

	var required_dirs: Array = cmd["required_dirs"]
	if not required_dirs.is_empty() and not (_rel_dir in required_dirs):
		return false

	var sequence: Array = cmd["sequence"]
	if not sequence.is_empty() and not _matches_direction_sequence(sequence):
		return false

	var actions: Array = cmd["actions"]
	if actions.is_empty():
		return false

	if String(cmd.get("action_mode", "all")) == "any":
		for act in actions:
			if is_just_pressed(String(act)):
				return true
		return false

	# Modo "all": pelo menos uma ação acabou de ser pressionada e todas estão ativas na janela
	var any_just_pressed := false
	for act in actions:
		var act_str := String(act)
		if is_just_pressed(act_str):
			any_just_pressed = true
		elif not _was_recently_pressed_or_held(act_str):
			return false

	return any_just_pressed


func _was_recently_pressed_or_held(base_action: String) -> bool:
	if is_pressed(base_action):
		return true
	if _last_action_press_time.has(base_action):
		return (_elapsed_time - float(_last_action_press_time[base_action])) <= simultaneous_window_sec
	return false


func _matches_direction_sequence(sequence: Array) -> bool:
	if _history.is_empty():
		return false

	var seq_idx := sequence.size() - 1
	for i in range(_history.size() - 1, -1, -1):
		var dir_in_frame: int = _history[i]["rel_dir"]
		if dir_in_frame == int(sequence[seq_idx]):
			seq_idx -= 1
			if seq_idx < 0:
				return true
	return false


## Utilitário opcional para reatribuir dinamicamente qual controle físico pertence a P1 ou P2 em tempo de execução.
static func rebind_player_joypad(target_player_id: int, new_device_id: int) -> void:
	var prefix := "p%d_" % target_player_id
	for base_act in BASE_ACTIONS:
		var full_name := prefix + base_act
		if not InputMap.has_action(full_name):
			continue
		for ev in InputMap.action_get_events(full_name):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				ev.device = new_device_id
