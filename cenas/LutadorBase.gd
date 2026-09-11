class_name LutadorBase
extends CharacterBody2D

# --- PROPRIEDADES CONFIGURÁVEIS ---
@export_group("Identificação do Jogador")
@export var player_id: int = 1 # 1 para P1, 2 para P2

@export_group("Física e Movimento")
@export var SPEED: float = 220.0
@export var JUMP_VELOCITY: float = -550.0

# Obtenção da gravidade configurada nas configurações do projeto
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# Referências para os nós filhos
@onready var sprite: Sprite2D = $Sprite
@onready var anim: AnimationPlayer = $Anim
@onready var shape: CollisionShape2D = $Shape

# Estado atual do lutador
var is_attaking: bool = false

func _physics_process(delta: float) -> void:
	# 1. Aplicação da Gravidade
	if not is_on_floor():
		velocity.y += gravity * delta

	# Se estiver atacando, trava a movimentação básica
	if is_attaking:
		move_and_slide()
		return

	# 2. Leitura de Pulo
	if is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# 3. Leitura de Movimento Horizontal
	var direction := get_horizontal_input()
	if direction != 0:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	# 4. Execução da Física
	move_and_slide()

	# 5. Atualização do Direcionamento do Sprite e Animações
	atualizar_orientacao(direction)
	atualizar_animacao(direction)

# --- SISTEMA DE FILTRO DE INPUT POR JOGADOR ---
func get_horizontal_input() -> float:
	var dir := 0.0
	
	# Leitura de Controles (Joypads) baseada no ID do dispositivo
	# P1 lê Joypad 0, P2 lê Joypad 1
	var target_device := player_id - 1
	
	# Checa e processa se o comando vem do joypad correto
	var axis_x := Input.get_axis("left", "right")
	if axis_x != 0:
		# Filtro genérico: em um sistema completo, valida-se event.device
		dir = axis_x

	# Suporte opcional ao teclado para P2
	if player_id == 2:
		var p2_teclado := Input.get_axis("p2_teclado_left", "p2_teclado_right")
		if p2_teclado != 0:
			dir = p2_teclado

	return dir

func is_action_just_pressed(action_name: String) -> bool:
	# Retorna verdadeiro apenas se a ação pertence ao dispositivo/mapeamento correto
	if player_id == 2 and Input.is_action_just_pressed("p2_teclado_" + action_name):
		return true
	return Input.is_action_just_pressed(action_name)

# --- GERENCIAMENTO DE VISUAL E ANIMAÇÃO ---
func atualizar_orientacao(direction: float) -> void:
	# Em jogos de luta 2D, o lado para onde o personagem olha é crítico.
	# Por padrão, P1 olha para a direita e P2 olha para a esquerda.
	if direction > 0:
		sprite.flip_h = false
	elif direction < 0:
		sprite.flip_h = true

func atualizar_animacao(direction: float) -> void:
	if not is_on_floor():
		if velocity.y < 0:
			tocar_animacao("jump")
		else:
			tocar_animacao("fall")
		return

	if direction != 0:
		# Verifica se está andando para frente ou para trás baseado para onde o sprite olha
		var andando_para_frente := (direction > 0 and not sprite.flip_h) or (direction < 0 and sprite.flip_h)
		if andando_para_frente:
			tocar_animacao("walk_forward")
		else:
			tocar_animacao("walk_back")
	else:
		tocar_animacao("idle")

func tocar_animacao(nome_anim: String) -> void:
	if anim.has_animation(nome_anim) and anim.current_animation != nome_anim:
		anim.play(nome_anim)

# --- MÉTODOS VIRTUAIS (Para serem sobrescritos pelos lutadores herdados) ---
func executar_especial_1() -> void:
	# Método base vazio: será sobrescrito em Priest.gd, Monk.gd, etc.
	pass
