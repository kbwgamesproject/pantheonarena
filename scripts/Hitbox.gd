class_name Hitbox
extends Area2D

## Área de ataque do lutador. Espelha automaticamente sua posição conforme o lado que o lutador olha,
## evita acerto duplicado no mesmo golpe e encaminha os metadados do impacto à Hurtbox atingida.

signal hit_landed(target_hurtbox: Area2D, hit_data: Dictionary)

enum HitHeight {
	HIGH,
	MID,
	LOW,
}

@export var fighter: Node = null

var is_active: bool = false
var current_hit_data: Dictionary = {}
var _base_offset: Vector2 = Vector2(60.0, 0.0)
var _facing_direction: int = 1
var _hit_targets: Array[Node] = []

@onready var shape_node: CollisionShape2D = $HitboxShape


func _ready() -> void:
	if fighter == null:
		fighter = get_parent()

	# Hitbox apenas monitora Hurtboxes (mask 3 = bit 4)
	collision_layer = 0
	collision_mask = 4
	monitoring = false
	monitorable = false

	if shape_node:
		if shape_node.shape == null:
			var rect := RectangleShape2D.new()
			rect.size = Vector2(70.0, 40.0)
			shape_node.shape = rect
		else:
			shape_node.shape = shape_node.shape.duplicate()
		shape_node.disabled = true

	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)


func set_facing(facing: int) -> void:
	_facing_direction = 1 if facing >= 0 else -1
	_apply_offset()


func activate(hit_data: Dictionary, box_size: Vector2, box_offset: Vector2, facing: int) -> void:
	_hit_targets.clear()
	current_hit_data = hit_data.duplicate(true)
	_base_offset = box_offset
	_facing_direction = 1 if facing >= 0 else -1
	is_active = true

	if shape_node:
		if shape_node.shape is RectangleShape2D:
			(shape_node.shape as RectangleShape2D).size = box_size
		else:
			var rect := RectangleShape2D.new()
			rect.size = box_size
			shape_node.shape = rect
		_apply_offset()
		shape_node.disabled = false

	monitoring = true
	# Verifica imediatamente sobreposições já existentes no frame de ativação
	call_deferred("_check_initial_overlaps")


func deactivate() -> void:
	is_active = false
	current_hit_data.clear()
	_hit_targets.clear()
	set_deferred("monitoring", false)
	if shape_node:
		shape_node.set_deferred("disabled", true)


func _apply_offset() -> void:
	if shape_node:
		shape_node.position = Vector2(_base_offset.x * float(_facing_direction), _base_offset.y)


func _check_initial_overlaps() -> void:
	if not is_active or not monitoring:
		return
	for area in get_overlapping_areas():
		_try_hit_area(area)


func _on_area_entered(area: Area2D) -> void:
	if not is_active:
		return
	_try_hit_area(area)


func _try_hit_area(area: Area2D) -> void:
	if area == null:
		return
	if not area.has_method("receive_hit"):
		return

	var target_fighter: Node = area.get("fighter")
	if target_fighter == fighter:
		return

	var dedup_key: Node = target_fighter if target_fighter != null else area
	if dedup_key in _hit_targets:
		return

	_hit_targets.append(dedup_key)
	var payload := current_hit_data.duplicate(true)
	payload["attacker"] = fighter
	payload["attacker_facing"] = _facing_direction

	area.receive_hit(payload)
	hit_landed.emit(area, payload)
