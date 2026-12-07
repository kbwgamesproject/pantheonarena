class_name CathChurch
extends Node2D

## Primeira arena de testes: Cath Church (1600 x 480 px).
## Possui largura maior que o viewport (854 x 480 px), câmera dinâmica entre os lutadores,
## limites de palco/tela, chão/paredes e integração com o HUD de combate.

const BACKGROUND_PATH := "res://sprites/arenas/priest_muscle_arena.png"
const TITLE_SCENE := "res://cenas/title_screen.tscn"
const SELECAO_SCENE := "res://cenas/selecao_lutador.tscn"
const VS_SCREEN_SCENE := "res://cenas/vs_screen.tscn"
const VICTORY_SCREEN_SCENE := "res://cenas/victory_screen.tscn"
const DEFEAT_SCREEN_SCENE := "res://cenas/defeat_screen.tscn"
const GAME_OVER_SCENE := "res://cenas/game_over_screen.tscn"
const CREDITOS_SCENE := "res://cenas/creditos.tscn"
const HudCombateScript := preload("res://cenas/HudCombate.gd")
const ROUNDS_TO_WIN := 2
const P1_SPAWN := Vector2(600.0, 320.0)
const P2_SPAWN := Vector2(1000.0, 320.0)

@export_group("Dimensões da Arena")
@export var arena_width: float = 1600.0
@export var arena_height: float = 480.0
@export var fighter_edge_margin: float = 60.0 ## Metade da largura padrão (120 px)
@export var screen_edge_padding: float = 64.0
@export var camera_smoothing: float = 10.0

@export_group("Regras do Round")
@export var round_duration: float = 99.0
@export var round_intro_duration: float = 2.0
@export var fight_banner_duration: float = 1.0

@onready var background_sprite: Sprite2D = $Background
@onready var placeholder_backdrop: Node2D = $PlaceholderBackdrop
@onready var player1: LutadorBase = $Player1
@onready var player2: LutadorBase = $Player2
@onready var arena_camera: Camera2D = $ArenaCamera
@onready var hud: HudCombateScript = $HudCombate

var time_remaining: float = 99.0
var current_round: int = 1
var p1_round_wins: int = 0
var p2_round_wins: int = 0
var round_over: bool = false
var match_over: bool = false
var _banner_timer: float = 0.0
var _prev_p1_x: float = 0.0
var _prev_p2_x: float = 0.0
var _p1_won_match: bool = false
var _round_transition_timer: float = -1.0
var _post_match_timer: float = -1.0
var _ko_pending: bool = false
var _pending_ko_winner_id: int = 0
var _ko_wait_timer: float = 0.0
var _round_intro_timer: float = 0.0


func _ready() -> void:
	# Executa após os lutadores no mesmo frame físico para travar limites sem jitter visual
	process_physics_priority = 100
	_carregar_background()
	_instanciar_lutadores_selecionados()
	_configurar_camera()
	_iniciar_round()
	if is_instance_valid(player1):
		_prev_p1_x = player1.global_position.x
	if is_instance_valid(player2):
		_prev_p2_x = player2.global_position.x


func _physics_process(delta: float) -> void:
	if _ko_pending and not round_over and not match_over:
		_ko_wait_timer += delta
		if _ko_pronto_para_celebrar() or _ko_wait_timer >= 3.5:
			_ko_pending = false
			_finalizar_round(_pending_ko_winner_id, "K.O.!")
	elif not round_over and not match_over:
		if _round_intro_timer > 0.0:
			_round_intro_timer -= delta
			if _round_intro_timer <= 0.0:
				_liberar_inicio_luta()
		else:
			if _banner_timer > 0.0:
				_banner_timer -= delta
				if _banner_timer <= 0.0 and hud:
					hud.esconder_banner()
			time_remaining = maxf(0.0, time_remaining - delta)
			if hud:
				hud.atualizar_timer(time_remaining)
			if time_remaining <= 0.0:
				_encerrar_por_tempo()
	elif round_over and not match_over:
		if _round_transition_timer > 0.0:
			_round_transition_timer -= delta
			if _round_transition_timer <= 0.0:
				_iniciar_proximo_round()
				return
	else:
		if _post_match_timer > 0.0:
			_post_match_timer -= delta
			if _post_match_timer <= 0.0:
				_avancar_pos_luta()
				return

		if Input.is_action_just_pressed("p1_start") or Input.is_action_just_pressed("p2_start"):
			_avancar_pos_luta()
			return
		if Input.is_action_just_pressed("p1_select") or Input.is_action_just_pressed("p2_select"):
			_voltar_menu_pos_luta()
			return

	_atualizar_camera_e_limites(delta)


