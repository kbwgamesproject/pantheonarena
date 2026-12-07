class_name FighterAI
extends RefCounted

## Controlador de IA para lutadores controlados pela CPU em 3 níveis de dificuldade:
## - NORMAL: primeiros 5 lutadores do modo Arcade
## - HARD: demais lutadores do Arcade antes do Boss
## - BOSS: IA específica e mais agressiva/reativa para Pan

enum Difficulty {
	NORMAL,
	HARD,
	BOSS,
}

var difficulty: int = Difficulty.NORMAL

var h_dir: int = 0
var v_dir: int = 0
var want_block: bool = false
var want_run: bool = false
var want_jump: bool = false
var queued_command: String = ""

var _command_ttl: float = 0.0
var _decision_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _block_hold_timer: float = 0.0
var _block_crouch: bool = false
var _air_attack_armed: bool = false
var _air_attack_choice: String = "flying_kick"
var _last_opp_was_attacking: bool = false
var _consecutive_punch_hits: int = 0
var _punch_pressure_timer: float = 0.0
var _pending_anti_punch: bool = false
var _last_hit_attack_id: String = ""
var _rng := RandomNumberGenerator.new()


func _init(p_difficulty: int = Difficulty.NORMAL) -> void:
	difficulty = p_difficulty
	_rng.randomize()


func set_difficulty(new_difficulty: int) -> void:
	difficulty = clampi(new_difficulty, Difficulty.NORMAL, Difficulty.BOSS)


func reset() -> void:
	h_dir = 0
	v_dir = 0
	want_block = false
	want_run = false
	want_jump = false
	queued_command = ""
	_command_ttl = 0.0
	_decision_timer = 0.05
	_attack_cooldown = 0.15
	_block_hold_timer = 0.0
	_block_crouch = false
	_air_attack_armed = false
	_last_opp_was_attacking = false
	_consecutive_punch_hits = 0
	_punch_pressure_timer = 0.0
	_pending_anti_punch = false
	_last_hit_attack_id = ""


func on_hit_taken(hit_data: Dictionary, was_blocked: bool) -> void:
	_last_opp_was_attacking = false
	var atk_id := String(hit_data.get("attack_id", ""))
	var is_punch := (atk_id == "high_punch" or atk_id == "low_punch" or atk_id == "crouch_punch")

	if was_blocked:
		_consecutive_punch_hits = 0
		_pending_anti_punch = false
		_decision_timer = 0.0
		return

	if is_punch:
		_consecutive_punch_hits += 1
		_punch_pressure_timer = 1.2
		_last_hit_attack_id = atk_id
		_decision_timer = 0.0
		_attack_cooldown = 0.0

		var react_chance := 0.45
		match difficulty:
			Difficulty.NORMAL:
				react_chance = 0.45 if _consecutive_punch_hits == 1 else (0.88 if _consecutive_punch_hits == 2 else 0.98)
			Difficulty.HARD:
				react_chance = 0.75 if _consecutive_punch_hits == 1 else (0.95 if _consecutive_punch_hits == 2 else 1.0)
			Difficulty.BOSS:
				react_chance = 0.90 if _consecutive_punch_hits == 1 else 1.0

		if _rng.randf() <= react_chance:
			_pending_anti_punch = true
	else:
		_consecutive_punch_hits = 0
		_pending_anti_punch = false
		if difficulty >= Difficulty.HARD:
			_decision_timer = minf(_decision_timer, 0.06)


func consume_jump() -> bool:
	var j := want_jump
	want_jump = false
	return j


func consume_command(grounded: bool, is_diagonal_air: bool) -> String:
	if queued_command.is_empty():
		return ""
	var cmd := queued_command
	var is_flying := (cmd == "flying_kick" or cmd == "flying_punch")
	if grounded and is_flying:
		return ""
	if not grounded:
		if is_diagonal_air and not is_flying:
			return ""
		if not is_diagonal_air and is_flying:
			return ""
	queued_command = ""
	_command_ttl = 0.0
	return cmd


