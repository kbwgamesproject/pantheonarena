class_name PriestMuscle
extends LutadorBase

## Priest Muscle – primeiro lutador jogável de Pantheon Arena.
## Spritesheet: uma PNG por animação (faixa horizontal), com largura/altura adequadas a cada movimento
## e offset automático mantendo o centro/pés do corpo alinhados à origem (0,0).
## Poderes especiais: Holy Crush (uppercut giratório sagrado) e Divine Shield (escudo temporário).

const FIGHTER_NAME := "PRIEST MUSCLE"
const SPRITE_BASE_PATH := "res://sprites/priest_muscle/"
const SHIELD_DURATION := 1.8

# Mapeamento: nome_animação -> { file, frames, fps, frame_size (Vector2i), offset (Vector2) }
# Padrão de coordenadas: corpo em pé = 120x220 (centro 0,0; x=-60..+60; pés em y=+110).
# Offsets positivos em X estendem o quadro para frente (espelhados automaticamente quando vira à esquerda).
# Offsets negativos em Y estendem o quadro para cima mantendo os pés em y=+110.
const ANIMATION_DEFINITIONS: Dictionary = {
	# Movimentação e guarda
	"idle":           {"file": "idle.png",           "frames": 6, "fps": 8,  "frame_size": Vector2i(120, 220), "offset": Vector2(0, 0)},
	"walk_forward":   {"file": "walk_forward.png",   "frames": 8, "fps": 10, "frame_size": Vector2i(130, 220), "offset": Vector2(5, 0)},
	"walk_back":      {"file": "walk_back.png",      "frames": 8, "fps": 10, "frame_size": Vector2i(130, 220), "offset": Vector2(-5, 0)},
	"run":            {"file": "run.png",            "frames": 6, "fps": 14, "frame_size": Vector2i(150, 220), "offset": Vector2(15, 0)},
	"crouch":         {"file": "crouch.png",         "frames": 4, "fps": 10, "frame_size": Vector2i(130, 220), "offset": Vector2(0, 0)},
	"jump":           {"file": "jump.png",           "frames": 4, "fps": 10, "frame_size": Vector2i(140, 220), "offset": Vector2(0, 0)},
	"fall":           {"file": "fall.png",           "frames": 3, "fps": 10, "frame_size": Vector2i(140, 220), "offset": Vector2(0, 0)},
	"block":          {"file": "block.png",          "frames": 3, "fps": 10, "frame_size": Vector2i(120, 220), "offset": Vector2(0, 0)},
	"crouch_block":   {"file": "crouch_block.png",   "frames": 3, "fps": 10, "frame_size": Vector2i(130, 220), "offset": Vector2(0, 0)},

	# Golpes básicos (quadros alargados para frente para acomodar projeção dos membros)
	"high_punch":     {"file": "high_punch.png",     "frames": 4, "fps": 20, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"low_punch":      {"file": "low_punch.png",      "frames": 4, "fps": 20, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"high_kick":      {"file": "high_kick.png",      "frames": 5, "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(40, 0)},
	"low_kick":       {"file": "low_kick.png",       "frames": 5, "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(40, 0)},
	"crouch_punch":   {"file": "crouch_punch.png",   "frames": 4, "fps": 20, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"crouch_kick":    {"file": "crouch_kick.png",    "frames": 5, "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(40, 0)},
	"flying_punch":   {"file": "flying_punch.png",   "frames": 4, "fps": 16, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"flying_kick":    {"file": "flying_kick.png",    "frames": 4, "fps": 14, "frame_size": Vector2i(200, 220), "offset": Vector2(30, 0)},

	# Combinações (alcance > 120 px)
	"sweep":          {"file": "sweep.png",          "frames": 5, "fps": 16, "frame_size": Vector2i(220, 220), "offset": Vector2(50, 0)},
	"spinning_kick":  {"file": "spinning_kick.png",  "frames": 6, "fps": 16, "frame_size": Vector2i(220, 220), "offset": Vector2(30, 0)},
	"uppercut":       {"file": "uppercut.png",       "frames": 5, "fps": 18, "frame_size": Vector2i(160, 260), "offset": Vector2(20, -20)},
	"spinning_punch": {"file": "spinning_punch.png", "frames": 5, "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(30, 0)},

	# Reações / Queda (comporta hurtbox deitado 180 x 70)
	"hitstun":        {"file": "hitstun.png",        "frames": 3, "fps": 12, "frame_size": Vector2i(150, 220), "offset": Vector2(-15, 0)},
	"knockdown":      {"file": "knockdown.png",      "frames": 5, "fps": 10, "frame_size": Vector2i(220, 220), "offset": Vector2(0, 0)},
	"ko":             {"file": "ko.png",             "frames": 6, "fps": 8,  "frame_size": Vector2i(220, 220), "offset": Vector2(0, 0)},

	# Especiais
	"holy_crush":     {"file": "holy_crush.png",     "frames": 7, "fps": 18, "frame_size": Vector2i(180, 270), "offset": Vector2(25, -25)},
	"divine_shield":  {"file": "divine_shield.png",  "frames": 5, "fps": 14, "frame_size": Vector2i(140, 220), "offset": Vector2(0, 0)},
}

var _shield_active: bool = false
var _shield_timer: float = 0.0


func _ready() -> void:
	max_health = 100.0
	walk_speed = 210.0
	run_speed = 340.0
	jump_velocity = -560.0
	jump_horizontal_speed = 230.0

	super._ready()
	_carregar_animacoes()


func _process(delta: float) -> void:
	if _shield_active:
		_shield_timer -= delta
		if _shield_timer <= 0.0:
			_shield_active = false
			if hurtbox and current_state != State.KO and current_state != State.KNOCKDOWN:
				hurtbox.set_invulnerable(false)


func _registrar_comandos_personagem() -> void:
	# Holy Crush: Baixo > Baixo-Frente > Frente + Triângulo
	fighter_input.register_command({
		"id": "holy_crush",
		"actions": ["high_punch"],
		"sequence": [
			FighterInputScript.RelDir.DOWN,
			FighterInputScript.RelDir.DOWN_FORWARD,
			FighterInputScript.RelDir.FORWARD,
		],
		"air_state": FighterInputScript.AirState.GROUNDED,
		"priority": 350,
	})
	# Divine Shield: Baixo > Baixo-Trás > Trás + L1
	fighter_input.register_command({
		"id": "divine_shield",
		"actions": ["block"],
		"sequence": [
			FighterInputScript.RelDir.DOWN,
			FighterInputScript.RelDir.DOWN_BACK,
			FighterInputScript.RelDir.BACK,
		],
		"air_state": FighterInputScript.AirState.GROUNDED,
		"priority": 350,
	})


func _registrar_ataques_personagem() -> void:
	registrar_ataque("holy_crush", {
		"startup":          0.10,
		"active":           0.16,
		"recovery":         0.30,
		"hitbox_size":      Vector2(96.0, 155.0),
		"hitbox_offset":    Vector2(66.0, -78.0),
		"damage":           28.0,
		"chip_damage":      6.0,
		"knockback":        Vector2(220.0, -520.0),
		"hitstun":          0.60,
		"blockstun":        0.30,
		"hit_height":       HitboxScript.HitHeight.MID,
		"causes_knockdown": true,
	})
	registrar_ataque("divine_shield", {
		"startup":          0.08,
		"active":           0.00,
		"recovery":         0.20,
		"hitbox_size":      Vector2.ZERO,
		"hitbox_offset":    Vector2.ZERO,
		"damage":           0.0,
		"chip_damage":      0.0,
		"knockback":        Vector2.ZERO,
		"hitstun":          0.0,
		"blockstun":        0.0,
		"hit_height":       HitboxScript.HitHeight.MID,
		"causes_knockdown": false,
	})


func executar_ataque(attack_id: String) -> void:
	super.executar_ataque(attack_id)
	if attack_id == "divine_shield":
		executar_especial_1()


func executar_especial_1() -> void:
	_shield_active = true
	_shield_timer = SHIELD_DURATION
	if hurtbox:
		hurtbox.set_invulnerable(true)


# --- SINCRONIZAÇÃO DE OFFSET E CARREGAMENTO DE ANIMAÇÕES ---
func _ao_iniciar_animacao(nome_anim: String) -> void:
	if ANIMATION_DEFINITIONS.has(nome_anim):
		set_sprite_base_offset(ANIMATION_DEFINITIONS[nome_anim]["offset"])
	else:
		set_sprite_base_offset(Vector2.ZERO)


func _carregar_animacoes() -> void:
	if anim == null:
		return

	var lib: AnimationLibrary
	if anim.has_animation_library(""):
		lib = anim.get_animation_library("")
		for existing in lib.get_animation_list():
			if existing != StringName("_RESET"):
				lib.remove_animation(existing)
	else:
		lib = AnimationLibrary.new()
		anim.add_animation_library("", lib)

	for anim_name in ANIMATION_DEFINITIONS:
		var def: Dictionary = ANIMATION_DEFINITIONS[anim_name]
		var texture_path: String = SPRITE_BASE_PATH + def["file"]
		var num_frames: int = int(def["frames"])
		var fps: float = float(def["fps"])
		var frame_size: Vector2i = def["frame_size"]
		var duration: float = float(num_frames) / fps

		var texture: Texture2D
		if ResourceLoader.exists(texture_path):
			texture = load(texture_path) as Texture2D
		else:
			texture = _criar_placeholder_texture(num_frames, frame_size)

		if texture == null:
			continue

		var animation := Animation.new()
		animation.length = duration
		animation.loop_mode = _loop_mode_para(anim_name)

		var tex_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(tex_track, "Sprite:texture")
		animation.track_insert_key(tex_track, 0.0, texture)
		animation.value_track_set_update_mode(tex_track, Animation.UPDATE_DISCRETE)

		var hf_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(hf_track, "Sprite:hframes")
		animation.track_insert_key(hf_track, 0.0, num_frames)
		animation.value_track_set_update_mode(hf_track, Animation.UPDATE_DISCRETE)

		var vf_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(vf_track, "Sprite:vframes")
		animation.track_insert_key(vf_track, 0.0, 1)
		animation.value_track_set_update_mode(vf_track, Animation.UPDATE_DISCRETE)

		var frame_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(frame_track, "Sprite:frame")
		animation.value_track_set_update_mode(frame_track, Animation.UPDATE_DISCRETE)
		for i in range(num_frames):
			animation.track_insert_key(frame_track, float(i) / fps, i)

		lib.add_animation(anim_name, animation)

	tocar_primeira_animacao(["idle"])


func _loop_mode_para(anim_name: String) -> int:
	const LOOPING := [
		"idle", "walk_forward", "walk_back", "run", "hitstun",
	]
	if anim_name in LOOPING:
		return Animation.LOOP_LINEAR
	return Animation.LOOP_NONE


func _criar_placeholder_texture(num_frames: int, frame_size: Vector2i) -> ImageTexture:
	var frame_w: int = frame_size.x
	var frame_h: int = frame_size.y
	var img_w: int = frame_w * num_frames
	var img := Image.create(img_w, frame_h, false, Image.FORMAT_RGBA8)

	var hue_step := 1.0 / maxf(1.0, float(num_frames))
	for i in range(num_frames):
		var base_color := Color.from_hsv(hue_step * float(i), 0.55, 0.75)
		var border_color := Color(0.1, 0.1, 0.1)
		var cell_rect := Rect2i(i * frame_w, 0, frame_w, frame_h)
		img.fill_rect(cell_rect, base_color)
		# Bordas leves com fill_rect (muito mais rápido que loop pixel a pixel)
		img.fill_rect(Rect2i(i * frame_w, 0, frame_w, 1), border_color)
		img.fill_rect(Rect2i(i * frame_w, frame_h - 1, frame_w, 1), border_color)
		img.fill_rect(Rect2i(i * frame_w, 0, 1, frame_h), border_color)
		img.fill_rect(Rect2i(i * frame_w + frame_w - 1, 0, 1, frame_h), border_color)

	return ImageTexture.create_from_image(img)
