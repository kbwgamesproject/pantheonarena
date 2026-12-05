extends Control

## Tela de Opções (em branco por enquanto — será implementada posteriormente).

const TITLE_SCENE := "res://cenas/title_screen.tscn"


func _process(_delta: float) -> void:
	if GameState.is_back_just_pressed(0) or GameState.is_advance_just_pressed(0):
		GameState.skip_title_press_start = true
		get_tree().change_scene_to_file(TITLE_SCENE)