func update(fighter: Node, opponent: Node, delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_decision_timer = maxf(0.0, _decision_timer - delta)
	if _punch_pressure_timer > 0.0:
		_punch_pressure_timer -= delta
		if _punch_pressure_timer <= 0.0:
			_consecutive_punch_hits = 0

	if _command_ttl > 0.0:
		_command_ttl -= delta
		if _command_ttl <= 0.0:
			queued_command = ""

	if opponent == null or not is_instance_valid(opponent):
		_clear_intent()
		return

	# Não continua atacando adversário já derrotado (KO = 13, VICTORY = 14)
	var opp_state: int = int(opponent.get("current_state"))
	if opp_state == 13 or opp_state == 14:
		_clear_intent()
		return

	var dx: float = opponent.global_position.x - fighter.global_position.x
	var dist := absf(dx)
	var to_opp := 1 if dx >= 0.0 else -1
	var opp_airborne: bool = not opponent.is_on_floor()

	# No ar durante salto diagonal/vertical, decide o momento do golpe aéreo
	if not fighter.is_on_floor():
		want_block = false
		want_run = false
		want_jump = false
		if _air_attack_armed and fighter.velocity.y > -260.0 and dist <= 220.0:
			_queue_attack(_air_attack_choice, 0.22)
			_air_attack_armed = false
		return

	_air_attack_armed = false

	# Mantém bloqueio por alguns frames para defender golpes multi-frame
	if _block_hold_timer > 0.0:
		_block_hold_timer -= delta
		want_block = true
		h_dir = 0
		v_dir = 1 if _block_crouch else 0
		want_run = false
		return

	want_block = false

	# Reação imediata ao sair de hitstun por soco conectado
	if _pending_anti_punch:
		_pending_anti_punch = false
		if _executar_reacao_anti_soco(dist, to_opp):
			return

	# Reflexo defensivo avaliado uma vez quando o oponente entra no alcance de ataque
	var threat_dist := 230.0 if opp_airborne else 175.0
	var opp_in_threat: bool = (opp_state == 9) and dist <= threat_dist # State.ATTACK
	if opp_in_threat and not _last_opp_was_attacking:
		if _tentar_iniciar_defesa(opponent, opp_airborne):
			_last_opp_was_attacking = true
			return
	_last_opp_was_attacking = opp_in_threat

	# Contra-ataque imediato ao ver oponente em recuperação ou pulando perto (Hard / Boss)
	if opp_airborne and dist <= 165.0 and _attack_cooldown <= 0.0 and _decision_timer <= 0.0:
		if _tentar_antiaereo(opponent):
			return

	if _decision_timer > 0.0:
		return

	_reset_decision_timer()
	_tomar_decisao_ofensiva_e_espaco(fighter, opponent, dist, to_opp, opp_state, opp_airborne)


func _clear_intent() -> void:
	h_dir = 0
	v_dir = 0
	want_block = false
	want_run = false
	want_jump = false
	queued_command = ""
	_command_ttl = 0.0
	_block_hold_timer = 0.0
	_air_attack_armed = false
	_pending_anti_punch = false


func _executar_reacao_anti_soco(dist: float, to_opp: int) -> bool:
	if dist > 165.0:
		return false

	var roll := _rng.randf()
	var guard_cutoff := 0.55 if difficulty == Difficulty.NORMAL else (0.45 if difficulty == Difficulty.HARD else 0.40)
	if roll < guard_cutoff:
		var crouch_guard := (_last_hit_attack_id == "crouch_punch")
		_block_crouch = crouch_guard
		_block_hold_timer = 0.26 if difficulty == Difficulty.NORMAL else 0.30
		want_block = true
		h_dir = 0
		v_dir = 1 if crouch_guard else 0
		want_run = false
		queued_command = ""
		return true

	var counter_cutoff := 0.85 if difficulty == Difficulty.NORMAL else 0.92
	if roll < counter_cutoff:
		want_block = false
		v_dir = 0
		if difficulty == Difficulty.NORMAL:
			_queue_attack(_pick(["low_punch", "crouch_kick", "sweep"]))
		elif difficulty == Difficulty.HARD:
			if dist <= 105.0 and _rng.randf() < 0.45:
				_queue_attack("uppercut")
			else:
				_queue_attack(_pick(["low_punch", "sweep", "spinning_kick"]))
		else:
			if dist <= 105.0 and _rng.randf() < 0.55:
				_queue_attack("uppercut")
			else:
				_queue_attack(_pick(["spinning_kick", "sweep", "low_punch"]))
		return true

	want_block = false
	want_run = false
	queued_command = ""
	if _last_hit_attack_id == "high_punch":
		h_dir = 0
		v_dir = 1
	else:
		h_dir = -to_opp
		v_dir = 0
	return true


func _reset_decision_timer() -> void:
	match difficulty:
		Difficulty.NORMAL:
			_decision_timer = _rng.randf_range(0.25, 0.38)
		Difficulty.HARD:
			_decision_timer = _rng.randf_range(0.11, 0.18)
		Difficulty.BOSS:
			_decision_timer = _rng.randf_range(0.05, 0.09)


func _queue_attack(cmd: String, cooldown_scale: float = 1.0) -> void:
	queued_command = cmd
	_command_ttl = 0.16
	h_dir = 0
	want_run = false
	match difficulty:
		Difficulty.NORMAL:
			_attack_cooldown = _rng.randf_range(0.42, 0.65) * cooldown_scale
		Difficulty.HARD:
			_attack_cooldown = _rng.randf_range(0.16, 0.28) * cooldown_scale
		Difficulty.BOSS:
			_attack_cooldown = _rng.randf_range(0.06, 0.14) * cooldown_scale


func _tentar_iniciar_defesa(opponent: Node, opp_airborne: bool) -> bool:
	var guard_chance := 0.35
	var read_height_chance := 0.25
	var hold_sec := 0.24

	match difficulty:
		Difficulty.HARD:
			guard_chance = 0.72
			read_height_chance = 0.78
			hold_sec = 0.30
		Difficulty.BOSS:
			guard_chance = 0.92
			read_height_chance = 0.95
			hold_sec = 0.34

	if _rng.randf() > guard_chance:
		return false

	var atk_id: String = String(opponent.get("current_attack_id"))
	var should_crouch := false
	if _rng.randf() <= read_height_chance:
		if opp_airborne:
			should_crouch = false
		elif atk_id in ["sweep", "low_kick", "crouch_kick"]:
			should_crouch = true
		elif atk_id in ["high_punch", "high_kick", "flying_kick", "flying_punch"]:
			should_crouch = false
		else:
			should_crouch = (_rng.randf() < 0.35)
	else:
		should_crouch = (_rng.randf() < 0.25)

	_block_crouch = should_crouch
	_block_hold_timer = hold_sec
	want_block = true
	h_dir = 0
	v_dir = 1 if should_crouch else 0
	want_run = false
	queued_command = ""
	return true


func _tentar_antiaereo(opponent: Node) -> bool:
	if opponent.velocity.y < -520.0:
		return false
	var chance := 0.15
	match difficulty:
		Difficulty.HARD:
			chance = 0.65
		Difficulty.BOSS:
			chance = 0.90

	if _rng.randf() > chance:
		return false

	v_dir = 0
	_queue_attack("uppercut", 1.1)
	_decision_timer = 0.22 if difficulty == Difficulty.BOSS else 0.30
	return true


func _tomar_decisao_ofensiva_e_espaco(
	_fighter: Node,
	opponent: Node,
	dist: float,
	to_opp: int,
	opp_state: int,
	opp_airborne: bool
) -> void:
	# State.KNOCKDOWN == 12: posiciona para pressão no levante
	if opp_state == 12:
		v_dir = 0
		if difficulty == Difficulty.NORMAL:
			h_dir = 0 if dist > 130.0 else -to_opp
			want_run = false
		else:
			if dist > 155.0:
				h_dir = to_opp
				want_run = (dist > 230.0)
			elif dist < 110.0:
				h_dir = -to_opp
				want_run = false
			else:
				h_dir = 0
				want_run = false
		return

	# Longo alcance (> 160 px): aproxima usando corrida, caminhada ou voadora
	if dist > 160.0:
		v_dir = 0
		var roll := _rng.randf()
		match difficulty:
			Difficulty.NORMAL:
				if roll < 0.65:
					h_dir = to_opp
					want_run = false
				elif roll < 0.80:
					h_dir = to_opp
					want_run = true
				elif roll < 0.90 and dist < 310.0:
					_iniciar_pulo_ofensivo(to_opp, "flying_punch" if _rng.randf() < 0.5 else "flying_kick")
				else:
					h_dir = 0
					want_run = false
			Difficulty.HARD:
				if roll < 0.60:
					h_dir = to_opp
					want_run = true
				elif roll < 0.82 and dist < 330.0:
					_iniciar_pulo_ofensivo(to_opp, "flying_kick")
				else:
					h_dir = to_opp
					want_run = false
			Difficulty.BOSS:
				if roll < 0.58:
					h_dir = to_opp
					want_run = true
				elif roll < 0.92 and dist < 340.0:
					_iniciar_pulo_ofensivo(to_opp, "flying_kick")
				else:
					h_dir = to_opp
					want_run = true
		return

	# Curta/média distância (<= 160 px)
	want_run = false
	v_dir = 0

	if _attack_cooldown <= 0.0 and not opp_airborne:
		var attack_prob := 0.55
		if difficulty == Difficulty.HARD:
			attack_prob = 0.85
		elif difficulty == Difficulty.BOSS:
			attack_prob = 0.95

		if _rng.randf() <= attack_prob:
			var chosen := _escolher_golpe_perto(dist, opp_state)
			if not chosen.is_empty():
				if chosen == "_jump_overhead":
					_iniciar_pulo_ofensivo(to_opp, "flying_kick")
					return
				_queue_attack(chosen)
				return

	# Se está em cooldown ou pausando, mantém espaçamento de footsies conforme a dificuldade
	if difficulty == Difficulty.NORMAL:
		var step_roll := _rng.randf()
		if dist > 120.0 and step_roll < 0.45:
			h_dir = to_opp
		elif dist < 90.0 and step_roll < 0.35:
			h_dir = -to_opp
		else:
			h_dir = 0
	else:
		if dist > 130.0:
			h_dir = to_opp
		elif dist < 85.0 and _rng.randf() < 0.40:
			h_dir = -to_opp
		else:
			h_dir = 0
			if difficulty == Difficulty.BOSS and _rng.randf() < 0.35:
				v_dir = 1


func _iniciar_pulo_ofensivo(to_opp: int, air_move: String) -> void:
	h_dir = to_opp
	v_dir = 0
	want_run = false
	want_block = false
	want_jump = true
	_air_attack_armed = true
	_air_attack_choice = air_move


func _escolher_golpe_perto(dist: float, opp_state: int) -> String:
	# States relevantes: CROUCH = 4, BLOCK = 7, CROUCH_BLOCK = 8, ATTACK = 9, HITSTUN = 10, BLOCKSTUN = 11
	var opp_crouching_guard := (opp_state == 4 or opp_state == 8)
	var opp_standing_guard := (opp_state == 7 or opp_state == 11)
	var opp_open := (opp_state == 9 or opp_state == 10)

	match difficulty:
		Difficulty.NORMAL:
			if dist <= 112.0:
				return _pick(["low_punch", "high_punch", "low_kick", "crouch_punch", "high_kick", "sweep"])
			return _pick(["low_kick", "high_kick", "crouch_kick", "sweep", "spinning_kick"])

		Difficulty.HARD:
			if opp_crouching_guard:
				# Contra guarda agachada usa overhead/high ou pesados
				if dist <= 105.0 and _rng.randf() < 0.45:
					return "uppercut"
				return _pick(["high_kick", "high_punch", "spinning_kick", "spinning_punch"])
			if opp_standing_guard:
				# Contra guarda em pé ataca embaixo para furar a defesa
				return _pick(["sweep", "low_kick", "crouch_kick"])
			if opp_open:
				if dist <= 102.0:
					return _pick(["uppercut", "spinning_kick", "low_punch", "sweep"])
				return _pick(["spinning_kick", "sweep", "high_kick"])
			if dist <= 108.0:
				return _pick(["low_punch", "crouch_kick", "spinning_punch", "uppercut", "sweep"])
			return _pick(["sweep", "spinning_kick", "high_kick", "low_kick"])

		Difficulty.BOSS:
			if opp_crouching_guard:
				# Pan explora guarda agachada com overhead (voadora) ou chutes altos/uppercut
				var r := _rng.randf()
				if r < 0.35:
					return "_jump_overhead"
				if dist <= 102.0 and r < 0.70:
					return "uppercut"
				return _pick(["high_kick", "spinning_kick", "high_punch"])
			if opp_standing_guard:
				# Pan pune guarda alta com rasteira / chutes baixos
				return _pick(["sweep", "sweep", "low_kick", "crouch_kick"])
			if opp_open:
				# Punição máxima em aberturas
				if dist <= 102.0:
					return _pick(["uppercut", "spinning_kick", "sweep"])
				return _pick(["spinning_kick", "sweep", "high_kick"])
			if dist <= 104.0:
				return _pick(["low_punch", "uppercut", "spinning_kick", "sweep", "crouch_kick"])
			return _pick(["spinning_kick", "sweep", "high_kick", "crouch_kick"])

	return "low_punch"


func _pick(options: Array[String]) -> String:
	if options.is_empty():
		return ""
	return options[_rng.randi_range(0, options.size() - 1)]
