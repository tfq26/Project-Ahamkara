class_name WeaponViewmodel
extends Node3D
## First-person weapon viewmodel with procedural recoil, reload, sway, and bob.
## Call Down API: the FpsController drives this node through typed methods.

const BREATH_CYCLES_PER_SECOND: float = 0.25
const TRACER_THICKNESS_METERS: float = 0.004
const MIN_TRACER_LENGTH_METERS: float = 0.01
const NOMINAL_INDICATOR_COLOR: Color = Color(0.35, 0.97, 1.0, 1.0)
const LOW_AMMO_INDICATOR_COLOR: Color = Color(1.0, 0.2, 0.2, 1.0)
const SWAP_BLEND_SPEED: float = 14.0
const SWAP_DIP_METERS: float = 0.14
const SWAP_TILT_DEGREES: float = 18.0
const SPRINT_BLEND_SPEED: float = 10.0
const SPRINT_PITCH_DEGREES: float = -7.0
const SPRINT_YAW_DEGREES: float = 10.0
const SPRINT_DIP_METERS: float = -0.025

var data: ViewmodelData = preload("res://data/weapons/magnum_viewmodel.tres")

var _recoil_pitch_deg: float = 0.0
var _recoil_offset_z: float = 0.0
var _slide_offset_z: float = 0.0
var _slide_rest_position: Vector3 = Vector3.ZERO
var _reload_blend: float = 0.0
var _reloading: bool = false
var _muzzle_flash_remaining: float = 0.0
var _look_delta_deg: Vector2 = Vector2.ZERO
var _speed_ratio: float = 0.0
var _is_grounded: bool = true
var _sway_offset: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0
var _idle_time: float = 0.0
var _ads_blend: float = 0.0
var _aiming: bool = false
var _low_ammo: bool = false
var _swapping: bool = false
var _swap_blend: float = 0.0
var _sprinting: bool = false
var _sprint_blend: float = 0.0
var _tracers: Array[TracerStreak] = []

@onready var pivot: Node3D = get_node_or_null("Pivot") as Node3D
@onready var first_person_arms: FirstPersonArms = (
	get_node_or_null("Pivot/FirstPersonArms") as FirstPersonArms
)
@onready var slide_node: Node3D = get_node_or_null("Pivot/Slide") as Node3D
@onready var muzzle_point: Marker3D = get_node_or_null("Pivot/MuzzlePoint") as Marker3D
@onready var muzzle_flash_mesh: MeshInstance3D = (
	get_node_or_null("Pivot/MuzzlePoint/MuzzleFlashMesh") as MeshInstance3D
)
@onready var muzzle_flash_light: OmniLight3D = (
	get_node_or_null("Pivot/MuzzlePoint/MuzzleFlashLight") as OmniLight3D
)
@onready
var optic_reticle_dot: MeshInstance3D = get_node_or_null("Pivot/OpticReticleDot") as MeshInstance3D
@onready var rear_status_strip: MeshInstance3D = (
	get_node_or_null("Pivot/Slide/RearStatusStrip") as MeshInstance3D
)
@onready var element_visuals: ElementViewmodelVisuals = (
	get_node_or_null("Pivot/ElementVisuals") as ElementViewmodelVisuals
)


class TracerStreak:
	extends RefCounted

	var node: MeshInstance3D
	var remaining: float = 0.0


func _ready() -> void:
	if data == null:
		data = ViewmodelData.new()
	if slide_node != null:
		_slide_rest_position = slide_node.position
	_duplicate_indicator_material(optic_reticle_dot)
	_duplicate_indicator_material(rear_status_strip)
	_apply_pose()


func _process(delta: float) -> void:
	step_animation(delta)


func _exit_tree() -> void:
	for tracer: TracerStreak in _tracers:
		if is_instance_valid(tracer.node):
			tracer.node.queue_free()
	_tracers.clear()


func trigger_shot(impact_point: Vector3 = Vector3.INF) -> void:
	if data == null:
		return

	_recoil_pitch_deg = data.recoil_kick_up_deg
	_recoil_offset_z = data.recoil_kick_back
	_slide_offset_z = data.slide_blowback_distance
	_muzzle_flash_remaining = data.muzzle_flash_seconds
	_spawn_tracer(impact_point)
	_apply_pose()


func set_reloading(reloading: bool) -> void:
	if reloading == _reloading:
		return

	_reloading = reloading
	if not _reloading:
		_slide_offset_z = 0.0
	_apply_pose()


