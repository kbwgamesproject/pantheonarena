class_name LutadorBase
extends CharacterBody2D

## Cena/Script base para todos os lutadores de Pantheon Arena.
## Centraliza física, máquina de estados universal, leitura filtrada de inputs (P1/P2),
## orientação voltada ao oponente, Hurtbox/Hitbox e golpes universais.
## Dimensão padrão em pé: 120 x 220 pixels (origem no centro do corpo).

signal facing_changed(new_facing: int)
signal state_changed(old_state: State, new_state: State)
signal attack_started(attack_id: String)
signal attack_finished(attack_id: String)
signal health_changed(current_health: float, max_health: float)
signal hit_taken(hit_data: Dictionary, was_blocked: bool)
signal defeated(fighter: LutadorBase)

const FighterInputScript := preload("res://scripts/FighterInput.gd")
const FighterAIScript := preload("res://scripts/FighterAI.gd")
const HurtboxScript := preload("res://scripts/Hurtbox.gd")
const HitboxScript := preload("res://scripts/Hitbox.gd")

enum State {
	IDLE,
	WALK_FORWARD,
	WALK_BACK,
	RUN,
	CROUCH,
	JUMP,
	FALL,
	BLOCK,
	CROUCH_BLOCK,
	ATTACK,
	HITSTUN,
	BLOCKSTUN,
	KNOCKDOWN,
	KO,
	VICTORY,
}

enum KnockdownType {
	STANDARD,
	HORIZONTAL,
	VERTICAL,
}

enum CpuDifficulty {
	NORMAL,
	HARD,
	BOSS,
}

# --- PROPRIEDADES CONFIGURÁVEIS ---
@export_group("Identificação e Oponente")
@export var player_id: int = 1 ## 1 para P1, 2 para P2
@export var is_cpu: bool = false ## Quando true, ignora controle humano e usa _process_cpu_input()
@export var cpu_difficulty: CpuDifficulty = CpuDifficulty.NORMAL:
	set(value):
		cpu_difficulty = value
		if fighter_ai:
			fighter_ai.set_difficulty(value)
@export var opponent: Node2D = null ## Se vazio, busca automaticamente no grupo "lutadores"

@export_group("Física e Movimento")
@export var walk_speed: float = 280.0
@export var run_speed: float = 540.0
@export var jump_velocity: float = -780.0
@export var jump_horizontal_speed: float = 340.0
@export var jump_gravity_scale: float = 2.0
@export var fall_gravity_scale: float = 2.3
@export var ground_friction: float = 1100.0
@export var pushbox_min_distance: float = 72.0
@export var attack_fallback_duration: float = 0.25

@export_group("Combate e Vida")
@export var max_health: float = 100.0
@export var knockdown_duration: float = 0.8

# Gravidade configurada no projeto
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# Referências para os nós filhos
@onready var sprite: Sprite2D = $Sprite
@onready var anim: AnimationPlayer = $Anim
@onready var shape: CollisionShape2D = $Shape
@onready var sound: AudioStreamPlayer2D = $Sound
@onready var hurtbox: HurtboxScript = $Hurtbox
@onready var hitbox: HitboxScript = $Hitbox

# Componentes e estado atual do lutador
var fighter_input: FighterInputScript
var fighter_ai: FighterAIScript
var current_state: State = State.IDLE
var facing_direction: int = 1 ## 1 = olhando para direita, -1 = olhando para esquerda
var current_health: float = 100.0
var is_attacking: bool = false
var is_crouching: bool = false
var is_blocking: bool = false
var controls_locked: bool = false
var current_attack_id: String = ""

var _base_sprite_offset: Vector2 = Vector2.ZERO
var _air_move_dir: int = 0
var _state_timer: float = 0.0
var _attack_elapsed: float = 0.0
var _attack_hitbox_triggered: bool = false
var _attack_hitbox_closed: bool = false
var _attack_started_in_air: bool = false
var _previous_state: State = State.IDLE
var _previous_attack_was_crouch: bool = false
var _previous_was_crouch: bool = false
var _current_knockdown_type: KnockdownType = KnockdownType.STANDARD
var _ko_anim_finished: bool = false
var _ko_elapsed: float = 0.0
var _punch_combo_count: int = 0
var _punch_combo_reset_timer: float = 0.0
var _shape_mode: String = "standing"
var _current_attack_data: Dictionary = {}
var _attack_catalog: Dictionary = {}


func _ready() -> void:
	add_to_group("lutadores")
	current_health = max_health
	health_changed.emit(current_health, max_health)

	if sprite:
		_base_sprite_offset = sprite.offset
	if anim and not anim.animation_finished.is_connected(_on_animation_finished):
		anim.animation_finished.connect(_on_animation_finished)
	if shape and shape.shape:
		shape.shape = shape.shape.duplicate()
	if hurtbox:
		hurtbox.fighter = self
	if hitbox:
		hitbox.fighter = self

	fighter_input = FighterInputScript.new(player_id)
	fighter_ai = FighterAIScript.new(cpu_difficulty)
	_registrar_comandos_base()
	_registrar_comandos_personagem()
	_construir_catalogo_ataques_base()
	_registrar_ataques_personagem()

	# Orientação inicial padrão: P1 olha para a direita, P2 para a esquerda
	_aplicar_orientacao(1 if player_id == 1 else -1)
	_transition_to(State.IDLE, true)
	call_deferred("_encontrar_oponente_automatico")


