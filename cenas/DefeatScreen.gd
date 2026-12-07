extends Control

## Tela de Derrota / Continue no modo Arcade:
## Semelhante à Tela de Vitória, exibindo a imagem do lutador do jogador derrotado,
## a pergunta "Continue?" e as opções "Yes" / "No" (até 3 continues).

const DEFEAT_BG_PATH := "res://sprites/ui/defeat_bg.png"
const ARENA_SCENE := "res://cenas/cath_church.tscn"
const GAME_OVER_SCENE := "res://cenas/game_over_screen.tscn"

@export var input_delay: float = 0.45

@onready var background_image: TextureRect = $BackgroundImage
@onready var defeat_label: Label = $DefeatLabel
@onready var defeat_portrait: TextureRect = $DefeatPortrait
@onready var continue_label: Label = $ContinuePanel/ContinueLabel
@onready var opt_yes: Label = $ContinuePanel/OptionsRow/OptYes
@onready var opt_no: Label = $ContinuePanel/OptionsRow/OptNo

var selected_index: int = 0 ## 0 = YES, 1 = NO
var _elapsed: float = 0.0
var _transitioned: bool = false


func _ready() -> void:
	background_image.texture = _carregar_textura(DEFEAT_BG_PATH)
	var gs := get_node_or_null("/root/GameState")
	var player_fighter_id := "priest_muscle"
	var continues_left := 3

	if gs != null:
		player_fighter_id = gs.p1_fighter_id
		continues_left = gs.arcade_continues
		var info: Dictionary = gs.get_fighter_info(player_fighter_id)
		defeat_label.text = "%s DEFEATED" % info["name"]
		defeat_portrait.texture = _carregar_textura(gs.get_defeat_portrait_path(player_fighter_id))
	else:
		defeat_label.text = "PRIEST MUSCLE DEFEATED"

	continue_label.text = "CONTINUE? (%d)" % continues_left
	selected_index = 0
	_atualizar_selecao_visual()


func _process(delta: float) -> void:
	if _transitioned:
		return

	_elapsed += delta
	if _elapsed < input_delay:
		return

	if (
		Input.is_action_just_pressed("p1_left")
		or Input.is_action_just_pressed("p1_right")
		or Input.is_action_just_pressed("p1_up")
		or Input.is_action_just_pressed("p1_down")
		or Input.is_action_just_pressed("p2_left")
		or Input.is_action_just_pressed("p2_right")
		or Input.is_action_just_pressed("p2_up")
		or Input.is_action_just_pressed("p2_down")
		or Input.is_action_just_pressed("ui_left")
		or Input.is_action_just_pressed("ui_right")
	):
		selected_index = 1 - selected_index
		_atualizar_selecao_visual()
		return

	var gs := get_node_or_null("/root/GameState")
	var advance := GameState.is_advance_just_pressed(0) if gs != null else (
		Input.is_action_just_pressed("p1_start") or Input.is_action_just_pressed("p1_high_kick")
	)
	if advance:
		_confirmar_opcao()


func _atualizar_selecao_visual() -> void:
	if selected_index == 0:
		opt_yes.text = "> YES <"
		opt_yes.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
		opt_no.text = "NO"
		opt_no.add_theme_color_override("font_color", Color(0.85, 0.85, 0.90, 1.0))
	else:
		opt_yes.text = "YES"
		opt_yes.add_theme_color_override("font_color", Color(0.85, 0.85, 0.90, 1.0))
		opt_no.text = "> NO <"
		opt_no.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35, 1.0))


func _confirmar_opcao() -> void:
	if _transitioned:
		return
	_transitioned = true

	var gs := get_node_or_null("/root/GameState")
	if selected_index == 0 and (gs == null or gs.use_arcade_continue()):
		get_tree().change_scene_to_file(ARENA_SCENE)
	else:
		get_tree().change_scene_to_file(GAME_OVER_SCENE)


func _carregar_textura(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null