func _carregar_background() -> void:
	if background_sprite == null:
		return

	var bg_path := BACKGROUND_PATH
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.match_started_from_menu:
		bg_path = String(gs.get_arena_info(gs.selected_arena_id).get("bg", BACKGROUND_PATH))

	var tex: Texture2D = null
	if ResourceLoader.exists(bg_path):
		tex = load(bg_path) as Texture2D
	elif FileAccess.file_exists(bg_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(bg_path))
		if img != null:
			tex = ImageTexture.create_from_image(img)

	if tex != null:
		background_sprite.texture = tex
		background_sprite.centered = false
		background_sprite.position = Vector2.ZERO
		if placeholder_backdrop:
			placeholder_backdrop.visible = false
		return

	# Sem imagem ainda: exibe o fundo placeholder com marcações de perspectiva/piso
	if placeholder_backdrop:
		placeholder_backdrop.visible = true


func _configurar_camera() -> void:
	if arena_camera == null:
		return
	arena_camera.limit_left = 0
	arena_camera.limit_top = 0
	arena_camera.limit_right = int(arena_width)
	arena_camera.limit_bottom = int(arena_height)
	arena_camera.make_current()
	_atualizar_camera_e_limites(1.0)


func _instanciar_lutadores_selecionados() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.match_started_from_menu:
		return

	var p1_info: Dictionary = gs.get_fighter_info(gs.p1_fighter_id)
	var p2_info: Dictionary = gs.get_fighter_info(gs.p2_fighter_id)

	var p1_pos := player1.position if is_instance_valid(player1) else Vector2(600, 320)
	var p2_pos := player2.position if is_instance_valid(player2) else Vector2(1000, 320)

	if is_instance_valid(player1):
		player1.queue_free()
	if is_instance_valid(player2):
		player2.queue_free()

	var p1_scene := load(p1_info["scene"]) as PackedScene
	var p2_scene := load(p2_info["scene"]) as PackedScene

	player1 = p1_scene.instantiate() as LutadorBase
	player1.name = "Player1"
	player1.position = p1_pos
	player1.player_id = 1
	player1.is_cpu = false
	add_child(player1)

	player2 = p2_scene.instantiate() as LutadorBase
	player2.name = "Player2"
	player2.position = p2_pos
	player2.player_id = 2
	player2.is_cpu = (gs.current_mode == gs.GameMode.ARCADE)
	if player2.is_cpu:
		_configurar_dificuldade_cpu(player2, gs)
	add_child(player2)


func _configurar_dificuldade_cpu(cpu_fighter: LutadorBase, gs: Node) -> void:
	if gs == null:
		return
	if gs.is_arcade_boss_stage() or gs.p2_fighter_id == gs.BOSS_ID:
		cpu_fighter.cpu_difficulty = LutadorBase.CpuDifficulty.BOSS
	elif gs.arcade_stage_index < 5:
		cpu_fighter.cpu_difficulty = LutadorBase.CpuDifficulty.NORMAL
	else:
		cpu_fighter.cpu_difficulty = LutadorBase.CpuDifficulty.HARD


func _iniciar_round() -> void:
	round_over = false
	match_over = false
	_ko_pending = false
	_pending_ko_winner_id = 0
	_ko_wait_timer = 0.0
	_p1_won_match = false
	_round_transition_timer = -1.0
	_post_match_timer = -1.0
	time_remaining = round_duration
	_round_intro_timer = round_intro_duration
	_banner_timer = 0.0
	var gs := get_node_or_null("/root/GameState")
	if is_instance_valid(player1):
		player1.controls_locked = true
		player1._transition_to(LutadorBase.State.IDLE, true)
	if is_instance_valid(player2):
		player2.controls_locked = true
		player2._transition_to(LutadorBase.State.IDLE, true)
		if gs != null and gs.match_started_from_menu and gs.current_mode == gs.GameMode.ARCADE:
			player2.is_cpu = true
			_configurar_dificuldade_cpu(player2, gs)

	var p1_label := "PLAYER 1"
	var p2_label := "PLAYER 2"
	var round_banner := "ROUND %d" % current_round

	if gs != null and gs.match_started_from_menu:
		p1_label = gs.get_fighter_info(gs.p1_fighter_id)["name"]
		p2_label = gs.get_fighter_info(gs.p2_fighter_id)["name"]

	if is_instance_valid(player1) and is_instance_valid(player2):
		player1.player_id = 1
		player2.player_id = 2
		player1.set_opponent(player2)
		player2.set_opponent(player1)

		if not player1.defeated.is_connected(_on_fighter_defeated):
			player1.defeated.connect(_on_fighter_defeated)
		if not player2.defeated.is_connected(_on_fighter_defeated):
			player2.defeated.connect(_on_fighter_defeated)

	if hud:
		hud.configurar_lutadores(player1, player2, p1_label, p2_label)
		hud.atualizar_timer(time_remaining)
		hud.atualizar_rounds(current_round, p1_round_wins, p2_round_wins, ROUNDS_TO_WIN)
		hud.mostrar_banner(round_banner)


