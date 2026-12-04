class_name Lutador11
extends "res://scripts/LutadorPadrao.gd"

## LUTADOR 11 - lutador de Pantheon Arena.

const FIGHTER_NAME := "LUTADOR 11"
const SPRITE_BASE_PATH := "res://sprites/lutador11/"


func _ready() -> void:
	fighter_name = FIGHTER_NAME
	sprite_base_path = SPRITE_BASE_PATH
	placeholder_tint = Color(0.95, 0.50, 0.70)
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
