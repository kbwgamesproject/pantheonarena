extends Control

## Tela de Opções (em branco por enquanto — será implementada posteriormente).

const TITLE_SCENE := "res://cenas/title_screen.tscn"


func _process(_delta: float) -> void:
	if (
		Input.is_action_just_pressed("p1_start")
		or Input.is_action_just_pressed("p2_start")
		or Input.is_action_just_pressed("p1_select")
		or Input.is_action_just_pressed("p2_select")
		or Input.is_action_just_pressed("ui_cancel")
	):
		get_tree().change_scene_to_file(TITLE_SCENE)
