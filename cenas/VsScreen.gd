extends Control

## Tela de "Encarada" (VS Screen) exibida antes de cada luta:
## Lutador 1 em destaque à esquerda e elevado; "VS" grande ao centro;
## Lutador 2 muito grande à direita e mais abaixo.

const ARENA_SCENE := "res://cenas/cath_church.tscn"
const SELECAO_SCENE := "res://cenas/selecao_lutador.tscn"

@export var display_duration: float = 2.6
@export var skip_delay: float = 0.5

@onready var p1_portrait: TextureRect = $P1Portrait
@onready var p2_portrait: TextureRect = $P2Portrait
@onready var p1_name_label: Label = $P1NameLabel
@onready var p2_name_label: Label = $P2NameLabel
@onready var arena_label: Label = $ArenaLabel

var _elapsed: float = 0.0
var _transitioned: bool = false


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	var p1_id := "priest_muscle"
	var p2_id := "lutador2"
	var arena_id := "priest_muscle_arena"

	if gs != null:
		p1_id = gs.p1_fighter_id
		p2_id = gs.p2_fighter_id
		arena_id = gs.selected_arena_id

		var p1_info: Dictionary = gs.get_fighter_info(p1_id)
		var p2_info: Dictionary = gs.get_fighter_info(p2_id)
		var arena_info: Dictionary = gs.get_arena_info(arena_id)

		p1_name_label.text = p1_info["name"]
		p2_name_label.text = p2_info["name"]
		arena_label.text = arena_info["name"]
		p1_portrait.texture = _carregar_textura(gs.get_vs_portrait_path(p1_id))
		p2_portrait.texture = _carregar_textura(gs.get_vs_portrait_path(p2_id))


func _process(delta: float) -> void:
	if _transitioned:
		return

	_elapsed += delta
	if _elapsed >= display_duration:
		_ir_para_luta()
		return

	if _elapsed >= skip_delay:
		var gs := get_node_or_null("/root/GameState")
		if GameState.is_advance_just_pressed(0):
			_ir_para_luta()
		elif gs != null and GameState.is_back_just_pressed(0) and (gs.current_mode == gs.GameMode.VS_MODE or gs.arcade_stage_index == 0):
			_voltar_selecao()


func _voltar_selecao() -> void:
	if _transitioned:
		return
	_transitioned = true
	get_tree().change_scene_to_file(SELECAO_SCENE)


func _ir_para_luta() -> void:
	if _transitioned:
		return
	_transitioned = true
	get_tree().change_scene_to_file(ARENA_SCENE)


func _carregar_textura(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null
