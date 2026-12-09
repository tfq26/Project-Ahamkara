class_name CombatTarget
extends Node3D
## Respawning crimson enemy with a real-head crit zone, mesh-fit shield glow,
## hit flinches, and death animation.

signal damaged(amount: float, is_crit: bool, hit_position: Vector3)
signal eliminated(hit_position: Vector3)
signal respawned
signal shield_broken_changed(shield_type: int, hit_position: Vector3)

const HEAD_BONE_NAME: StringName = &"Head"
const CHEST_BONE_NAME: StringName = &"spine_03"
const HEAD_HITBOX_OFFSET_Y: float = 0.12
const CRIMSON_BODY_ALBEDO: Color = Color(0.55, 0.02, 0.05)
const CRIMSON_JOINT_ALBEDO: Color = Color(0.3, 0.01, 0.03)
const EYE_WHITE: Color = Color(1.0, 1.0, 1.0)
const CORE_WHITE: Color = Color(1.0, 1.0, 1.0)
const CRIT_FLASH_COLOR: Color = Color(1.0, 0.8, 0.35)
const EYE_OFFSET: Vector3 = Vector3(0.042, 0.115, 0.108)
const EYE_RADIUS: float = 0.022
const CORE_OFFSET: Vector3 = Vector3(0.0, 0.06, 0.135)
const CORE_RADIUS: float = 0.038

@export var data: TargetData = preload("res://data/combat/target_standard.tres")
@export var strafe_distance_override: float = -1.0
@export var strafe_speed_override: float = -1.0
@export var has_shield: bool = false
@export var shield_type: int = DamageType.Type.PHOTON
@export_range(0.0, 500.0, 1.0) var max_shield: float = 60.0

@export_group("Enemy Identity")
@export var body_albedo: Color = CRIMSON_BODY_ALBEDO
@export var joint_albedo: Color = CRIMSON_JOINT_ALBEDO

var shield_component: HealthShieldComponent

var _current_health: float = 0.0
var _is_alive: bool = true
var _respawn_remaining: float = 0.0
var _anim_player: AnimationPlayer = null
var _locomotion_state: int = -1
var _strafe_walking: bool = false
var _flinch_active: bool = false
var _flinch_anim: StringName = &""
var _hit_flash_remaining: float = 0.0
var _flash_is_crit: bool = false
var _strafe_phase: float = 0.0
var _visual_root: Node3D = null
var _rig_model: Node3D = null
var _skeleton: Skeleton3D = null
var _head_bone_idx: int = -1
var _body_hitbox: HitboxZone = null
var _head_hitbox: HitboxZone = null
var _body_materials: Array[StandardMaterial3D] = []
var _body_base_albedos: Array[Color] = []
var _body_collision_layer: int = 1
var _body_collision_mask: int = 1
var _head_collision_layer: int = 1
var _head_collision_mask: int = 1
var _shield_visual: ShieldShellVisual = null


func _init() -> void:
	if data != null:
		_current_health = data.max_health


func _ready() -> void:
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	_rig_model = get_node_or_null("VisualRoot/RigModel") as Node3D
	_body_hitbox = get_node_or_null("VisualRoot/BodyHitbox") as HitboxZone
	_head_hitbox = get_node_or_null("VisualRoot/HeadHitbox") as HitboxZone

	if data != null:
		_current_health = data.max_health
	_is_alive = true

	if _body_hitbox != null:
		_body_collision_layer = _body_hitbox.collision_layer
		_body_collision_mask = _body_hitbox.collision_mask
		_body_hitbox.configure_target(self)

	if _head_hitbox != null:
		_head_collision_layer = _head_hitbox.collision_layer
		_head_collision_mask = _head_hitbox.collision_mask
		_head_hitbox.configure_target(self)

	_anim_player = _find_anim_player()
	if _anim_player != null:
		_anim_player.animation_finished.connect(_on_animation_finished)

	_apply_enemy_identity()
	_sync_head_hitbox()
	_set_locomotion_anim(false)
	_set_hitboxes_active(true)
	_setup_shield()


