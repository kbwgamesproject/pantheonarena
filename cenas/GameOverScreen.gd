extends Control

## Tela provisória de GAME OVER exibida ao recusar Continue ou esgotar os 3 continues.
## Ao pressionar qualquer botão/tecla, retorna para a tela inicial em "PRESS START BUTTON".

const GAME_OVER_BG_PATH := "res://sprites/ui/game_over_bg.png"
const TITLE_SCENE := "res://cenas/title_screen.tscn"

@export var input_delay: float = 0.5

@onready var background_image: TextureRect = $BackgroundImage
@onready var prompt_label: Label = $PromptLabel

var _elapsed: float = 0.0
var _blink_timer: float = 0.0
var _transitioned: bool = false


func _ready() -> void:
	background_image.texture = _carregar_textura(GAME_OVER_BG_PATH)
	prompt_label.visible = false


func _process(delta: float) -> void:
	if _transitioned:
		return

	_elapsed += delta
	if _elapsed >= input_delay:
		_blink_timer += delta
		if _blink_timer >= 0.45:
			_blink_timer = 0.0
			prompt_label.visible = not prompt_label.visible


func _input(event: InputEvent) -> void:
	if _transitioned or _elapsed < input_delay:
		return

	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventJoypadButton:
		pressed = event.pressed
	elif event is InputEventMouseButton:
		pressed = event.pressed

	if pressed:
		_voltar_press_start()


func _voltar_press_start() -> void:
	if _transitioned:
		return
	_transitioned = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.skip_title_press_start = false
	get_tree().change_scene_to_file(TITLE_SCENE)


func _carregar_textura(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null
