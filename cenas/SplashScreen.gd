extends Control

## Tela inicial de abertura: "KBW Games Apresenta" com fade-in no início e fade-out no final.

const LOGO_IMAGE_PATH := "res://sprites/ui/kbw_logo.png"
const NEXT_SCENE := "res://cenas/title_screen.tscn"

@export var fade_in_duration: float = 1.0
@export var hold_duration: float = 1.8
@export var fade_out_duration: float = 1.0

@onready var logo_container: CenterContainer = $LogoContainer
@onready var logo_texture: TextureRect = $LogoContainer/VBox/LogoImage
@onready var logo_fallback: Label = $LogoContainer/VBox/LogoFallback

var _transitioning: bool = false
var _can_skip: bool = false


func _ready() -> void:
	if ResourceLoader.exists(LOGO_IMAGE_PATH):
		var tex := load(LOGO_IMAGE_PATH) as Texture2D
		if tex != null:
			logo_texture.texture = tex
			logo_texture.visible = true
			logo_fallback.visible = false
	else:
		logo_texture.visible = false
		logo_fallback.visible = true

	logo_container.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(logo_container, "modulate:a", 1.0, fade_in_duration)
	tween.tween_callback(func(): _can_skip = true)
	tween.tween_interval(hold_duration)
	tween.tween_property(logo_container, "modulate:a", 0.0, fade_out_duration)
	tween.tween_callback(_ir_para_title)


func _process(_delta: float) -> void:
	if not _can_skip or _transitioning:
		return
	if Input.is_action_just_pressed("p1_start") or Input.is_action_just_pressed("p2_start") or Input.is_action_just_pressed("ui_accept"):
		_transitioning = true
		var skip_tween := create_tween()
		skip_tween.tween_property(logo_container, "modulate:a", 0.0, 0.35)
		skip_tween.tween_callback(_ir_para_title)


func _ir_para_title() -> void:
	if get_tree():
		get_tree().change_scene_to_file(NEXT_SCENE)