func set_aiming(aiming: bool) -> void:
	_aiming = aiming


func set_swapping(swapping: bool) -> void:
	_swapping = swapping


func set_sprinting(sprinting: bool) -> void:
	_sprinting = sprinting


func set_third_person(enabled: bool) -> void:
	if first_person_arms != null:
		first_person_arms.set_first_person_visible(not enabled)


func get_ads_blend() -> float:
	return _ads_blend


func is_aiming() -> bool:
	return _aiming


func set_motion_input(
	look_delta: Vector2, horizontal_speed_ratio: float, is_grounded: bool
) -> void:
	_look_delta_deg = look_delta
	_speed_ratio = clampf(horizontal_speed_ratio, 0.0, 1.0)
	_is_grounded = is_grounded


func step_animation(delta: float) -> void:
	if data == null or delta < 0.0:
		return

	var step: float = maxf(delta, 0.0)
	_update_ads(step)
	_update_swap(step)
	_update_sprint(step)
	_update_recoil(step)
	_update_reload(step)
	_update_muzzle_flash(step)
	_update_sway(step)
	_update_bob(step)
	_update_idle_breath(step)
	_update_tracers(step)
	_update_element_visuals(step)
	_apply_pose()


func get_recoil_pitch_deg() -> float:
	return _recoil_pitch_deg * (1.0 - _reload_blend) * _ads_scale(data.ads_recoil_scale)


func get_recoil_offset_z() -> float:
	return _recoil_offset_z * (1.0 - _reload_blend) * _ads_scale(data.ads_recoil_scale)


func get_slide_offset_z() -> float:
	return _slide_offset_z


func get_reload_blend() -> float:
	return _reload_blend


func is_muzzle_flash_active() -> bool:
	return _muzzle_flash_remaining > 0.0


func is_reloading() -> bool:
	return _reloading


func set_low_ammo(low_ammo: bool) -> void:
	_low_ammo = low_ammo
	var indicator_color: Color = (
		LOW_AMMO_INDICATOR_COLOR if low_ammo else _resolve_nominal_indicator_color()
	)
	_set_indicator_color(optic_reticle_dot, indicator_color)
	_set_indicator_color(rear_status_strip, indicator_color)
	if element_visuals != null:
		element_visuals.set_low_ammo_glass(low_ammo)


func is_low_ammo() -> bool:
	return _low_ammo


func get_reticle_color() -> Color:
	return _get_indicator_color(optic_reticle_dot)


func get_status_strip_color() -> Color:
	return _get_indicator_color(rear_status_strip)


func _update_ads(delta: float) -> void:
	var target_blend: float = 1.0 if (_aiming and not _reloading and not _swapping) else 0.0
	_ads_blend = clampf(_damp(_ads_blend, target_blend, data.ads_blend_speed, delta), 0.0, 1.0)
	if absf(_ads_blend - target_blend) < 0.0001:
		_ads_blend = target_blend


func _update_swap(delta: float) -> void:
	var target_blend: float = 1.0 if _swapping else 0.0
	_swap_blend = clampf(_damp(_swap_blend, target_blend, SWAP_BLEND_SPEED, delta), 0.0, 1.0)
	if absf(_swap_blend - target_blend) < 0.0001:
		_swap_blend = target_blend


func _update_sprint(delta: float) -> void:
	var sprint_active: bool = _sprinting and not _aiming and not _reloading and not _swapping
	var target_blend: float = 1.0 if sprint_active else 0.0
	_sprint_blend = clampf(_damp(_sprint_blend, target_blend, SPRINT_BLEND_SPEED, delta), 0.0, 1.0)
	if absf(_sprint_blend - target_blend) < 0.0001:
		_sprint_blend = target_blend


func _update_recoil(delta: float) -> void:
	_recoil_pitch_deg = _damp(_recoil_pitch_deg, 0.0, data.recoil_recovery_speed, delta)
	_recoil_offset_z = _damp(_recoil_offset_z, 0.0, data.recoil_recovery_speed, delta)
	if not _reloading:
		_slide_offset_z = _damp(_slide_offset_z, 0.0, data.slide_return_speed, delta)


func _update_reload(delta: float) -> void:
	var target_blend: float = 1.0 if _reloading else 0.0
	_reload_blend = clampf(
		_damp(_reload_blend, target_blend, data.reload_blend_speed, delta), 0.0, 1.0
	)
	if _reloading:
		_slide_offset_z = _damp(
			_slide_offset_z, data.slide_blowback_distance, data.slide_return_speed, delta
		)