func _process(delta: float) -> void:
	step_target(delta)


func apply_hit(
	base_damage: float,
	is_crit: bool,
	zone_multiplier: float,
	hit_position: Vector3 = Vector3.ZERO,
	attack_type: int = DamageType.Type.MECH,
) -> Dictionary:
	var result: Dictionary = {
		"accepted": false,
		"damage": 0.0,
		"is_crit": is_crit,
		"killed": false,
		"remaining_health": _current_health,
	}
	if not _is_alive or data == null:
		return result

	if has_shield and shield_component != null:
		return _apply_shielded_hit(
			base_damage, is_crit, zone_multiplier, hit_position, attack_type, result
		)

	# UNSHIELDED legacy path — exact original math, no damage-type modifiers.
	var multiplier: float = maxf(zone_multiplier, 0.0)
	if is_crit:
		multiplier = maxf(multiplier, data.crit_multiplier)
	var damage: float = maxf(base_damage, 0.0) * multiplier
	_current_health = maxf(_current_health - damage, 0.0)
	var killed: bool = _current_health <= 0.0

	result["accepted"] = true
	result["damage"] = damage
	result["killed"] = killed
	result["remaining_health"] = _current_health

	_trigger_hit_flash(is_crit)
	damaged.emit(damage, is_crit, hit_position)
	if killed:
		_handle_eliminated(hit_position)
	else:
		_play_hit_reaction(is_crit)
	return result


func _apply_shielded_hit(
	base_damage: float,
	is_crit: bool,
	zone_multiplier: float,
	hit_position: Vector3,
	attack_type: int,
	result: Dictionary,
) -> Dictionary:
	var shield_was_active: bool = shield_component.current_shield > 0.0
	var scaled_base: float = maxf(base_damage, 0.0) * maxf(zone_multiplier, 0.0)
	var shield_result: Dictionary = shield_component.apply_damage(
		scaled_base, attack_type, is_crit, data.crit_multiplier
	)
	var damage: float = float(shield_result.get("total_damage", 0.0))
	var killed: bool = bool(shield_result.get("killed", false))
	var shield_broken: bool = bool(shield_result.get("shield_broken", false))

	_current_health = shield_component.current_health

	result["accepted"] = bool(shield_result.get("accepted", false))
	result["damage"] = damage
	result["killed"] = killed
	result["remaining_health"] = _current_health
	result["shield_broken"] = shield_broken
	result["shield_type"] = shield_type
	result["multiplier_applied"] = float(shield_result.get("multiplier_applied", 1.0))

	if bool(result["accepted"]):
		if _shield_visual != null:
			_shield_visual.notify_damaged()
		if not killed:
			_play_hit_reaction(is_crit)
	_trigger_hit_flash(is_crit)
	damaged.emit(damage, is_crit, hit_position)

	if _shield_visual != null and shield_was_active:
		var shield_multiplier: float = DamageType.multiplier_for(attack_type, shield_type, true)
		_shield_visual.trigger_shield_hit(shield_multiplier > 1.0, shield_multiplier < 1.0)
	if shield_broken:
		if _shield_visual != null and shield_type == DamageType.Type.DOPPLER:
			_shield_visual.trigger_aoc_pulse(0.5, ShieldShellVisual.DOPPLER_COLOR)
		shield_broken_changed.emit(shield_type, hit_position)

	if killed:
		_handle_eliminated(hit_position)
	return result


func _handle_eliminated(hit_position: Vector3) -> void:
	_is_alive = false
	_flinch_active = false
	_play_death_animation()
	if _shield_visual != null:
		_shield_visual.set_alive(false)
	_respawn_remaining = maxf(data.respawn_seconds, 0.0)
	_set_hitboxes_active(false)
	_restore_hit_flash_visual()
	if _visual_root != null:
		_visual_root.visible = false
	eliminated.emit(hit_position)


