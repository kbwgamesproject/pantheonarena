class_name Pan
extends "res://scripts/LutadorPadrao.gd"

## PAN - lutador de Pantheon Arena.

const FIGHTER_NAME := "PAN"
const SPRITE_BASE_PATH := "res://sprites/pan/"


func _ready() -> void:
	fighter_name = FIGHTER_NAME
	sprite_base_path = SPRITE_BASE_PATH
	placeholder_tint = Color(0.95, 0.20, 0.25)
	cpu_difficulty = CpuDifficulty.BOSS
	super._ready()


func _registrar_comandos_personagem() -> void:
	# Sequências dos 4 golpes especiais serão definidas posteriormente
	pass


func executar_especial_1() -> void:
	pass


func executar_especial_2() -> void:
	pass


func executar_especial_3() -> void:
	pass


func executar_especial_4() -> void:
	pass
