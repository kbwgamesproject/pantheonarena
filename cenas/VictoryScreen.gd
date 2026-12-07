extends Control

## Tela de Vitória pós-luta:
## Topo: "NOME_DO_LUTADOR WINS"
## Centro/baixo: imagem grande do lutador vencedor comemorando + tempo para áudio do locutor.
## Após min_wait_duration, qualquer jogador avança com Start ou Bola.

const VICTORY_BG_PATH := "res://sprites/ui/victory_bg.png"
const TITLE_SCENE := "res://cenas/title_screen.tscn"
const VS_SCREEN_SCENE := "res://cenas/vs_screen.tscn"
const DEFEAT_SCREEN_SCENE := "res://cenas/defeat_screen.tscn"
const GAME_OVER_SCENE := "res://cenas/game_over_screen.tscn"
const CREDITOS_SCENE := "res://cenas/creditos.tscn"

@export var min_wait_duration: float = 2.6

@onready var background_image: TextureRect = $BackgroundImage
@onready var winner_label: Label = $WinnerLabel
@onready var winner_portrait: TextureRect = $WinnerPortrait
@onready var prompt_label: Label = $PromptLabel
@onready var announcer_player: AudioStreamPlayer = $AnnouncerAudio

var _elapsed: float = 0.0
var _can_advance: bool = false
var _transitioned: bool = false


func _ready() -> void:
	background_image.texture = _carregar_textura(VICTORY_BG_PATH)
	prompt_label.visible = false
	var gs := get_node_or_null("/root/GameState")
	var winner_id := "priest_muscle"
	var winner_pid := 1

	if gs != null:
		winner_id = gs.last_winner_fighter_id
		winner_pid = gs.last_winner_player_id
		var info: Dictionary = gs.get_fighter_info(winner_id)
		winner_label.text = "%s WINS" % info["name"]
		winner_portrait.texture = _carregar_textura(gs.get_victory_portrait_path(winner_id))
	else:
		winner_label.text = "PRIEST MUSCLE WINS"

	_tocar_audio_vitoria(winner_pid)


func _process(delta: float) -> void:
	if _transitioned:
		return

	_elapsed += delta
	if not _can_advance and _elapsed >= min_wait_duration:
		_can_advance = true
		_atualizar_prompt()

	if not _can_advance:
		return

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.is_advance_just_pressed(0):
		_avancar()
	elif gs == null and (Input.is_action_just_pressed("p1_start") or Input.is_action_just_pressed("p1_high_kick") or Input.is_action_just_pressed("p2_start") or Input.is_action_just_pressed("p2_high_kick")):
		_avancar()
	elif gs != null and gs.current_mode == gs.GameMode.ARCADE and gs.last_winner_player_id == 2 and gs.is_back_just_pressed(0):
		_voltar_title()


func _atualizar_prompt() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.current_mode == gs.GameMode.ARCADE and gs.last_winner_player_id == 2:
		prompt_label.text = "START / BOLA: Tentar Novamente   |   SELECT / X: Menu"
		prompt_label.visible = true
	else:
		prompt_label.visible = false


func _tocar_audio_vitoria(winner_pid: int) -> void:
	if announcer_player == null:
		return
	var base := "res://audios/player_%d_wins" % winner_pid
	for ext: String in [".wav", ".ogg", ".mp3"]:
		var path: String = base + ext
		if ResourceLoader.exists(path):
			announcer_player.stream = load(path) as AudioStream
			announcer_player.play()
			return


func _avancar() -> void:
	if _transitioned:
		return
	_transitioned = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if gs.current_mode == gs.GameMode.VS_MODE:
			gs.skip_title_press_start = true
			get_tree().change_scene_to_file(TITLE_SCENE)
			return
		if gs.current_mode == gs.GameMode.ARCADE:
			if gs.last_winner_player_id == 1:
				if gs.advance_arcade():
					get_tree().change_scene_to_file(VS_SCREEN_SCENE)
				else:
					get_tree().change_scene_to_file(CREDITOS_SCENE)
			else:
				if gs.arcade_continues > 0:
					get_tree().change_scene_to_file(DEFEAT_SCREEN_SCENE)
				else:
					get_tree().change_scene_to_file(GAME_OVER_SCENE)
			return
	get_tree().change_scene_to_file(TITLE_SCENE)


func _voltar_title() -> void:
	if _transitioned:
		return
	_transitioned = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.skip_title_press_start = true
	get_tree().change_scene_to_file(TITLE_SCENE)


func _carregar_textura(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null:
			return ImageTexture.create_from_image(img)
	return null
