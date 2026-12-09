class_name PlayerRig
extends Node3D
## Debug-only Quaternius humanoid placeholder for the player. The GLB is a
## visual child only; its materials are replaced with slate so it reads as the
## player rather than the crimson enemy rigs. Locomotion is selected from the
## controller's horizontal speed and ground state.

enum Locomotion { IDLE, WALK, JOG, SPRINT }

const RIG_SCENE: PackedScene = preload("res://assets/models/enemies/quaternius/UAL1_Standard.glb")
const SLATE_ALBEDO: Color = Color(0.17, 0.27, 0.36, 1.0)
const IDLE_SPEED_MPS: float = 0.1
const WALK_MAX_SPEED_RATIO: float = 0.6
const SPRINT_MIN_SPEED_RATIO: float = 1.2
const ANIM_IDLE: StringName = &"Idle"
const ANIM_WALK: StringName = &"Walk"
const ANIM_JOG: StringName = &"Jog_Fwd"
const ANIM_SPRINT: StringName = &"Sprint"

var placeholder_material: StandardMaterial3D
var current_locomotion: Locomotion = Locomotion.IDLE

var _rig_model: Node3D = null
var _anim_player: AnimationPlayer = null
var _locomotion_state: int = -1


func _ready() -> void:
	visible = false
	_spawn_rig()
	_play_locomotion(Locomotion.IDLE)


func get_rig_model() -> Node3D:
	return _rig_model


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func set_dev_visible(enabled: bool) -> void:
	visible = enabled


func is_dev_visible() -> bool:
	return visible


func update_locomotion(
	velocity: Vector3,
	is_grounded: bool,
	is_sprinting: bool,
	walk_speed: float,
) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var bucket: Locomotion = locomotion_for(horizontal_speed, is_grounded, is_sprinting, walk_speed)
	_play_locomotion(bucket)


static func locomotion_for(
	horizontal_speed: float,
	is_grounded: bool,
	is_sprinting: bool,
	walk_speed: float,
) -> Locomotion:
	if not is_grounded or horizontal_speed < IDLE_SPEED_MPS:
		return Locomotion.IDLE
	if is_sprinting or horizontal_speed >= walk_speed * SPRINT_MIN_SPEED_RATIO:
		return Locomotion.SPRINT
	if horizontal_speed >= walk_speed * WALK_MAX_SPEED_RATIO:
		return Locomotion.JOG
	return Locomotion.WALK


func _spawn_rig() -> void:
	var rig_instance: Node = RIG_SCENE.instantiate()
	_rig_model = rig_instance as Node3D
	if _rig_model == null:
		rig_instance.queue_free()
		return
	_rig_model.name = "RigModel"
	add_child(_rig_model)
	_apply_placeholder_material(_rig_model)
	_anim_player = _find_anim_player()
	if _anim_player != null:
		_anim_player.root_motion_track = NodePath("")


func _apply_placeholder_material(root: Node) -> void:
	placeholder_material = StandardMaterial3D.new()
	placeholder_material.resource_name = "PlayerSlatePlaceholder"
	placeholder_material.albedo_color = SLATE_ALBEDO
	placeholder_material.metallic = 0.1
	placeholder_material.roughness = 0.7
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	for mesh_node: Node in meshes:
		var mesh: MeshInstance3D = mesh_node as MeshInstance3D
		if mesh != null:
			mesh.material_override = placeholder_material


func _find_anim_player() -> AnimationPlayer:
	var found: Array[Node] = find_children("AnimationPlayer", "AnimationPlayer", true, false)
	if found.is_empty():
		return null
	return found[0] as AnimationPlayer


func _play_locomotion(bucket: Locomotion) -> void:
	current_locomotion = bucket
	if _anim_player == null or bucket == _locomotion_state:
		return
	var anim: StringName = _resolve_locomotion_anim(_animation_name_for(bucket))
	if anim.is_empty():
		return
	_locomotion_state = bucket
	_anim_player.play(anim)


func _animation_name_for(bucket: Locomotion) -> String:
	match bucket:
		Locomotion.WALK:
			return String(ANIM_WALK)
		Locomotion.JOG:
			return String(ANIM_JOG)
		Locomotion.SPRINT:
			return String(ANIM_SPRINT)
		_:
			return String(ANIM_IDLE)


func _resolve_locomotion_anim(base: String) -> StringName:
	if _anim_player.has_animation(base):
		return StringName(base)
	for lib: StringName in _anim_player.get_animation_library_list():
		var candidate: String = String(lib) + "/" + base
		if _anim_player.has_animation(candidate):
			return StringName(candidate)
	return &""