func _physics_process(delta: float) -> void:
	if fighter_input == null:
		return

	# 1. Atualiza leitura filtrada do controle/teclado (apenas se humano)
	if not is_cpu:
		fighter_input.update(delta, facing_direction)

	if current_state != State.HITSTUN and _punch_combo_reset_timer > 0.0:
		_punch_combo_reset_timer -= delta
		if _punch_combo_reset_timer <= 0.0:
			_punch_combo_count = 0

	# 2. Gravidade universal (subida e queda mais rápidas com gravidade escalonada)
	var was_on_floor := is_on_floor()
	if not was_on_floor:
		var g_scale := jump_gravity_scale if velocity.y < 0.0 else fall_gravity_scale
		velocity.y += gravity * g_scale * delta

	# 3. Execução da Máquina de Estados
	match current_state:
		State.KO:
			_process_state_ko(delta)
		State.VICTORY:
			_process_state_victory(delta)
		State.KNOCKDOWN:
			_process_state_knockdown(delta)
		State.HITSTUN, State.BLOCKSTUN:
			_process_state_stun(delta)
		State.ATTACK:
			_process_state_attack(delta)
		_:
			_process_state_locomotion(delta)

	# 3.5 Prepara shape de pouso se estiver caindo no ar perto do solo
	if _shape_mode == "airborne" and velocity.y >= 0.0:
		var landing_probe := 75.0 + maxf(2.0, velocity.y * delta)
		if test_move(global_transform, Vector2(0.0, landing_probe)):
			_set_collision_shape_profile("standing")

	# 4. Física e separação de pushbox
	move_and_slide()
	_resolver_separacao_oponente()

	# Ao aterrissar fora de stun/KO, atualiza orientação e estado
	if not was_on_floor and is_on_floor():
		_air_move_dir = 0
		if current_state == State.ATTACK and bool(_current_attack_data.get("cancel_on_land", false)):
			_finalizar_ataque()
		elif current_state in [State.JUMP, State.FALL]:
			atualizar_orientacao()
			_atualizar_estado_locomocao_chao(_get_move_h_axis())


# --- MÁQUINA DE ESTADOS ---
func _transition_to(new_state: State, force: bool = false) -> void:
	if not force and current_state == new_state:
		return

	var old_state := current_state
	_previous_state = old_state
	_previous_was_crouch = is_crouching
	_exit_state(old_state)
	current_state = new_state
	_enter_state(new_state)
	state_changed.emit(old_state, new_state)


func _exit_state(state: State) -> void:
	if state == State.ATTACK:
		_previous_attack_was_crouch = (String(_current_attack_data.get("hurtbox_profile", "")) == "crouch")
		if hitbox and hitbox.is_active:
			hitbox.deactivate()
		is_attacking = false
		_attack_hitbox_triggered = false
		_attack_hitbox_closed = false
		_attack_elapsed = 0.0
		var finished_id := current_attack_id
		current_attack_id = ""
		_current_attack_data.clear()
		if not finished_id.is_empty():
			attack_finished.emit(finished_id)
	else:
		_previous_attack_was_crouch = false

	if state == State.KNOCKDOWN or state == State.KO:
		_current_knockdown_type = KnockdownType.STANDARD
		if anim:
			anim.speed_scale = 1.0


