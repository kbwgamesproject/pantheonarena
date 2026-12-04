extends Control

## Tela final de congratulações e créditos rolando para cima ao derrotar o Boss (PAN).

const TITLE_SCENE := "res://cenas/title_screen.tscn"

@export var scroll_speed: float = 55.0

@onready var credits_box: VBoxContainer = $CreditsBox

var _elapsed: float = 0.0
var _exiting: bool = false


func _ready() -> void:
	# Começa logo abaixo da borda inferior da tela (480 px)
	credits_box.position.y = 490.0


func _process(delta: float) -> void:
	if _exiting:
		return

	_elapsed += delta
	credits_box.position.y -= scroll_speed * delta

	if (credits_box.position.y + credits_box.size.y) < -20.0:
		_voltar_title()
		return

	if _elapsed >= 2.0 and (
		Input.is_action_just_pressed("p1_start")
		or Input.is_action_just_pressed("p2_start")
		or Input.is_action_just_pressed("ui_accept")
	):
		_voltar_title()


func _voltar_title() -> void:
	if _exiting:
		return
	_exiting = true
	get_tree().change_scene_to_file(TITLE_SCENE)