func _setup_shield() -> void:
	if not has_shield:
		return
	shield_component = HealthShieldComponent.new()
	shield_component.shield_changed.connect(_on_shield_changed)
	shield_component.health_changed.connect(_on_health_changed)
	shield_component.shield_hit.connect(_on_shield_hit)
	shield_component.shield_broken.connect(_on_shield_broken)

	_shield_visual = ShieldShellVisual.new()
	_shield_visual.name = "ShieldShellVisual"
	add_child(_shield_visual)
	if _rig_model != null:
		_shield_visual.bind_rig(_rig_model)
	_shield_visual.configure_shield(shield_type, true)

	var max_health: float = data.max_health if data != null else 0.0
	shield_component.configure(max_health, max_shield, shield_type, 2.5, 20.0, false)
	_update_shield_visual_ratios()
	_sync_shield_visual_transform()


func _on_shield_changed(_current: float, _maximum: float) -> void:
	_update_shield_visual_ratios()


func _on_health_changed(_current: float, _maximum: float) -> void:
	_update_shield_visual_ratios()


func _on_shield_hit(_damage: float) -> void:
	if _shield_visual != null:
		_shield_visual.flare_shield()


func _on_shield_broken() -> void:
	if _shield_visual != null:
		_shield_visual.trigger_shield_break()
	_update_shield_visual_ratios()


func _update_shield_visual_ratios() -> void:
	if _shield_visual == null or shield_component == null:
		return
	var shield_ratio: float = 0.0
	if shield_component.max_shield > 0.0:
		shield_ratio = shield_component.current_shield / shield_component.max_shield
	var health_ratio: float = 0.0
	if shield_component.max_health > 0.0:
		health_ratio = shield_component.current_health / shield_component.max_health
	_shield_visual.update_ratios(shield_ratio, health_ratio)


func set_targeted(is_targeted: bool) -> void:
	if _shield_visual != null:
		_shield_visual.set_targeted(is_targeted)


func is_alive() -> bool:
	return _is_alive


func is_flinch_active() -> bool:
	return _flinch_active


func get_current_health() -> float:
	return _current_health


func step_target(delta: float) -> void:
	if delta <= 0.0:
		return
	if shield_component != null:
		shield_component.step(delta)
	if _shield_visual != null:
		_shield_visual.step_visuals(delta)
	if not _is_alive:
		_respawn_remaining -= delta
		if _respawn_remaining <= 0.0:
			_respawn()
		return

	_update_strafe(delta)
	_sync_shield_visual_transform()
	_sync_head_hitbox()
	_update_hit_flash(delta)


func _update_strafe(delta: float) -> void:
	if _visual_root == null:
		return
	var distance: float = _effective_strafe_distance()
	var speed: float = _effective_strafe_speed()
	if distance > 0.0 and speed > 0.0:
		_strafe_phase += speed * delta
		_visual_root.position.x = sin(_strafe_phase) * distance
	else:
		_visual_root.position.x = 0.0
	_strafe_walking = distance > 0.0 and speed > 0.0
	_set_locomotion_anim(_strafe_walking)


func _find_anim_player() -> AnimationPlayer:
	if _visual_root == null:
		return null
	var found: Array[Node] = _visual_root.find_children(
		"AnimationPlayer", "AnimationPlayer", true, false
	)
	if found.is_empty():
		return null
	return found[0] as AnimationPlayer


func _find_skeleton() -> Skeleton3D:
	if _rig_model == null:
		return null
	var found: Array[Node] = _rig_model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	return found[0] as Skeleton3D


func _set_locomotion_anim(walking: bool) -> void:
	_strafe_walking = walking
	if _anim_player == null or _flinch_active:
		return
	var state: int = 1 if walking else 0
	if state == _locomotion_state:
		return
	# glTF import turns the "Idle_Loop"/"Walk_Loop" suffix into Animation.loop_mode,
	# so the Quaternius clips resolve under their stripped names "Idle"/"Walk".
	var anim: StringName = _resolve_animation("Walk" if walking else "Idle")
	if anim.is_empty():
		return
	_locomotion_state = state
	_anim_player.play(anim)