func _enter_state(state: State) -> void:
	is_blocking = (state == State.BLOCK or state == State.CROUCH_BLOCK or state == State.BLOCKSTUN)
	is_crouching = (
		state == State.CROUCH
		or state == State.CROUCH_BLOCK
		or (state == State.BLOCKSTUN and (_previous_was_crouch or _get_move_v_axis() > 0))
	)
	if state == State.KO:
		_ko_anim_finished = false
		_ko_elapsed = 0.0

	match state:
		State.CROUCH, State.CROUCH_BLOCK:
			_set_collision_shape_profile("crouching")
		State.BLOCKSTUN:
			_set_collision_shape_profile("crouching" if is_crouching else "standing")
		State.JUMP, State.FALL:
			_set_collision_shape_profile("airborne")
		State.ATTACK:
			var atk_profile: String = String(_current_attack_data.get("hurtbox_profile", "standing"))
			if atk_profile == "crouch":
				_set_collision_shape_profile("crouching")
			elif atk_profile == "flying_attack" or not is_on_floor():
				_set_collision_shape_profile("airborne")
			else:
				_set_collision_shape_profile("standing")
		_:
			if is_on_floor():
				_set_collision_shape_profile("standing")
			else:
				_set_collision_shape_profile("airborne")

	if hurtbox:
		match state:
			State.CROUCH, State.CROUCH_BLOCK:
				hurtbox.set_invulnerable(false)
				hurtbox.set_crouching()
			State.BLOCKSTUN:
				hurtbox.set_invulnerable(false)
				if is_crouching:
					hurtbox.set_crouching()
				else:
					hurtbox.set_standing()
			State.JUMP, State.FALL:
				hurtbox.set_invulnerable(false)
				hurtbox.set_airborne()
			State.KNOCKDOWN, State.KO:
				hurtbox.set_knockdown()
				hurtbox.set_invulnerable(true)
			State.VICTORY:
				hurtbox.set_standing()
				hurtbox.set_invulnerable(true)
			State.ATTACK:
				hurtbox.set_invulnerable(false)
				var profile: String = String(_current_attack_data.get("hurtbox_profile", "standing"))
				if profile == "crouch":
					hurtbox.set_crouching()
				elif profile == "flying_attack":
					hurtbox.set_flying_attack()
				elif not is_on_floor():
					hurtbox.set_airborne()
				else:
					hurtbox.set_standing()
			_:
				hurtbox.set_invulnerable(false)
				hurtbox.set_standing()

	match state:
		State.IDLE:
			tocar_primeira_animacao(["idle"])
		State.WALK_FORWARD:
			tocar_primeira_animacao(["walk_forward"])
		State.WALK_BACK:
			tocar_primeira_animacao(["walk_back"])
		State.RUN:
			tocar_primeira_animacao(["run", "walk_forward"])
		State.CROUCH:
			var ja_estava_agachado := (
				_previous_state == State.CROUCH_BLOCK
				or (_previous_state == State.BLOCKSTUN and _previous_was_crouch)
				or (_previous_state == State.ATTACK and _previous_attack_was_crouch)
			)
			if ja_estava_agachado:
				tocar_no_ultimo_frame(["crouch", "idle"])
			else:
				tocar_primeira_animacao(["crouch", "idle"])
		State.BLOCK:
			tocar_primeira_animacao(["block", "idle"])
		State.CROUCH_BLOCK:
			tocar_primeira_animacao(["crouch_block", "block", "crouch"])
		State.JUMP:
			var rel_air := _air_move_dir * facing_direction
			if rel_air > 0:
				tocar_primeira_animacao(["jump_forward", "jump"])
			elif rel_air < 0:
				tocar_primeira_animacao(["jump_back", "jump"])
			else:
				tocar_primeira_animacao(["jump"])
		State.FALL:
			tocar_primeira_animacao(["fall", "jump"])
		State.HITSTUN:
			tocar_primeira_animacao(["hitstun", "hit", "idle"])
		State.BLOCKSTUN:
			if is_crouching:
				tocar_primeira_animacao(["crouch_block", "block"])
			else:
				tocar_primeira_animacao(["block", "idle"])
		State.KNOCKDOWN:
			tocar_primeira_animacao(["knockdown", "fall", "idle"])
			if anim:
				anim.speed_scale = 0.72 if _current_knockdown_type == KnockdownType.VERTICAL else 1.0
		State.KO:
			tocar_primeira_animacao(["ko", "knockdown", "idle"])
			if anim:
				anim.speed_scale = 0.85 if _current_knockdown_type == KnockdownType.VERTICAL else 1.0
		State.VICTORY:
			tocar_primeira_animacao(["victory", "idle"])


func _process_state_locomotion(delta: float) -> void:
	atualizar_orientacao()

	if controls_locked:
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)
			_transition_to(State.IDLE)
		else:
			_transition_to(State.JUMP if velocity.y < 0.0 else State.FALL)
		return

	if is_cpu:
		_process_cpu_input(delta)

	var h_dir := _get_move_h_axis()
	var v_dir := _get_move_v_axis()
	var grounded := is_on_floor()

	if grounded:
		_air_move_dir = 0
		var want_block := _is_block_pressed()
		var want_crouch := v_dir > 0

		# Bloqueio tem prioridade defensiva; ataques só disparam se não estiver bloqueando
		if not want_block:
			var comando := _poll_attack_command(true, false)
			if not comando.is_empty():
				executar_ataque(comando)
				return

		if want_block:
			velocity.x = move_toward(velocity.x, 0.0, walk_speed)
			_transition_to(State.CROUCH_BLOCK if want_crouch else State.BLOCK)
		elif want_crouch:
			velocity.x = move_toward(velocity.x, 0.0, walk_speed)
			_transition_to(State.CROUCH)
		elif _consume_jump_pressed():
			velocity.y = jump_velocity
			_air_move_dir = h_dir
			velocity.x = float(h_dir) * jump_horizontal_speed
			_transition_to(State.JUMP)
		else:
			var andando_para_frente := (h_dir * facing_direction) > 0
			var correndo := andando_para_frente and _is_run_pressed()
			var target_speed := run_speed if correndo else walk_speed
			if h_dir != 0:
				velocity.x = float(h_dir) * target_speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, walk_speed)
			_atualizar_estado_locomocao_chao(h_dir)
	else:
		# No ar permite ataques aéreos (voadora / flying_punch na diagonal, ou normais no pulo vertical)
		var comando_ar := _poll_attack_command(false, _air_move_dir != 0)
		if not comando_ar.is_empty():
			executar_ataque(comando_ar)
			return

		_transition_to(State.JUMP if velocity.y < 0.0 else State.FALL)


func _atualizar_estado_locomocao_chao(h_dir: int) -> void:
	if _is_block_pressed():
		_transition_to(State.CROUCH_BLOCK if _get_move_v_axis() > 0 else State.BLOCK)
		return
	if _get_move_v_axis() > 0:
		_transition_to(State.CROUCH)
		return
	if h_dir == 0:
		_transition_to(State.IDLE)
	elif (h_dir * facing_direction) > 0:
		_transition_to(State.RUN if _is_run_pressed() else State.WALK_FORWARD)
	else:
		_transition_to(State.WALK_BACK)


func _get_move_h_axis() -> int:
	if is_cpu and fighter_ai:
		return fighter_ai.h_dir
	return fighter_input.get_horizontal_axis()