func _update_muzzle_flash(delta: float) -> void:
	_muzzle_flash_remaining = maxf(0.0, _muzzle_flash_remaining - delta)


func _update_sway(delta: float) -> void:
	var target_sway: Vector2 = Vector2(
		clampf(_look_delta_deg.x * data.sway_amount, -data.sway_max, data.sway_max),
		clampf(-_look_delta_deg.y * data.sway_amount, -data.sway_max, data.sway_max)
	)
	_sway_offset.x = _damp(_sway_offset.x, target_sway.x, data.sway_smooth, delta)
	_sway_offset.y = _damp(_sway_offset.y, target_sway.y, data.sway_smooth, delta)


func _update_bob(delta: float) -> void:
	var target_weight: float = 0.0
	if _is_grounded and _speed_ratio > 0.01:
		target_weight = 1.0
		_bob_phase += data.bob_frequency * _speed_ratio * delta
	_bob_weight = _damp(_bob_weight, target_weight, data.sway_smooth, delta)


func _update_idle_breath(delta: float) -> void:
	_idle_time += delta


func _update_tracers(delta: float) -> void:
	var index: int = _tracers.size() - 1
	while index >= 0:
		var tracer: TracerStreak = _tracers[index]
		tracer.remaining -= delta
		if tracer.remaining <= 0.0 or not is_instance_valid(tracer.node):
			if is_instance_valid(tracer.node):
				tracer.node.queue_free()
			_tracers.remove_at(index)
		index -= 1


func _update_element_visuals(delta: float) -> void:
	if element_visuals == null:
		return
	element_visuals.step_visuals(delta)
	element_visuals.step_glass_flash(delta)


func _apply_pose() -> void:
	if pivot == null or data == null:
		return

	var sway_scale: float = _ads_scale(data.ads_sway_scale)
	var bob_scale: float = _ads_scale(data.ads_bob_scale)
	var bob_offset: Vector3 = _bob_offset() * bob_scale
	var breath_y: float = (
		sin(_idle_time * TAU * BREATH_CYCLES_PER_SECOND) * data.idle_breath_amplitude * bob_scale
	)
	var ads_blend: float = _ads_blend * (1.0 - _swap_blend)
	var base_position: Vector3 = data.hip_position.lerp(data.ads_position, ads_blend)
	var reload_position: Vector3 = data.reload_offset * _reload_blend
	var reload_rotation: Vector3 = _reload_rotation()

	pivot.position = (
		base_position
		+ Vector3(
			_sway_offset.x * sway_scale + bob_offset.x,
			_sway_offset.y * sway_scale + bob_offset.y + breath_y,
			get_recoil_offset_z()
		)
		+ reload_position
	)
	pivot.position.y -= SWAP_DIP_METERS * _swap_blend
	pivot.position.y += SPRINT_DIP_METERS * _sprint_blend
	pivot.rotation = Vector3(deg_to_rad(get_recoil_pitch_deg()), 0.0, 0.0) + reload_rotation
	pivot.rotation.x -= deg_to_rad(SWAP_TILT_DEGREES) * _swap_blend
	pivot.rotation += (
		Vector3(deg_to_rad(SPRINT_PITCH_DEGREES), deg_to_rad(SPRINT_YAW_DEGREES), 0.0)
		* _sprint_blend
	)
	_apply_element_flip_tilt()

	if slide_node != null:
		slide_node.position = _slide_rest_position + Vector3(0.0, 0.0, _slide_offset_z)

	_apply_muzzle_flash_pose()


func _apply_element_flip_tilt() -> void:
	if element_visuals == null or pivot == null:
		return
	var flip_tilt: Vector3 = element_visuals.get_flip_tilt_deg()
	if flip_tilt.length_squared() < 0.000001:
		return
	pivot.rotation += flip_tilt
	if element_visuals.is_mode_switching():
		pivot.rotation.y += -0.015 * sin(_idle_time * TAU * 3.0)


func _bob_offset() -> Vector3:
	var weight: float = _bob_weight * _speed_ratio
	return Vector3(
		cos(_bob_phase) * data.bob_amplitude.x * weight,
		sin(_bob_phase * 2.0) * data.bob_amplitude.y * weight,
		0.0
	)


