class_name HazardPad
extends Area3D
## Damage-over-time floor pad. Emits hazard_tick while any body remains inside.

signal hazard_tick(damage: float, attack_type: int)

const PAD_SIZE: Vector3 = Vector3(3.0, 0.12, 3.0)
const PAD_ALBEDO: Color = Color(0.55, 0.05, 0.8, 0.9)
const PAD_EMISSION: Color = Color(0.85, 0.15, 1.0, 1.0)

@export var damage_per_second: float = 14.0
@export var attack_type: int = DamageType.Type.DOPPLER

var _bodies_inside: Array[Node3D] = []


func _enter_tree() -> void:
	add_to_group(HazardLink.GROUP)


func _ready() -> void:
	_ensure_collision_shape()
	_ensure_visual()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	step_hazard(delta)


func step_hazard(delta: float) -> void:
	if delta <= 0.0 or damage_per_second <= 0.0:
		return
	if not _has_valid_body():
		return
	hazard_tick.emit(damage_per_second * delta, attack_type)


func _has_valid_body() -> bool:
	for body: Node3D in _bodies_inside:
		if is_instance_valid(body):
			return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if not _bodies_inside.has(body):
		_bodies_inside.append(body)


func _on_body_exited(body: Node3D) -> void:
	_bodies_inside.erase(body)


func _ensure_collision_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape3D:
			return
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = PAD_SIZE
	shape_node.shape = box
	add_child(shape_node)


func _ensure_visual() -> void:
	if get_node_or_null("HazardPlate") != null:
		return
	var plate: CSGBox3D = CSGBox3D.new()
	plate.name = "HazardPlate"
	plate.size = PAD_SIZE
	plate.use_collision = false
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = PAD_ALBEDO
	material.emission_enabled = true
	material.emission = PAD_EMISSION
	material.emission_energy_multiplier = 2.4
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plate.material = material
	add_child(plate)