func _get_move_v_axis() -> int:
	if is_cpu and fighter_ai:
		return fighter_ai.v_dir
	return fighter_input.get_vertical_axis()


func _is_block_pressed() -> bool:
	if is_cpu and fighter_ai:
		return fighter_ai.want_block
	return fighter_input.is_pressed("block")


func _is_run_pressed() -> bool:
	if is_cpu and fighter_ai:
		return fighter_ai.want_run
	return fighter_input.is_pressed("run")


func _consume_jump_pressed() -> bool:
	if is_cpu and fighter_ai:
		return fighter_ai.consume_jump()
	return fighter_input.is_pressed("up")


func _poll_attack_command(grounded: bool, is_diagonal_air: bool) -> String:
	if is_cpu and fighter_ai:
		return fighter_ai.consume_command(grounded, is_diagonal_air)
	return fighter_input.poll_command(grounded, is_diagonal_air)


func _process_state_attack(delta: float) -> void:
	if is_on_floor():
		if _attack_started_in_air and bool(_current_attack_data.get("cancel_on_land", false)):
			_air_move_dir = 0
			_finalizar_ataque()
			return
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)

	_attack_elapsed += delta
	var startup: float = float(_current_attack_data.get("startup", 0.06))
	var active: float = float(_current_attack_data.get("active", 0.10))
	var recovery: float = float(_current_attack_data.get("recovery", 0.16))

	if not _attack_hitbox_triggered and _attack_elapsed >= startup:
		_attack_hitbox_triggered = true
		if hitbox:
			var box_size: Vector2 = _current_attack_data.get("hitbox_size", Vector2(70.0, 40.0))
			var box_offset: Vector2 = _current_attack_data.get("hitbox_offset", Vector2(60.0, 0.0))
			hitbox.activate(_current_attack_data, box_size, box_offset, facing_direction)

	if _attack_hitbox_triggered and not _attack_hitbox_closed and _attack_elapsed >= (startup + active):
		_attack_hitbox_closed = true
		if hitbox:
			hitbox.deactivate()

	if bool(_current_attack_data.get("cancel_on_land", false)) and not is_on_floor():
		return

	var total_duration := startup + active + recovery
	var has_anim := anim != null and anim.has_animation(current_attack_id)
	if not has_anim and _attack_elapsed >= total_duration:
		_finalizar_ataque()


func _process_state_stun(delta: float) -> void:
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)

	_state_timer -= delta
	if _state_timer <= 0.0 and is_on_floor():
		atualizar_orientacao()
		_atualizar_estado_locomocao_chao(_get_move_h_axis())


func _process_state_knockdown(delta: float) -> void:
	if is_on_floor():
		var friction_mult := 0.65 if _current_knockdown_type == KnockdownType.HORIZONTAL else 1.0
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * friction_mult * delta)
		_state_timer -= delta
		if _state_timer <= 0.0 and absf(velocity.x) <= 20.0:
			atualizar_orientacao()
			_transition_to(State.IDLE)


func _process_state_ko(delta: float) -> void:
	_ko_elapsed += delta
	if anim == null or (not anim.has_animation("ko") and not anim.has_animation("knockdown")):
		if _ko_elapsed >= 0.6:
			_ko_anim_finished = true
	if is_on_floor():
		var friction_mult := 0.65 if _current_knockdown_type == KnockdownType.HORIZONTAL else 1.0
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * friction_mult * delta)


func is_ko_finished() -> bool:
	if current_state != State.KO:
		return false
	if not is_on_floor():
		return false
	if absf(velocity.x) > 20.0:
		return false
	return _ko_anim_finished or _ko_elapsed >= 1.0


func _process_state_victory(delta: float) -> void:
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, ground_friction * delta)


func comemorar_vitoria() -> void:
	if current_state == State.KO:
		return
	_transition_to(State.VICTORY, true)


func resetar_para_round(spawn_pos: Vector2, p_facing: int) -> void:
	global_position = spawn_pos
	velocity = Vector2.ZERO
	_air_move_dir = 0
	current_health = max_health
	health_changed.emit(current_health, max_health)
	is_attacking = false
	is_crouching = false
	is_blocking = false
	controls_locked = false
	current_attack_id = ""
	_state_timer = 0.0
	_attack_elapsed = 0.0
	_attack_hitbox_triggered = false
	_attack_hitbox_closed = false
	_attack_started_in_air = false
	_current_knockdown_type = KnockdownType.STANDARD
	_ko_anim_finished = false
	_ko_elapsed = 0.0
	_punch_combo_count = 0
	_punch_combo_reset_timer = 0.0
	_current_attack_data.clear()
	if anim:
		anim.speed_scale = 1.0
	if fighter_ai:
		fighter_ai.reset()
	if hitbox and hitbox.is_active:
		hitbox.deactivate()
	if hurtbox:
		hurtbox.set_invulnerable(false)
		hurtbox.set_standing()
	_aplicar_orientacao(p_facing)
	_transition_to(State.IDLE, true)


