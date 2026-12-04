class_name PriestMuscle
extends "res://scripts/LutadorPadrao.gd"

## Priest Muscle – primeiro lutador jogável de Pantheon Arena.
## Herda animações, física e golpes universais de LutadorPadrao/LutadorBase.

const FIGHTER_NAME := "PRIEST MUSCLE"
const SPRITE_BASE_PATH := "res://sprites/priest_muscle/"


func _ready() -> void:
	fighter_name = FIGHTER_NAME
	sprite_base_path = SPRITE_BASE_PATH
	placeholder_tint = Color.WHITE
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