func _resolve_animation(base: String) -> StringName:
	if _anim_player == null:
		return &""
	if _anim_player.has_animation(base):
		return StringName(base)
	for lib: StringName in _anim_player.get_animation_library_list():
		var candidate: String = String(lib) + "/" + base
		if _anim_player.has_animation(candidate):
			return StringName(candidate)
	return &""


func _play_hit_reaction(is_crit: bool) -> void:
	if _anim_player == null or not _is_alive:
		return
	var anim: StringName = _resolve_animation("Hit_Head" if is_crit else "Hit_Chest")
	if anim.is_empty() and is_crit:
		anim = _resolve_animation("Hit_Chest")
	if anim.is_empty():
		return
	_flinch_active = true
	_flinch_anim = anim
	_locomotion_state = -1
	_anim_player.play(anim)
	_anim_player.seek(0.0)


func _play_death_animation() -> void:
	if _anim_player == null:
		return
	var anim: StringName = _resolve_animation("Death01")
	if anim.is_empty():
		return
	_flinch_anim = &""
	_locomotion_state = -1
	_anim_player.play(anim)
	_anim_player.seek(0.0)


func _on_animation_finished(anim_name: StringName) -> void:
	if not _flinch_active or anim_name != _flinch_anim:
		return
	_flinch_active = false
	_flinch_anim = &""
	_locomotion_state = -1
	_set_locomotion_anim(_strafe_walking)


func _apply_enemy_identity() -> void:
	if _rig_model == null:
		return
	_skeleton = _find_skeleton()
	if _skeleton != null:
		_head_bone_idx = _skeleton.find_bone(HEAD_BONE_NAME)
	for mesh: MeshInstance3D in _rig_model.find_children("*", "MeshInstance3D", true, false):
		_apply_crimson_materials(mesh)
	if _skeleton != null:
		_attach_eyes()
		_attach_core()


func _apply_crimson_materials(mesh: MeshInstance3D) -> void:
	if mesh.mesh == null:
		return
	for surface_idx: int in mesh.mesh.get_surface_count():
		var albedo: Color = body_albedo if surface_idx == 0 else joint_albedo
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = albedo
		material.roughness = 0.55
		material.emission_enabled = true
		material.emission = albedo
		material.emission_energy_multiplier = 0.25
		mesh.set_surface_override_material(surface_idx, material)
		_body_materials.append(material)
		_body_base_albedos.append(albedo)


func _attach_eyes() -> void:
	var attachment: BoneAttachment3D = _make_bone_attachment("HeadAttachment", HEAD_BONE_NAME)
	if attachment == null:
		return
	var left: MeshInstance3D = _make_glow_mesh("EyeLeft", EYE_RADIUS, EYE_WHITE)
	left.position = Vector3(-EYE_OFFSET.x, EYE_OFFSET.y, EYE_OFFSET.z)
	attachment.add_child(left)
	var right: MeshInstance3D = _make_glow_mesh("EyeRight", EYE_RADIUS, EYE_WHITE)
	right.position = EYE_OFFSET
	attachment.add_child(right)


func _attach_core() -> void:
	var attachment: BoneAttachment3D = _make_bone_attachment("CoreAttachment", CHEST_BONE_NAME)
	if attachment == null:
		return
	var core: MeshInstance3D = _make_glow_mesh("CoreLight", CORE_RADIUS, CORE_WHITE)
	core.position = CORE_OFFSET
	attachment.add_child(core)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "CoreOmniLight"
	light.light_color = CORE_WHITE
	light.light_energy = 0.6
	light.omni_range = 1.2
	light.shadow_enabled = false
	light.position = CORE_OFFSET
	attachment.add_child(light)