# --- COMBATE, DANO E BLOQUEIO ---
func receber_golpe(hit_data: Dictionary) -> void:
	if current_state == State.KO:
		return
	if hurtbox and hurtbox.is_invulnerable:
		return

	var hit_height: int = int(hit_data.get("hit_height", HitboxScript.HitHeight.MID))
	var attacker_facing: int = int(hit_data.get("attacker_facing", -facing_direction))
	var knockback: Vector2 = hit_data.get("knockback", Vector2(180.0, 0.0))

	var em_postura_bloqueio := is_on_floor() and (
		current_state == State.BLOCK
		or current_state == State.CROUCH_BLOCK
		or current_state == State.BLOCKSTUN
	)
	var bloqueou := false
	if em_postura_bloqueio:
		var segurando_agachado := (
			current_state == State.CROUCH_BLOCK
			or (current_state == State.BLOCKSTUN and is_crouching)
			or _get_move_v_axis() > 0
		)
		if segurando_agachado:
			# Bloqueio agachado defende LOW e MID; overheads HIGH passam por cima da guarda baixa
			bloqueou = (hit_height != HitboxScript.HitHeight.HIGH)
		else:
			# Bloqueio em pé defende HIGH e MID; rasteiras LOW acertam as pernas
			bloqueou = (hit_height != HitboxScript.HitHeight.LOW)

	if bloqueou:
		var chip: float = float(hit_data.get("chip_damage", 2.0))
		current_health = maxf(0.0, current_health - chip)
		health_changed.emit(current_health, max_health)
		velocity.x = knockback.x * 0.5 * float(attacker_facing)
		_state_timer = float(hit_data.get("blockstun", 0.18))
		_punch_combo_count = 0
		_punch_combo_reset_timer = 0.0
		hit_taken.emit(hit_data, true)
		if current_health <= 0.0:
			_current_knockdown_type = KnockdownType.STANDARD
			_transition_to(State.KO)
			defeated.emit(self)
		else:
			if is_cpu and fighter_ai:
				fighter_ai.on_hit_taken(hit_data, true)
			_transition_to(State.BLOCKSTUN, true)
		return

	# Golpe acertou sem defesa
	var damage: float = float(hit_data.get("damage", 10.0))
	current_health = maxf(0.0, current_health - damage)
	health_changed.emit(current_health, max_health)
	velocity = Vector2(knockback.x * float(attacker_facing), knockback.y)
	hit_taken.emit(hit_data, false)
	var kd_type := int(hit_data.get("knockdown_type", KnockdownType.STANDARD)) as KnockdownType
	var causes_kd := bool(hit_data.get("causes_knockdown", false))
	var atk_id := String(hit_data.get("attack_id", ""))
	if atk_id == "high_punch" or atk_id == "low_punch":
		_punch_combo_count += 1
		_punch_combo_reset_timer = 0.35
		if _punch_combo_count >= 4:
			_punch_combo_count = 0
			_punch_combo_reset_timer = 0.0
			causes_kd = true
			kd_type = KnockdownType.HORIZONTAL
			velocity = Vector2(520.0 * float(attacker_facing), -340.0)
	else:
		_punch_combo_count = 0
		_punch_combo_reset_timer = 0.0

	if current_health <= 0.0:
		if velocity.y == 0.0:
			velocity.y = -220.0
		_current_knockdown_type = kd_type
		_transition_to(State.KO)
		defeated.emit(self)
	elif causes_kd:
		_current_knockdown_type = kd_type
		_state_timer = knockdown_duration
		_transition_to(State.KNOCKDOWN, true)
	else:
		if is_cpu and fighter_ai:
			fighter_ai.on_hit_taken(hit_data, false)
		_state_timer = float(hit_data.get("hitstun", 0.28))
		_transition_to(State.HITSTUN, true)


# --- REGISTRO ESCALONÁVEL DE COMANDOS E FRAME DATA ---
func _registrar_comandos_base() -> void:
	fighter_input.register_commands([
		{
			"id": "sweep",
			"actions": ["low_kick"],
			"required_dirs": FighterInputScript.BACK_DIRS,
			"air_state": FighterInputScript.AirState.GROUNDED,
			"priority": 200,
		},
		{
			"id": "spinning_kick",
			"actions": ["high_kick"],
			"required_dirs": FighterInputScript.BACK_DIRS,
			"air_state": FighterInputScript.AirState.GROUNDED,
			"priority": 200,
		},
		{
			"id": "uppercut",
			"actions": ["high_punch"],
			"required_dirs": FighterInputScript.DOWN_DIRS,
			"air_state": FighterInputScript.AirState.GROUNDED,
			"priority": 200,
		},
		{
			"id": "crouch_punch",
			"actions": ["low_punch"],
			"required_dirs": FighterInputScript.DOWN_DIRS,
			"air_state": FighterInputScript.AirState.GROUNDED,
			"priority": 200,
		},
		{
			"id": "crouch_kick",
			"actions": ["high_kick", "low_kick"],
			"action_mode": "any",
			"required_dirs": FighterInputScript.DOWN_DIRS,
			"air_state": FighterInputScript.AirState.GROUNDED,
			"priority": 200,
		},
		{
			"id": "flying_kick",
			"actions": ["high_kick", "low_kick"],
			"action_mode": "any",
			"air_state": FighterInputScript.AirState.AIRBORNE,
			"air_diagonal_only": true,
			"priority": 200,
		},
		{
			"id": "flying_punch",
			"actions": ["high_punch", "low_punch"],
			"action_mode": "any",
			"air_state": FighterInputScript.AirState.AIRBORNE,
			"air_diagonal_only": true,
			"priority": 200,
		},
		{
			"id": "spinning_punch",
			"actions": ["low_punch"],
			"required_dirs": FighterInputScript.BACK_DIRS,
			"air_state": FighterInputScript.AirState.GROUNDED,
			"priority": 200,
		},
		{
			"id": "high_punch",
			"actions": ["high_punch"],
			"air_state": FighterInputScript.AirState.ANY,
			"priority": 100,
		},
		{
			"id": "low_punch",
			"actions": ["low_punch"],
			"air_state": FighterInputScript.AirState.ANY,
			"priority": 100,
		},
		{
			"id": "high_kick",
			"actions": ["high_kick"],
			"air_state": FighterInputScript.AirState.ANY,
			"priority": 100,
		},
		{
			"id": "low_kick",
			"actions": ["low_kick"],
			"air_state": FighterInputScript.AirState.ANY,
			"priority": 100,
		},
	])