func _liberar_inicio_luta() -> void:
	_round_intro_timer = 0.0
	_banner_timer = fight_banner_duration
	if is_instance_valid(player1):
		player1.controls_locked = false
	if is_instance_valid(player2):
		player2.controls_locked = false
	if hud:
		hud.mostrar_banner("FIGHT!")


func _iniciar_proximo_round() -> void:
	current_round += 1
	if is_instance_valid(player1):
		player1.resetar_para_round(P1_SPAWN, 1)
		_prev_p1_x = P1_SPAWN.x
	if is_instance_valid(player2):
		player2.resetar_para_round(P2_SPAWN, -1)
		_prev_p2_x = P2_SPAWN.x
	if arena_camera:
		arena_camera.global_position = Vector2(arena_width * 0.5, arena_height * 0.5)
	_iniciar_round()


func _atualizar_camera_e_limites(delta: float) -> void:
	if not is_instance_valid(player1) or not is_instance_valid(player2):
		return

	var viewport_w := float(ProjectSettings.get_setting("display/window/size/viewport_width", 854))
	var half_view := viewport_w * 0.5

	# Primeiro mantém os lutadores dentro das paredes da arena
	player1.global_position.x = clampf(player1.global_position.x, fighter_edge_margin, arena_width - fighter_edge_margin)
	player2.global_position.x = clampf(player2.global_position.x, fighter_edge_margin, arena_width - fighter_edge_margin)

	# Impede que um lutador afaste/arraste o outro nos extremos visíveis da tela:
	# quem tentou andar além do limite fica travado na borda sem puxar o oponente.
	var max_span := viewport_w - (screen_edge_padding * 2.0)
	var dx := player2.global_position.x - player1.global_position.x
	if absf(dx) > max_span:
		var p1_is_left := dx >= 0.0
		var left_f: LutadorBase = player1 if p1_is_left else player2
		var right_f: LutadorBase = player2 if p1_is_left else player1
		var left_prev := _prev_p1_x if p1_is_left else _prev_p2_x
		var right_prev := _prev_p2_x if p1_is_left else _prev_p1_x

		var left_out := maxf(0.0, left_prev - left_f.global_position.x)
		var right_out := maxf(0.0, right_f.global_position.x - right_prev)
		var excess := (right_f.global_position.x - left_f.global_position.x) - max_span

		if left_out > 0.0 and right_out <= 0.0:
			# Apenas o lutador da esquerda tentou sair -> trava ele e preserva o da direita
			left_f.global_position.x = clampf(right_f.global_position.x - max_span, fighter_edge_margin, arena_width - fighter_edge_margin)
		elif right_out > 0.0 and left_out <= 0.0:
			# Apenas o lutador da direita tentou sair -> trava ele e preserva o da esquerda
			right_f.global_position.x = clampf(left_f.global_position.x + max_span, fighter_edge_margin, arena_width - fighter_edge_margin)
		elif left_out > 0.0 and right_out > 0.0:
			var total_out := left_out + right_out
			left_f.global_position.x += excess * (left_out / total_out)
			right_f.global_position.x -= excess * (right_out / total_out)
		else:
			var mid_x := (left_f.global_position.x + right_f.global_position.x) * 0.5
			var half_span := max_span * 0.5
			left_f.global_position.x = clampf(mid_x - half_span, fighter_edge_margin, arena_width - fighter_edge_margin)
			right_f.global_position.x = clampf(mid_x + half_span, fighter_edge_margin, arena_width - fighter_edge_margin)

		left_f.global_position.x = clampf(left_f.global_position.x, fighter_edge_margin, arena_width - fighter_edge_margin)
		right_f.global_position.x = clampf(right_f.global_position.x, fighter_edge_margin, arena_width - fighter_edge_margin)

	_prev_p1_x = player1.global_position.x
	_prev_p2_x = player2.global_position.x

	if arena_camera:
		var target_cam_x := clampf(
			(player1.global_position.x + player2.global_position.x) * 0.5,
			half_view,
			arena_width - half_view
		)
		var weight := clampf(camera_smoothing * delta, 0.0, 1.0)
		arena_camera.global_position.x = lerpf(arena_camera.global_position.x, target_cam_x, weight)
		arena_camera.global_position.y = arena_height * 0.5


