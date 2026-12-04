class_name PriestMuscle
extends LutadorBase

## Priest Muscle – primeiro lutador jogável de Pantheon Arena.
## Spritesheet: uma PNG por animação (faixa horizontal), com largura/altura adequadas a cada movimento
## e offset automático mantendo o centro/pés do corpo alinhados à origem (0,0).
## Possui 4 slots de golpes especiais (em branco, prontos para definição futura) e animação de vitória de 3 s.

const FIGHTER_NAME := "PRIEST MUSCLE"
const SPRITE_BASE_PATH := "res://sprites/priest_muscle/"
const SPECIAL_SLOTS: Array[String] = ["special_1", "special_2", "special_3", "special_4"]

# Mapeamento: nome_animação -> { file, frames, fps, frame_size (Vector2i), offset (Vector2) }
const ANIMATION_DEFINITIONS: Dictionary = {
	# Movimentação e guarda
	"idle":           {"file": "idle.png",           "frames": 6,  "fps": 8,  "frame_size": Vector2i(120, 220), "offset": Vector2(0, 0)},
	"walk_forward":   {"file": "walk_forward.png",   "frames": 8,  "fps": 13, "frame_size": Vector2i(130, 220), "offset": Vector2(5, 0)},
	"walk_back":      {"file": "walk_back.png",      "frames": 8,  "fps": 13, "frame_size": Vector2i(130, 220), "offset": Vector2(-5, 0)},
	"run":            {"file": "run.png",            "frames": 6,  "fps": 18, "frame_size": Vector2i(150, 220), "offset": Vector2(15, 0)},
	"crouch":         {"file": "crouch.png",         "frames": 4,  "fps": 10, "frame_size": Vector2i(130, 220), "offset": Vector2(0, 0)},
	"jump":           {"file": "jump.png",           "frames": 4,  "fps": 14, "frame_size": Vector2i(140, 220), "offset": Vector2(0, 0)},
	"fall":           {"file": "fall.png",           "frames": 3,  "fps": 14, "frame_size": Vector2i(140, 220), "offset": Vector2(0, 0)},
	"block":          {"file": "block.png",          "frames": 3,  "fps": 40, "frame_size": Vector2i(120, 220), "offset": Vector2(0, 0)},
	"crouch_block":   {"file": "crouch_block.png",   "frames": 3,  "fps": 40, "frame_size": Vector2i(130, 220), "offset": Vector2(0, 0)},

	# Golpes básicos
	"high_punch":     {"file": "high_punch.png",     "frames": 4,  "fps": 20, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"low_punch":      {"file": "low_punch.png",      "frames": 4,  "fps": 20, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"high_kick":      {"file": "high_kick.png",      "frames": 5,  "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(40, 0)},
	"low_kick":       {"file": "low_kick.png",       "frames": 5,  "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(40, 0)},
	"crouch_punch":   {"file": "crouch_punch.png",   "frames": 4,  "fps": 20, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"crouch_kick":    {"file": "crouch_kick.png",    "frames": 5,  "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(40, 0)},
	"flying_punch":   {"file": "flying_punch.png",   "frames": 4,  "fps": 16, "frame_size": Vector2i(180, 220), "offset": Vector2(30, 0)},
	"flying_kick":    {"file": "flying_kick.png",    "frames": 4,  "fps": 14, "frame_size": Vector2i(200, 220), "offset": Vector2(30, 0)},

	# Combinações
	"sweep":          {"file": "sweep.png",          "frames": 5,  "fps": 16, "frame_size": Vector2i(220, 220), "offset": Vector2(50, 0)},
	"spinning_kick":  {"file": "spinning_kick.png",  "frames": 6,  "fps": 16, "frame_size": Vector2i(220, 220), "offset": Vector2(30, 0)},
	"uppercut":       {"file": "uppercut.png",       "frames": 5,  "fps": 18, "frame_size": Vector2i(160, 260), "offset": Vector2(20, -20)},
	"spinning_punch": {"file": "spinning_punch.png", "frames": 5,  "fps": 18, "frame_size": Vector2i(200, 220), "offset": Vector2(30, 0)},

	# Reações / Queda / Vitória
	"hitstun":        {"file": "hitstun.png",        "frames": 3,  "fps": 12, "frame_size": Vector2i(150, 220), "offset": Vector2(-15, 0)},
	"knockdown":      {"file": "knockdown.png",      "frames": 5,  "fps": 10, "frame_size": Vector2i(220, 220), "offset": Vector2(0, 0)},
	"ko":             {"file": "ko.png",             "frames": 6,  "fps": 8,  "frame_size": Vector2i(220, 220), "offset": Vector2(0, 0)},
	"victory":        {"file": "victory.png",        "frames": 24, "fps": 8,  "frame_size": Vector2i(220, 220), "offset": Vector2(0, 0)},
}


func _ready() -> void:
	max_health = 100.0
	walk_speed = 270.0
	run_speed = 520.0
	jump_velocity = -790.0
	jump_horizontal_speed = 335.0
	jump_gravity_scale = 2.0
	fall_gravity_scale = 2.3

	super._ready()
	_carregar_animacoes()


func _registrar_comandos_personagem() -> void:
	# Os 4 golpes especiais serão associados às sequências de comando posteriormente:
	# special_1, special_2, special_3, special_4
	pass


func _registrar_ataques_personagem() -> void:
	# 4 slots de golpes especiais pré-definidos em branco para configuração futura
	for special_id in SPECIAL_SLOTS:
		registrar_ataque(special_id, {
			"startup":          0.08,
			"active":           0.10,
			"recovery":         0.16,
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


func executar_especial_1() -> void:
	pass


func executar_especial_2() -> void:
	pass


func executar_especial_3() -> void:
	pass


func executar_especial_4() -> void:
	pass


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
		img.fill_rect(Rect2i(i * frame_w, 0, frame_w, 1), border_color)
		img.fill_rect(Rect2i(i * frame_w, frame_h - 1, frame_w, 1), border_color)
		img.fill_rect(Rect2i(i * frame_w, 0, 1, frame_h), border_color)
		img.fill_rect(Rect2i(i * frame_w + frame_w - 1, 0, 1, frame_h), border_color)

	return ImageTexture.create_from_image(img)
