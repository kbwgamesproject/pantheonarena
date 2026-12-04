class_name CathChurch
extends Node2D

## Primeira arena de testes: Cath Church (1600 x 480 px).
## Possui largura maior que o viewport (854 x 480 px), câmera dinâmica entre os lutadores,
## limites de palco/tela, chão/paredes e integração com o HUD de combate.

const BACKGROUND_PATH := "res://sprites/arenas/cath_church_bg.png"
const HudCombateScript := preload("res://cenas/HudCombate.gd")

@export_group("Dimensões da Arena")
@export var arena_width: float = 1600.0
@export var arena_height: float = 480.0
@export var fighter_edge_margin: float = 60.0 ## Metade da largura padrão (120 px)
@export var screen_edge_padding: float = 64.0
@export var camera_smoothing: float = 10.0

@export_group("Regras do Round")
@export var round_duration: float = 99.0
@export var fight_banner_duration: float = 1.0

@onready var background_sprite: Sprite2D = $Background
@onready var placeholder_backdrop: Node2D = $PlaceholderBackdrop
@onready var player1: LutadorBase = $Player1
@onready var player2: LutadorBase = $Player2
@onready var arena_camera: Camera2D = $ArenaCamera
@onready var hud: HudCombateScript = $HudCombate

var time_remaining: float = 99.0
var match_over: bool = false
var _banner_timer: float = 0.0
var _prev_p1_x: float = 0.0
var _prev_p2_x: float = 0.0


func _ready() -> void:
	# Executa após os lutadores no mesmo frame físico para travar limites sem jitter visual
	process_physics_priority = 100
	_carregar_background()
	_configurar_camera()
	_iniciar_round()
	if is_instance_valid(player1):
		_prev_p1_x = player1.global_position.x
	if is_instance_valid(player2):
		_prev_p2_x = player2.global_position.x


func _physics_process(delta: float) -> void:
	if _banner_timer > 0.0 and not match_over:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and hud:
			hud.esconder_banner()

	if not match_over:
		time_remaining = maxf(0.0, time_remaining - delta)
		if hud:
			hud.atualizar_timer(time_remaining)
		if time_remaining <= 0.0:
			_encerrar_por_tempo()
	else:
		if Input.is_action_just_pressed("p1_start") or Input.is_action_just_pressed("p2_start"):
			get_tree().reload_current_scene()
			return

	_atualizar_camera_e_limites(delta)


func _carregar_background() -> void:
	if background_sprite == null:
		return

	if ResourceLoader.exists(BACKGROUND_PATH):
		var tex := load(BACKGROUND_PATH) as Texture2D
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


func _iniciar_round() -> void:
	match_over = false
	time_remaining = round_duration
	_banner_timer = fight_banner_duration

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
		hud.configurar_lutadores(player1, player2, "PLAYER 1", "PLAYER 2")
		hud.atualizar_timer(time_remaining)
		hud.mostrar_banner("FIGHT!")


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
	if match_over:
		return
	match_over = true
	var winner: LutadorBase = player2 if loser == player1 else player1
	if is_instance_valid(winner):
		winner.comemorar_vitoria()
	var winner_text := "PLAYER 2 WINS!" if loser == player1 else "PLAYER 1 WINS!"
	if hud:
		hud.mostrar_banner("K.O.!\n" + winner_text + "\n(Press START)")


func _encerrar_por_tempo() -> void:
	if match_over:
		return
	match_over = true
	var p1_pct := player1.current_health / maxf(1.0, player1.max_health)
	var p2_pct := player2.current_health / maxf(1.0, player2.max_health)

	var result_text := "DRAW!"
	if p1_pct > p2_pct:
		result_text = "PLAYER 1 WINS!"
		player1.comemorar_vitoria()
	elif p2_pct > p1_pct:
		result_text = "PLAYER 2 WINS!"
		player2.comemorar_vitoria()

	if hud:
		hud.mostrar_banner("TIME OVER!\n" + result_text + "\n(Press START)")