func _construir_catalogo_ataques_base() -> void:
	# Corpo em pé: 120 x 220 px (centro em 0,0; largura -60..+60; pés em y=+110).
	# Socos, chutes, rasteira e golpes giratórios projetam além dos 120 px do corpo.
	_attack_catalog = {
		"high_punch": {
			"attack_id": "high_punch",
			"startup": 0.04,
			"active": 0.05,
			"recovery": 0.05,
			"hitbox_size": Vector2(100.0, 42.0),
			"hitbox_offset": Vector2(70.0, -48.0),
			"damage": 3.0,
			"chip_damage": 0.2,
			"knockback": Vector2(150.0, 0.0),
			"hitstun": 0.13,
			"blockstun": 0.14,
			"hit_height": HitboxScript.HitHeight.HIGH,
			"causes_knockdown": false,
		},
		"low_punch": {
			"attack_id": "low_punch",
			"startup": 0.03,
			"active": 0.05,
			"recovery": 0.05,
			"hitbox_size": Vector2(96.0, 40.0),
			"hitbox_offset": Vector2(68.0, -5.0),
			"damage": 3.0,
			"chip_damage": 0.2,
			"knockback": Vector2(120.0, 0.0),
			"hitstun": 0.115,
			"blockstun": 0.12,
			"hit_height": HitboxScript.HitHeight.MID,
			"causes_knockdown": false,
		},
		"high_kick": {
			"attack_id": "high_kick",
			"startup": 0.09,
			"active": 0.10,
			"recovery": 0.18,
			"hitbox_size": Vector2(116.0, 46.0),
			"hitbox_offset": Vector2(80.0, -54.0),
			"damage": 5.0,
			"chip_damage": 0.25,
			"knockback": Vector2(210.0, 0.0),
			"hitstun": 0.30,
			"blockstun": 0.18,
			"hit_height": HitboxScript.HitHeight.HIGH,
			"causes_knockdown": false,
		},
		"low_kick": {
			"attack_id": "low_kick",
			"startup": 0.07,
			"active": 0.09,
			"recovery": 0.15,
			"hitbox_size": Vector2(110.0, 42.0),
			"hitbox_offset": Vector2(76.0, 46.0),
			"damage": 5.0,
			"chip_damage": 0.25,
			"knockback": Vector2(140.0, 0.0),
			"hitstun": 0.22,
			"blockstun": 0.14,
			"hit_height": HitboxScript.HitHeight.LOW,
			"causes_knockdown": false,
		},
		"sweep": {
			"attack_id": "sweep",
			"startup": 0.10,
			"active": 0.12,
			"recovery": 0.26,
			"hitbox_size": Vector2(132.0, 40.0),
			"hitbox_offset": Vector2(90.0, 88.0),
			"hurtbox_profile": "crouch",
			"damage": 5.0,
			"chip_damage": 0.25,
			"knockback": Vector2(120.0, -180.0),
			"hitstun": 0.35,
			"blockstun": 0.20,
			"hit_height": HitboxScript.HitHeight.LOW,
			"causes_knockdown": true,
			"knockdown_type": KnockdownType.STANDARD,
		},
		"spinning_kick": {
			"attack_id": "spinning_kick",
			"startup": 0.11,
			"active": 0.12,
			"recovery": 0.24,
			"hitbox_size": Vector2(128.0, 52.0),
			"hitbox_offset": Vector2(76.0, -28.0),
			"damage": 7.0,
			"chip_damage": 0.4,
			"knockback": Vector2(520.0, -340.0),
			"hitstun": 0.34,
			"blockstun": 0.22,
			"hit_height": HitboxScript.HitHeight.MID,
			"causes_knockdown": true,
			"knockdown_type": KnockdownType.HORIZONTAL,
		},
		"uppercut": {
			"attack_id": "uppercut",
			"startup": 0.12,
			"active": 0.16,
			"recovery": 0.22,
			"hitbox_size": Vector2(82.0, 130.0),
			"hitbox_offset": Vector2(60.0, -65.0),
			"damage": 9.0,
			"chip_damage": 0.4,
			"knockback": Vector2(120.0, -820.0),
			"hitstun": 0.42,
			"blockstun": 0.22,
			"hit_height": HitboxScript.HitHeight.MID,
			"causes_knockdown": true,
			"knockdown_type": KnockdownType.VERTICAL,
		},
		"spinning_punch": {
			"attack_id": "spinning_punch",
			"startup": 0.09,
			"active": 0.11,
			"recovery": 0.22,
			"hitbox_size": Vector2(124.0, 48.0),
			"hitbox_offset": Vector2(68.0, -24.0),
			"damage": 6.0,
			"chip_damage": 0.25,
			"knockback": Vector2(250.0, -60.0),
			"hitstun": 0.30,
			"blockstun": 0.18,
			"hit_height": HitboxScript.HitHeight.MID,
			"causes_knockdown": false,
		},
		"crouch_punch": {
			"attack_id": "crouch_punch",
			"startup": 0.05,
			"active": 0.08,
			"recovery": 0.12,
			"hitbox_size": Vector2(96.0, 38.0),
			"hitbox_offset": Vector2(68.0, 46.0),
			"hurtbox_profile": "crouch",
			"damage": 3.0,
			"chip_damage": 0.2,
			"knockback": Vector2(110.0, 0.0),
			"hitstun": 0.20,
			"blockstun": 0.12,
			"hit_height": HitboxScript.HitHeight.MID,
			"causes_knockdown": false,
		},
		"crouch_kick": {
			"attack_id": "crouch_kick",
			"startup": 0.06,
			"active": 0.09,
			"recovery": 0.15,
			"hitbox_size": Vector2(112.0, 38.0),
			"hitbox_offset": Vector2(78.0, 68.0),
			"hurtbox_profile": "crouch",
			"damage": 3.0,
			"chip_damage": 0.2,
			"knockback": Vector2(130.0, 0.0),
			"hitstun": 0.22,
			"blockstun": 0.14,
			"hit_height": HitboxScript.HitHeight.LOW,
			"causes_knockdown": false,
		},
		"flying_kick": {
			"attack_id": "flying_kick",
			"startup": 0.05,
			"active": 1.20,
			"recovery": 0.10,
			"cancel_on_land": true,
			"hitbox_size": Vector2(59.0, 52.0),
			"hitbox_offset": Vector2(105.5, 64.0),
			"hurtbox_profile": "flying_attack",
			"damage": 8.0,
			"chip_damage": 0.4,
			"knockback": Vector2(240.0, -220.0),
			"hitstun": 0.32,
			"blockstun": 0.18,
			"hit_height": HitboxScript.HitHeight.HIGH,
			"causes_knockdown": true,
			"knockdown_type": KnockdownType.STANDARD,
		},
		"flying_punch": {
			"attack_id": "flying_punch",
			"startup": 0.04,
			"active": 1.20,
			"recovery": 0.10,
			"cancel_on_land": true,
			"hitbox_size": Vector2(52.0, 44.0),
			"hitbox_offset": Vector2(96.0, -18.0),
			"hurtbox_profile": "flying_attack",
			"damage": 5.0,
			"chip_damage": 0.25,
			"knockback": Vector2(170.0, -80.0),
			"hitstun": 0.26,
			"blockstun": 0.15,
			"hit_height": HitboxScript.HitHeight.HIGH,
			"causes_knockdown": false,
		},
	}