func _make_bone_attachment(attachment_name: String, bone_name: StringName) -> BoneAttachment3D:
	if _skeleton == null or _skeleton.find_bone(bone_name) < 0:
		return null
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	attachment.name = attachment_name
	attachment.bone_name = bone_name
	_skeleton.add_child(attachment)
	return attachment


func _make_glow_mesh(mesh_name: String, radius: float, color: Color) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = mesh_name
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	mesh_instance.mesh = sphere
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 3.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_instance


func _sync_head_hitbox() -> void:
	if _head_hitbox == null or _skeleton == null or _head_bone_idx < 0:
		return
	var pose: Transform3D = _skeleton.get_bone_global_pose(_head_bone_idx)
	var head_origin: Vector3 = pose.origin + Vector3(0.0, HEAD_HITBOX_OFFSET_Y, 0.0)
	_head_hitbox.global_position = _skeleton.global_transform * head_origin


func _sync_shield_visual_transform() -> void:
	if _shield_visual == null or _visual_root == null:
		return
	_shield_visual.transform = _visual_root.transform


func _effective_strafe_distance() -> float:
	if strafe_distance_override >= 0.0:
		return strafe_distance_override
	if data != null:
		return maxf(data.strafe_distance, 0.0)
	return 0.0


func _effective_strafe_speed() -> float:
	if strafe_speed_override >= 0.0:
		return strafe_speed_override
	if data != null:
		return maxf(data.strafe_speed, 0.0)
	return 0.0


func _update_hit_flash(delta: float) -> void:
	if _hit_flash_remaining <= 0.0:
		return
	_hit_flash_remaining = maxf(_hit_flash_remaining - delta, 0.0)
	var duration: float = data.hit_flash_seconds if data != null else 0.0
	var strength: float = _hit_flash_remaining / duration if duration > 0.0 else 0.0
	_set_hit_flash_visual(strength)


func _trigger_hit_flash(is_crit: bool) -> void:
	if data == null or data.hit_flash_seconds <= 0.0:
		return
	_flash_is_crit = is_crit
	_hit_flash_remaining = data.hit_flash_seconds
	_set_hit_flash_visual(1.0)


func _set_hit_flash_visual(strength: float) -> void:
	var flash_color: Color = CRIT_FLASH_COLOR if _flash_is_crit else Color.WHITE
	for i: int in _body_materials.size():
		_body_materials[i].albedo_color = _body_base_albedos[i].lerp(
			flash_color, clampf(strength, 0.0, 1.0)
		)


func _restore_hit_flash_visual() -> void:
	for i: int in _body_materials.size():
		_body_materials[i].albedo_color = _body_base_albedos[i]


func _set_hitboxes_active(active: bool) -> void:
	_set_hitbox_active(_body_hitbox, _body_collision_layer, _body_collision_mask, active)
	_set_hitbox_active(_head_hitbox, _head_collision_layer, _head_collision_mask, active)


func _set_hitbox_active(
	hitbox: HitboxZone, collision_layer: int, collision_mask: int, active: bool
) -> void:
	if hitbox == null:
		return
	hitbox.collision_layer = collision_layer if active else 0
	hitbox.collision_mask = collision_mask if active else 0
	var shape: CollisionShape3D = hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		shape.set_deferred("disabled", not active)


func _respawn() -> void:
	_is_alive = true
	_current_health = data.max_health if data != null else 0.0
	_respawn_remaining = 0.0
	_hit_flash_remaining = 0.0
	_strafe_phase = 0.0
	_flinch_active = false
	_flinch_anim = &""
	_locomotion_state = -1
	if shield_component != null:
		shield_component.reset()
	if _shield_visual != null:
		_shield_visual.set_alive(true)
	if _visual_root != null:
		_visual_root.position.x = 0.0
	_sync_shield_visual_transform()
	_sync_head_hitbox()
	_restore_hit_flash_visual()
	_set_hitboxes_active(true)
	if _visual_root != null:
		_visual_root.visible = true
	_set_locomotion_anim(_strafe_walking)
	_update_shield_visual_ratios()
	respawned.emit()
