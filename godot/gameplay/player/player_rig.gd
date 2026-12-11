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
const WEAPON_STATE_HOLDING: StringName = &"holding"
const WEAPON_STATE_AIMING: StringName = &"aiming"
const WEAPON_STATE_SHOT: StringName = &"shot"
const WEAPON_STATE_RELOAD: StringName = &"reload"
const HEAD_BONE_NAME: StringName = &"Head"
const RIGHT_HAND_BONE_NAME: StringName = &"hand_r"
const HEAD_RENDER_LAYER: int = 2

var placeholder_material: StandardMaterial3D
var current_locomotion: Locomotion = Locomotion.IDLE

var _rig_model: Node3D = null
var _anim_player: AnimationPlayer = null
var _head_attachment: BoneAttachment3D = null
var _right_hand_attachment: BoneAttachment3D = null
var _weapon_held: bool = false
var _weapon_aiming: bool = false
var _weapon_action: StringName = &""
var _weapon_action_animation: StringName = &""


func _ready() -> void:
	visible = false
	_spawn_rig()
	_play_locomotion(Locomotion.IDLE)


func get_rig_model() -> Node3D:
	return _rig_model


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func get_head_bone_attachment() -> BoneAttachment3D:
	return _head_attachment


func get_right_hand_bone_attachment() -> BoneAttachment3D:
	return _right_hand_attachment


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


func set_weapon_state(weapon_held: bool, is_aiming: bool) -> void:
	_weapon_held = weapon_held
	_weapon_aiming = weapon_held and is_aiming
	if _weapon_action.is_empty():
		_play_current_animation()


func on_weapon_shot(_hit: bool) -> void:
	_play_weapon_action(WEAPON_STATE_SHOT)


func on_weapon_reload() -> void:
	_play_weapon_action(WEAPON_STATE_RELOAD)


func animation_for_state(state: StringName) -> StringName:
	match state:
		WEAPON_STATE_HOLDING:
			return &"Pistol_Idle"
		WEAPON_STATE_AIMING:
			return &"Pistol_Aim_Neutral"
		WEAPON_STATE_SHOT:
			return &"Pistol_Shoot"
		WEAPON_STATE_RELOAD:
			return &"Pistol_Reload"
		_:
			return &""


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
	_setup_bone_attachments()
	_anim_player = _find_anim_player()
	if _anim_player != null:
		_anim_player.root_motion_track = NodePath("")
		_anim_player.animation_finished.connect(_on_animation_finished)


func _setup_bone_attachments() -> void:
	var skeleton: Skeleton3D = _rig_model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	if skeleton.find_bone(String(HEAD_BONE_NAME)) >= 0:
		_head_attachment = _make_bone_attachment(skeleton, "HeadAttachment", HEAD_BONE_NAME)
	if skeleton.find_bone(String(RIGHT_HAND_BONE_NAME)) >= 0:
		_right_hand_attachment = _make_bone_attachment(
			skeleton, "RightHandAttachment", RIGHT_HAND_BONE_NAME
		)


func _make_bone_attachment(
	skeleton: Skeleton3D, attachment_name: String, bone_name: StringName
) -> BoneAttachment3D:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	attachment.name = attachment_name
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	return attachment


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
			var mesh_name: String = String(mesh.name).to_lower()
			if mesh_name.contains("head") or mesh_name.contains("face"):
				mesh.set_layer_mask_value(HEAD_RENDER_LAYER, true)


func _find_anim_player() -> AnimationPlayer:
	var found: Array[Node] = find_children("AnimationPlayer", "AnimationPlayer", true, false)
	if found.is_empty():
		return null
	return found[0] as AnimationPlayer


func _play_locomotion(bucket: Locomotion) -> void:
	current_locomotion = bucket
	if _weapon_held or not _weapon_action.is_empty():
		return
	_play_current_animation()


func _play_current_animation() -> void:
	if _anim_player == null:
		return
	var anim_name: StringName = &""
	if _weapon_held:
		var weapon_state: StringName = (
			WEAPON_STATE_AIMING if _weapon_aiming else WEAPON_STATE_HOLDING
		)
		anim_name = animation_for_state(weapon_state)
	else:
		anim_name = StringName(_animation_name_for(current_locomotion))
	var anim: StringName = AnimationLibraryLookup.resolve(_anim_player, String(anim_name))
	if anim.is_empty():
		return
	if _anim_player.current_animation == anim and _anim_player.is_playing():
		return
	_anim_player.play(anim)


func _play_weapon_action(state: StringName) -> void:
	if _anim_player == null:
		return
	var anim: StringName = AnimationLibraryLookup.resolve(
		_anim_player, String(animation_for_state(state))
	)
	if anim.is_empty():
		return
	_weapon_action = state
	_weapon_action_animation = anim
	_anim_player.play(anim)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name != _weapon_action_animation:
		return
	_weapon_action = &""
	_weapon_action_animation = &""
	_play_current_animation()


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
