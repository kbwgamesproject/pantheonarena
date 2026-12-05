extends Control

## Tela de Título de Pantheon Arena:
## Exibe o logo do título e "PRESS START BUTTON" piscando; após Start, exibe ARCADE, VS MODE e OPTIONS.

const TITLE_BG_PATH := "res://sprites/ui/title_bg.png"
const TITLE_IMAGE_PATH := "res://sprites/ui/title_logo.png"
const SELECAO_SCENE := "res://cenas/selecao_lutador.tscn"
const OPTIONS_SCENE := "res://cenas/options_screen.tscn"

enum MenuOption {
	ARCADE,
	VS_MODE,
	OPTIONS,
}

const OPTION_LABELS: Array[String] = ["ARCADE", "VS MODE", "OPTIONS"]

@onready var background_image: TextureRect = $BackgroundImage
@onready var title_image: TextureRect = $TitleImage
@onready var title_fallback: Label = $TitleFallback
@onready var press_start_label: Label = $LowerArea/PressStartLabel
@onready var menu_box: VBoxContainer = $LowerArea/MenuBox
@onready var option_nodes: Array[Label] = [
	$LowerArea/MenuBox/OptArcade,
	$LowerArea/MenuBox/OptVsMode,
	$LowerArea/MenuBox/OptOptions,
]

var awaiting_start: bool = true
var selected_index: int = 0
var _blink_timer: float = 0.0


func _ready() -> void:
	if ResourceLoader.exists(TITLE_BG_PATH):
		background_image.texture = load(TITLE_BG_PATH) as Texture2D
	elif FileAccess.file_exists(TITLE_BG_PATH):
		var bg_img := Image.load_from_file(ProjectSettings.globalize_path(TITLE_BG_PATH))
		if bg_img != null:
			background_image.texture = ImageTexture.create_from_image(bg_img)

	if ResourceLoader.exists(TITLE_IMAGE_PATH):
		var tex := load(TITLE_IMAGE_PATH) as Texture2D
		if tex != null:
			title_image.texture = tex
			title_image.visible = true
			title_fallback.visible = false
	else:
		title_image.visible = false
		title_fallback.visible = true

	awaiting_start = true
	press_start_label.visible = true
	menu_box.visible = false
	_atualizar_selecao_visual()

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.skip_title_press_start:
		gs.skip_title_press_start = false
		_abrir_menu()


func _process(delta: float) -> void:
	if awaiting_start:
		_blink_timer += delta
		if _blink_timer >= 0.45:
			_blink_timer = 0.0
			press_start_label.visible = not press_start_label.visible

		if GameState.is_advance_just_pressed(0):
			_abrir_menu()
		return

	if Input.is_action_just_pressed("p1_up") or Input.is_action_just_pressed("p2_up") or Input.is_action_just_pressed("ui_up"):
		selected_index = posmod(selected_index - 1, OPTION_LABELS.size())
		_atualizar_selecao_visual()
	elif Input.is_action_just_pressed("p1_down") or Input.is_action_just_pressed("p2_down") or Input.is_action_just_pressed("ui_down"):
		selected_index = posmod(selected_index + 1, OPTION_LABELS.size())
		_atualizar_selecao_visual()
	elif GameState.is_advance_just_pressed(0):
		_confirmar_opcao()


func _abrir_menu() -> void:
	awaiting_start = false
	press_start_label.visible = false
	menu_box.visible = true
	_atualizar_selecao_visual()


func _atualizar_selecao_visual() -> void:
	for i in range(option_nodes.size()):
		var lbl := option_nodes[i]
		if i == selected_index:
			lbl.text = "> " + OPTION_LABELS[i] + " <"
			lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
		else:
			lbl.text = OPTION_LABELS[i]
			lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.90, 1.0))


func _confirmar_opcao() -> void:
	match selected_index:
		MenuOption.ARCADE:
			GameState.current_mode = GameState.GameMode.ARCADE
			get_tree().change_scene_to_file(SELECAO_SCENE)
		MenuOption.VS_MODE:
			GameState.current_mode = GameState.GameMode.VS_MODE
			get_tree().change_scene_to_file(SELECAO_SCENE)
		MenuOption.OPTIONS:
			get_tree().change_scene_to_file(OPTIONS_SCENE)
