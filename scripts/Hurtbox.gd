class_name Hurtbox
extends Area2D

## Área vulnerável do lutador que recebe impactos de Hitboxes adversárias.
## Ajusta automaticamente seu tamanho entre posturas (em pé 120x220, agachado, no ar, caído).

signal hit_received(hit_data: Dictionary)

@export var fighter: Node = null
@export var standing_size: Vector2 = Vector2(100.0, 210.0)
@export var standing_offset: Vector2 = Vector2(0.0, 5.0)
@export var crouch_size: Vector2 = Vector2(120.0, 136.0)
@export var crouch_offset: Vector2 = Vector2(0.0, 42.0) ## Mantém a base nos pés (y = +110)
@export var air_size: Vector2 = Vector2(110.0, 180.0)
@export var air_offset: Vector2 = Vector2(0.0, -10.0)
@export var flying_attack_size: Vector2 = Vector2(120.0, 110.0) ## Metade da altura em pé (220 / 2 = 110)
@export var flying_attack_offset: Vector2 = Vector2(0.0, -15.0)
@export var knockdown_size: Vector2 = Vector2(180.0, 70.0)
@export var knockdown_offset: Vector2 = Vector2(0.0, 75.0)

var is_invulnerable: bool = false

@onready var shape_node: CollisionShape2D = $HurtboxShape


func _ready() -> void:
	if fighter == null:
		fighter = get_parent()

	# Hurtbox apenas é detectada por Hitboxes (layer 3 = bit 4)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	if shape_node:
		if shape_node.shape == null:
			var rect := RectangleShape2D.new()
			rect.size = standing_size
			shape_node.shape = rect
		else:
			shape_node.shape = shape_node.shape.duplicate()

	set_standing()


func set_box_profile(box_size: Vector2, box_offset: Vector2) -> void:
	if shape_node == null:
		return
	if shape_node.shape is RectangleShape2D:
		var rect := shape_node.shape as RectangleShape2D
		rect.size = box_size
	else:
		var rect := RectangleShape2D.new()
		rect.size = box_size
		shape_node.shape = rect
	shape_node.position = box_offset


func set_standing() -> void:
	set_box_profile(standing_size, standing_offset)


func set_crouching() -> void:
	set_box_profile(crouch_size, crouch_offset)


func set_airborne() -> void:
	set_box_profile(air_size, air_offset)


func set_flying_attack() -> void:
	set_box_profile(flying_attack_size, flying_attack_offset)


func set_knockdown() -> void:
	set_box_profile(knockdown_size, knockdown_offset)


func set_invulnerable(value: bool) -> void:
	is_invulnerable = value
	set_deferred("monitorable", not value)
	if shape_node:
		shape_node.set_deferred("disabled", value)


func receive_hit(hit_data: Dictionary) -> void:
	if is_invulnerable:
		return
	hit_received.emit(hit_data)
	if fighter and fighter.has_method("receber_golpe"):
		fighter.receber_golpe(hit_data)