## Métodos virtuais para os lutadores herdados registrarem comandos e ataques específicos.
func _registrar_comandos_personagem() -> void:
	pass


func _registrar_ataques_personagem() -> void:
	pass


func registrar_ataque(attack_id: String, dados: Dictionary) -> void:
	var entry := dados.duplicate(true)
	entry["attack_id"] = attack_id
	_attack_catalog[attack_id] = entry


# --- ORIENTAÇÃO AUTOMÁTICA E PUSHBOX ---
func _encontrar_oponente_automatico() -> void:
	if is_instance_valid(opponent):
		atualizar_orientacao()
		return

	var tree := get_tree()
	if tree == null:
		return

	for node in tree.get_nodes_in_group("lutadores"):
		if node == self:
			continue
		if node is LutadorBase and node.player_id != player_id:
			opponent = node
			atualizar_orientacao()
			return


func set_opponent(target: Node2D) -> void:
	opponent = target
	atualizar_orientacao()


func atualizar_orientacao() -> void:
	if not is_on_floor() or is_attacking:
		return
	if current_state in [State.HITSTUN, State.BLOCKSTUN, State.KNOCKDOWN, State.KO]:
		return
	if not is_instance_valid(opponent):
		return

	var dx := opponent.global_position.x - global_position.x
	if absf(dx) <= 1.0:
		return

	_aplicar_orientacao(1 if dx > 0.0 else -1)


func _aplicar_orientacao(novo_facing: int) -> void:
	var mudou := novo_facing != facing_direction
	facing_direction = novo_facing
	_atualizar_sprite_transform()
	if hitbox:
		hitbox.set_facing(facing_direction)
	if mudou:
		facing_changed.emit(facing_direction)


func set_sprite_base_offset(new_offset: Vector2) -> void:
	_base_sprite_offset = new_offset
	_atualizar_sprite_transform()


func _atualizar_sprite_transform() -> void:
	if sprite:
		sprite.flip_h = (facing_direction < 0)
		sprite.offset = Vector2(_base_sprite_offset.x * float(facing_direction), _base_sprite_offset.y)


