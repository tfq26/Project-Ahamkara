class_name FirstPersonArms
extends Node3D
## Manages first-person WRAD ARMS (CC0) model: skin, visibility, and grip
## positioning. Attached as a child of the weapon viewmodel's Pivot so arms
## inherit all procedural sway, bob, recoil, and reload motion automatically.
## Call Down: parent sets [member first_person_visible] and reads grip offsets.

@export var grip_profile: ArmData.GripProfile = ArmData.GripProfile.DEFAULT

var arm_data: ArmData = preload("res://data/viewmodel/default_arm_data.tres")
var _arms_instance: Node3D = null
var _skin_material: StandardMaterial3D = null

@onready var _first_person_visible: bool = true:
	set(value):
		_first_person_visible = value
		_apply_visibility()


func _ready() -> void:
	_apply_grip_offset()
	_spawn_arms()


func _exit_tree() -> void:
	if is_instance_valid(_arms_instance):
		_arms_instance.queue_free()
	_arms_instance = null


func is_visible_in_first_person() -> bool:
	return _first_person_visible


func set_first_person_visible(visible_fp: bool) -> void:
	_first_person_visible = visible_fp


func set_arm_data(new_data: ArmData) -> void:
	if new_data == null:
		return
	arm_data = new_data
	_apply_grip_offset()
	_apply_skin()


func _apply_grip_offset() -> void:
	if arm_data != null:
		position = arm_data.get_grip_offset(grip_profile)


func _spawn_arms() -> void:
	if arm_data == null or arm_data.arms_glb_path.is_empty():
		return

	var glb: PackedScene = load(arm_data.arms_glb_path) as PackedScene
	if glb == null:
		push_error("FirstPersonArms: failed to load arms GLB at %s" % arm_data.arms_glb_path)
		return

	var instance: Node = glb.instantiate()
	_arms_instance = instance as Node3D
	if _arms_instance == null:
		instance.queue_free()
		push_error("FirstPersonArms: arms GLB root is not a Node3D")
		return

	_arms_instance.name = "ArmsModel"
	add_child(_arms_instance)
	_ensure_skin_material()
	_apply_skin()
	_apply_visibility()


func _ensure_skin_material() -> void:
	if _skin_material == null:
		_skin_material = StandardMaterial3D.new()
		_skin_material.resource_name = "ArmsSkin"
		_skin_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_skin_material.roughness = 0.7


func _apply_skin() -> void:
	_ensure_skin_material()

	if _arms_instance == null or arm_data == null or arm_data.skin_texture.is_empty():
		return

	var texture: Texture2D = load(arm_data.skin_texture) as Texture2D
	if texture != null:
		_skin_material.albedo_texture = texture

	var meshes: Array[Node] = _arms_instance.find_children("*", "MeshInstance3D", true, false)
	for mesh_node: Node in meshes:
		var mesh: MeshInstance3D = mesh_node as MeshInstance3D
		if mesh != null:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.material_override = _skin_material


func _apply_visibility() -> void:
	if _arms_instance != null:
		_arms_instance.visible = _first_person_visible