func _on_fighter_defeated(loser: LutadorBase) -> void:
	if round_over or match_over:
		return
	var winner_id := 2 if loser == player1 else 1
	if _ko_pending:
		if winner_id != _pending_ko_winner_id:
			_pending_ko_winner_id = 0
		return
	_ko_pending = true
	_pending_ko_winner_id = winner_id
	_ko_wait_timer = 0.0
	if is_instance_valid(player1):
		player1.controls_locked = true
	if is_instance_valid(player2):
		player2.controls_locked = true


func _ko_pronto_para_celebrar() -> bool:
	if not is_instance_valid(player1) or not is_instance_valid(player2):
		return true
	var p1_ok := player1.is_ko_finished() if player1.current_state == LutadorBase.State.KO else (not player1.is_attacking and player1.is_on_floor())
	var p2_ok := player2.is_ko_finished() if player2.current_state == LutadorBase.State.KO else (not player2.is_attacking and player2.is_on_floor())
	return p1_ok and p2_ok


func _encerrar_por_tempo() -> void:
	var p1_pct := player1.current_health / maxf(1.0, player1.max_health)
	var p2_pct := player2.current_health / maxf(1.0, player2.max_health)

	if p1_pct > p2_pct:
		_finalizar_round(1, "TIME OVER!")
	elif p2_pct > p1_pct:
		_finalizar_round(2, "TIME OVER!")
	else:
		# Empate não conta vitória de round para nenhum dos lutadores
		_finalizar_round(0, "TIME OVER!")


func _finalizar_round(round_winner_id: int, motivo: String) -> void:
	if round_over or match_over:
		return
	round_over = true

	var gs := get_node_or_null("/root/GameState")
	var p1_name := "PLAYER 1"
	var p2_name := "PLAYER 2"
	if gs != null and gs.match_started_from_menu:
		p1_name = gs.get_fighter_info(gs.p1_fighter_id)["name"]
		p2_name = gs.get_fighter_info(gs.p2_fighter_id)["name"]

	var round_msg := "DRAW! - NO POINT"
	if round_winner_id == 1:
		p1_round_wins += 1
		if is_instance_valid(player1):
			player1.comemorar_vitoria()
		round_msg = "%s WINS ROUND!" % p1_name
	elif round_winner_id == 2:
		p2_round_wins += 1
		if is_instance_valid(player2):
			player2.comemorar_vitoria()
		round_msg = "%s WINS ROUND!" % p2_name

	if hud:
		hud.atualizar_rounds(current_round, p1_round_wins, p2_round_wins, ROUNDS_TO_WIN)

	if p1_round_wins >= ROUNDS_TO_WIN or p2_round_wins >= ROUNDS_TO_WIN:
		match_over = true
		_p1_won_match = (p1_round_wins >= ROUNDS_TO_WIN)
		var win_name := p1_name if _p1_won_match else p2_name
		if gs != null and gs.match_started_from_menu:
			gs.last_winner_player_id = 1 if _p1_won_match else 2
			gs.last_winner_fighter_id = gs.p1_fighter_id if _p1_won_match else gs.p2_fighter_id
			_post_match_timer = 3.2
		if hud:
			hud.mostrar_banner("%s\n%s WINS!" % [motivo, win_name])
	else:
		_round_transition_timer = 1.8
		if hud:
			hud.mostrar_banner("%s\n%s" % [motivo, round_msg])


func _avancar_pos_luta() -> void:
	_post_match_timer = -1.0
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.match_started_from_menu:
		if gs.current_mode == gs.GameMode.ARCADE and not _p1_won_match:
			if gs.arcade_continues > 0:
				get_tree().change_scene_to_file(DEFEAT_SCREEN_SCENE)
			else:
				get_tree().change_scene_to_file(GAME_OVER_SCENE)
			return
		get_tree().change_scene_to_file(VICTORY_SCREEN_SCENE)
		return
	get_tree().reload_current_scene()


func _voltar_menu_pos_luta() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.match_started_from_menu and gs.current_mode == gs.GameMode.VS_MODE:
		gs.skip_title_press_start = true
	get_tree().change_scene_to_file(TITLE_SCENE)