func _set_collision_shape_profile(mode: String) -> void:
	if _shape_mode == mode:
		return
	_shape_mode = mode
	if shape == null:
		return

	var cap := shape.shape as CapsuleShape2D
	if cap == null:
		cap = CapsuleShape2D.new()
		shape.shape = cap

	match mode:
		"crouching":
			cap.radius = 36.0
			cap.height = 90.0
			shape.position = Vector2(0.0, 65.0)
		"airborne":
			cap.radius = 34.0
			cap.height = 90.0
			shape.position = Vector2(0.0, -10.0)
		_:
			cap.radius = 36.0
			cap.height = 140.0
			shape.position = Vector2(0.0, 40.0)


func get_collision_vertical_bounds() -> Vector2:
	if shape and shape.shape is CapsuleShape2D:
		var cap := shape.shape as CapsuleShape2D
		var center_y := global_position.y + shape.position.y
		var half_h := cap.height * 0.5
		return Vector2(center_y - half_h, center_y + half_h)
	return Vector2(global_position.y - 70.0, global_position.y + 70.0)


func _resolver_separacao_oponente() -> void:
	if not is_instance_valid(opponent):
		return
	if current_state == State.KO:
		return
	if opponent is LutadorBase:
		if opponent.current_state == State.KO:
			return
		var my_y := get_collision_vertical_bounds()
		var opp_y: Vector2 = opponent.get_collision_vertical_bounds()
		# Só empurra horizontalmente se houver sobreposição vertical entre as collision shapes
		if my_y.y <= opp_y.x or opp_y.y <= my_y.x:
			return
	else:
		var dy := absf(opponent.global_position.y - global_position.y)
		if dy >= 140.0:
			return

	var dx := global_position.x - opponent.global_position.x
	var abs_dx := absf(dx)
	if abs_dx >= pushbox_min_distance:
		return

	var push_dir := -float(facing_direction)
	if abs_dx > 0.01:
		push_dir = signf(dx)
	var overlap := (pushbox_min_distance - abs_dx) * 0.5
	global_position.x += push_dir * overlap
	opponent.global_position.x -= push_dir * overlap


# --- ANIMAÇÕES E DISPARO DE ATAQUES ---
func _ao_iniciar_animacao(_nome_anim: String) -> void:
	pass


func tocar_animacao(nome_anim: String) -> void:
	if anim and anim.has_animation(nome_anim) and anim.current_animation != nome_anim:
		_ao_iniciar_animacao(nome_anim)
		anim.play(nome_anim)


func tocar_primeira_animacao(candidatas: Array[String]) -> void:
	if anim == null:
		return
	for nome in candidatas:
		if anim.has_animation(nome):
			if anim.assigned_animation != nome:
				_ao_iniciar_animacao(nome)
				anim.play(nome)
			return


func tocar_no_ultimo_frame(candidatas: Array[String]) -> void:
	if anim == null:
		return
	for nome in candidatas:
		if anim.has_animation(nome):
			var animation: Animation = anim.get_animation(nome)
			_ao_iniciar_animacao(nome)
			anim.play(nome)
			if animation:
				anim.seek(animation.length, true)
				anim.pause()
			return


func executar_ataque(attack_id: String) -> void:
	is_attacking = true
	current_attack_id = attack_id
	_attack_elapsed = 0.0
	_attack_hitbox_triggered = false
	_attack_hitbox_closed = false
	_attack_started_in_air = not is_on_floor()

	if _attack_catalog.has(attack_id):
		_current_attack_data = _attack_catalog[attack_id].duplicate(true)
	else:
		_current_attack_data = {
			"attack_id": attack_id,
			"startup": 0.06,
			"active": 0.10,
			"recovery": maxf(0.05, attack_fallback_duration - 0.16),
			"hitbox_size": Vector2(70.0, 40.0),
			"hitbox_offset": Vector2(60.0, 0.0),
			"damage": 10.0,
			"chip_damage": 2.0,
			"knockback": Vector2(150.0, 0.0),
			"hitstun": 0.13,
			"blockstun": 0.14,
			"hit_height": HitboxScript.HitHeight.MID,
			"causes_knockdown": false,
		}

	_transition_to(State.ATTACK, true)
	attack_started.emit(attack_id)

	match attack_id:
		"special_1":
			executar_especial_1()
		"special_2":
			executar_especial_2()
		"special_3":
			executar_especial_3()
		"special_4":
			executar_especial_4()

	if anim and anim.has_animation(attack_id):
		_ao_iniciar_animacao(attack_id)
		anim.play(attack_id)


func _on_animation_finished(anim_name: StringName) -> void:
	if current_state == State.KO and String(anim_name) in ["ko", "knockdown", "idle"]:
		_ko_anim_finished = true
	elif current_state == State.ATTACK and String(anim_name) == current_attack_id:
		if bool(_current_attack_data.get("cancel_on_land", false)) and not is_on_floor():
			return
		_finalizar_ataque()


func _finalizar_ataque() -> void:
	if current_state != State.ATTACK:
		return
	is_attacking = false
	if is_on_floor():
		atualizar_orientacao()
		_atualizar_estado_locomocao_chao(_get_move_h_axis())
	else:
		_transition_to(State.JUMP if velocity.y < 0.0 else State.FALL)


# --- MÉTODOS VIRTUAIS (4 golpes especiais + IA da CPU) ---
func _process_cpu_input(delta: float) -> void:
	if fighter_ai:
		fighter_ai.update(self, opponent, delta)


func executar_especial_1() -> void:
	pass


func executar_especial_2() -> void:
	pass


func executar_especial_3() -> void:
	pass


func executar_especial_4() -> void:
	pass