func _reload_rotation() -> Vector3:
	return (
		Vector3(
			deg_to_rad(data.reload_tilt_deg.x),
			deg_to_rad(data.reload_tilt_deg.y),
			deg_to_rad(data.reload_tilt_deg.z)
		)
		* _reload_blend
	)


func _apply_muzzle_flash_pose() -> void:
	var flash_duration: float = maxf(data.muzzle_flash_seconds, 0.0001)
	var flash_ratio: float = clampf(_muzzle_flash_remaining / flash_duration, 0.0, 1.0)
	var flash_visible: bool = _muzzle_flash_remaining > 0.0

	if muzzle_flash_mesh != null:
		muzzle_flash_mesh.visible = flash_visible
		if flash_visible:
			var flash_scale: float = 0.75 + 0.5 * flash_ratio
			muzzle_flash_mesh.scale = Vector3.ONE * flash_scale
			if element_visuals != null and element_visuals.get_element_mode() != 0:
				var flash_color: Color = element_visuals.get_muzzle_flash_color()
				var flash_mat: StandardMaterial3D = (
					muzzle_flash_mesh.material_override as StandardMaterial3D
				)
				if flash_mat != null:
					flash_mat.albedo_color = flash_color
					flash_mat.emission = flash_color

	if muzzle_flash_light != null:
		muzzle_flash_light.visible = flash_visible
		if flash_visible:
			muzzle_flash_light.light_energy = flash_ratio * 3.0
			if element_visuals != null and element_visuals.get_element_mode() != 0:
				muzzle_flash_light.light_color = element_visuals.get_muzzle_flash_color()


func _duplicate_indicator_material(indicator: MeshInstance3D) -> void:
	if indicator == null or indicator.material_override == null:
		return
	indicator.material_override = indicator.material_override.duplicate()


func _set_indicator_color(indicator: MeshInstance3D, color: Color) -> void:
	if indicator == null:
		return
	var material: StandardMaterial3D = indicator.material_override as StandardMaterial3D
	if material == null:
		return
	material.albedo_color = color
	material.emission = color


func _get_indicator_color(indicator: MeshInstance3D) -> Color:
	if indicator == null:
		return Color.WHITE
	var material: StandardMaterial3D = indicator.material_override as StandardMaterial3D
	if material == null:
		return Color.WHITE
	return material.albedo_color


func _resolve_nominal_indicator_color() -> Color:
	if element_visuals != null and element_visuals.get_element_mode() != 0:
		return element_visuals.get_accent_color()
	return NOMINAL_INDICATOR_COLOR


func _spawn_tracer(impact_point: Vector3) -> void:
	if not impact_point.is_finite() or not is_inside_tree() or muzzle_point == null:
		return

	var start: Vector3 = muzzle_point.global_position
	var offset: Vector3 = impact_point - start
	var length: float = offset.length()
	if length < MIN_TRACER_LENGTH_METERS:
		return

	var direction: Vector3 = offset / length
	var up_axis: Vector3 = Vector3.UP
	if absf(direction.dot(up_axis)) > 0.995:
		up_axis = Vector3.RIGHT

	var tracer_thickness: float = TRACER_THICKNESS_METERS
	var tracer_color: Color = Color(1.0, 0.9, 0.65, 1.0)
	if element_visuals != null and element_visuals.get_element_mode() != 0:
		tracer_thickness *= element_visuals.get_tracer_thickness_scale()
		tracer_color = element_visuals.get_tracer_color()

	var tracer_mesh: BoxMesh = BoxMesh.new()
	tracer_mesh.size = Vector3(tracer_thickness, tracer_thickness, length)

	var tracer_material: StandardMaterial3D = StandardMaterial3D.new()
	tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer_material.albedo_color = tracer_color

	var tracer_node: MeshInstance3D = MeshInstance3D.new()
	tracer_node.mesh = tracer_mesh
	tracer_node.material_override = tracer_material
	tracer_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracer_node.global_transform = Transform3D(
		Basis.looking_at(direction, up_axis), start + offset * 0.5
	)

	get_tree().root.add_child(tracer_node)

	var tracer: TracerStreak = TracerStreak.new()
	tracer.node = tracer_node
	tracer.remaining = data.tracer_seconds
	_tracers.append(tracer)


func _ads_scale(target_scale: float) -> float:
	return lerpf(1.0, target_scale, _ads_blend)


static func _damp(current: float, target: float, speed: float, delta: float) -> float:
	return lerpf(current, target, 1.0 - exp(-speed * delta))
