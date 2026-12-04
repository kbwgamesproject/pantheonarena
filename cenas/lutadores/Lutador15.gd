class_name Lutador15
extends "res://scripts/LutadorPadrao.gd"

## LUTADOR 15 - lutador de Pantheon Arena.

const FIGHTER_NAME := "LUTADOR 15"
const SPRITE_BASE_PATH := "res://sprites/lutador15/"


func _ready() -> void:
	fighter_name = FIGHTER_NAME
	sprite_base_path = SPRITE_BASE_PATH
	placeholder_tint = Color(0.70, 0.45, 0.45)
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
