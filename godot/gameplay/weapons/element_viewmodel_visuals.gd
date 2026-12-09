class_name ElementViewmodelVisuals
extends Node3D
## Modular child component that drives AR element visuals, mode-flip animation,
## pulse/glow effects, and Doppler acoustic fin flare.
## Uses typed int constants with NO dependency on DamageType.
## Attach under Pivot/ElementVisuals in auto_rifle_viewmodel.tscn.

const MODE_MECH: int = 0
const MODE_PHOTON: int = 1
const MODE_DOPPLER: int = 2
const SWITCH_DURATION_SECONDS: float = 0.26

## Photon core / rail glow — warm amber/orange.
const PHOTON_CORE_COLOR: Color = Color(1.0, 0.66, 0.16, 1.0)
const PHOTON_MUZZLE_COLOR: Color = Color(1.0, 0.85, 0.45, 1.0)
const PHOTON_GLASS_COLOR: Color = Color(1.0, 0.66, 0.16, 0.6)

## Doppler core / rail glow — violet/purple.
const DOPPLER_CORE_COLOR: Color = Color(0.74, 0.30, 1.0, 1.0)
const DOPPLER_MUZZLE_COLOR: Color = Color(0.82, 0.48, 1.0, 1.0)
const DOPPLER_GLASS_COLOR: Color = Color(0.74, 0.30, 1.0, 0.6)

## Mech indicator — cyan (matches NOMINAL_INDICATOR_COLOR).
const MECH_ACCENT_COLOR: Color = Color(0.35, 0.97, 1.0, 1.0)
const MECH_MUZZLE_COLOR: Color = Color(1.0, 0.941, 0.765, 1.0)
const MECH_GLASS_COLOR: Color = Color(0.35, 0.97, 1.0, 0.6)

const LOW_AMMO_GLASS_COLOR: Color = Color(1.0, 0.2, 0.2, 0.6)
const GLASS_FLASH_MULTIPLIER: float = 2.5
const GLASS_FLASH_DURATION: float = 0.12

const CORE_SPIN_DEGREES_PER_SWITCH: float = 180.0
const CORE_SPIN_SPEED: float = 18.0
const RING_BASE_EMISSION: float = 2.5
const FIN_FLARE_SCALE_DOPPLER: float = 1.55
const FIN_FLARE_SPEED: float = 12.0
const FLIP_TILT_CANT_DEG: float = 24.0
const FLIP_TILT_DIP_DEG: float = -14.0

var _current_mode: int = MODE_MECH
var _target_mode: int = MODE_MECH
var _switch_remaining: float = 0.0
var _core_rotation_deg: float = 0.0
var _target_core_rotation_deg: float = 0.0
var _fin_flare_blend: float = 0.0
var _ring_pulse_phase: float = 0.0
var _glass_flash_remaining: float = 0.0
var _low_ammo_active: bool = false

@onready var _rail_left: MeshInstance3D = get_node_or_null("ElementRailLeft") as MeshInstance3D
@onready var _rail_right: MeshInstance3D = get_node_or_null("ElementRailRight") as MeshInstance3D
@onready var _core: MeshInstance3D = get_node_or_null("ElementCore") as MeshInstance3D
@onready var _core_ring: MeshInstance3D = get_node_or_null("ElementCoreRing") as MeshInstance3D
@onready var _fins: Node3D = get_node_or_null("DopplerAmpFins") as Node3D
@onready var _optic_glass: MeshInstance3D = get_node_or_null("OpticElementGlass") as MeshInstance3D


func set_element_mode(mode: int, animate_switch: bool = true) -> void:
	if mode < MODE_MECH or mode > MODE_DOPPLER:
		push_warning("ElementViewmodelVisuals: invalid mode %d, clamping to MECH" % mode)
		mode = MODE_MECH
	if mode == _current_mode and mode == _target_mode:
		return
	_target_mode = mode
	if animate_switch:
		_switch_remaining = SWITCH_DURATION_SECONDS
		_core_rotation_deg = 0.0
		_target_core_rotation_deg = CORE_SPIN_DEGREES_PER_SWITCH
		_glass_flash_remaining = GLASS_FLASH_DURATION
	else:
		_switch_remaining = 0.0
		_current_mode = mode
		_core_rotation_deg = 0.0
		_target_core_rotation_deg = 0.0
		_apply_mode_colors()
		_apply_fin_flare()


func get_element_mode() -> int:
	return _current_mode


func is_mode_switching() -> bool:
	return _switch_remaining > 0.0


func step_visuals(delta: float) -> void:
	if delta <= 0.0:
		return
	var step: float = maxf(delta, 0.0)
	if _switch_remaining > 0.0:
		_switch_remaining = maxf(0.0, _switch_remaining - step)
		if _switch_remaining <= 0.0:
			_current_mode = _target_mode
			_core_rotation_deg = 0.0
			_target_core_rotation_deg = 0.0
			_apply_mode_colors()
			_apply_fin_flare()
	_ring_pulse_phase += step
	_update_core_spin(step)
	_update_fin_flare(step)
	_update_ring_pulse()


func get_flip_tilt_deg() -> Vector3:
	if _switch_remaining <= 0.0:
		return Vector3.ZERO
	var ratio: float = _switch_remaining / SWITCH_DURATION_SECONDS
	var dip: float = FLIP_TILT_DIP_DEG * sin(ratio * PI)
	var cant: float = FLIP_TILT_CANT_DEG * sin(ratio * PI)
	var direction: float = 1.0 if _target_mode == MODE_DOPPLER else -1.0
	return Vector3(deg_to_rad(dip), deg_to_rad(cant * direction), 0.0)


func get_accent_color() -> Color:
	match _current_mode:
		MODE_PHOTON:
			return PHOTON_CORE_COLOR
		MODE_DOPPLER:
			return DOPPLER_CORE_COLOR
		_:
			return MECH_ACCENT_COLOR


func get_muzzle_flash_color() -> Color:
	match _current_mode:
		MODE_PHOTON:
			return PHOTON_MUZZLE_COLOR
		MODE_DOPPLER:
			return DOPPLER_MUZZLE_COLOR
		_:
			return MECH_MUZZLE_COLOR


func get_tracer_color() -> Color:
	match _current_mode:
		MODE_PHOTON:
			return PHOTON_MUZZLE_COLOR
		MODE_DOPPLER:
			return DOPPLER_MUZZLE_COLOR
		_:
			return MECH_MUZZLE_COLOR


func get_tracer_thickness_scale() -> float:
	return 1.65 if _current_mode == MODE_DOPPLER else 1.0


func get_glass_color() -> Color:
	if _optic_glass == null:
		return Color.WHITE
	var material: StandardMaterial3D = _optic_glass.material_override as StandardMaterial3D
	if material == null:
		return Color.WHITE
	return material.albedo_color


func set_low_ammo_glass(low_ammo: bool) -> void:
	_low_ammo_active = low_ammo
	_apply_glass_color()


func step_glass_flash(delta: float) -> void:
	if _glass_flash_remaining <= 0.0:
		return
	_glass_flash_remaining = maxf(0.0, _glass_flash_remaining - delta)
	_apply_glass_color()


func _update_core_spin(delta: float) -> void:
	if _switch_remaining <= 0.0 and _core_rotation_deg == 0.0:
		return
	if _core == null:
		return
	var speed: float = CORE_SPIN_SPEED
	var target: float = _target_core_rotation_deg if _switch_remaining > 0.0 else 0.0
	_core_rotation_deg = lerpf(_core_rotation_deg, target, 1.0 - exp(-speed * delta))
	if absf(_core_rotation_deg - target) < 0.05:
		_core_rotation_deg = target
	_core.rotation_degrees.y = _core_rotation_deg


func _update_fin_flare(delta: float) -> void:
	if _fins == null:
		return
	var target_blend: float = 1.0 if _current_mode == MODE_DOPPLER else 0.0
	_fin_flare_blend = clampf(
		lerpf(_fin_flare_blend, target_blend, 1.0 - exp(-FIN_FLARE_SPEED * delta)), 0.0, 1.0
	)
	_apply_fin_flare()


func _apply_fin_flare() -> void:
	if _fins == null:
		return
	var flare_scale: float = lerpf(1.0, FIN_FLARE_SCALE_DOPPLER, _fin_flare_blend)
	_fins.scale = Vector3(flare_scale, 1.0, 1.0)


func _update_ring_pulse() -> void:
	if _core_ring == null:
		return
	var material: StandardMaterial3D = _core_ring.material_override as StandardMaterial3D
	if material == null:
		return
	var pulse: float = sin(_ring_pulse_phase * TAU * 1.6) * 0.45 + 0.55
	var base_emission: float = RING_BASE_EMISSION
	if _current_mode == MODE_DOPPLER:
		base_emission *= 1.2
	material.emission_energy_multiplier = base_emission * pulse


func _apply_mode_colors() -> void:
	var core_color: Color = get_accent_color()
	_set_material_color(_rail_left, core_color)
	_set_material_color(_rail_right, core_color)
	_set_material_color(_core, core_color)
	_set_material_color(_core_ring, core_color)
	_apply_glass_color()


func _apply_glass_color() -> void:
	if _optic_glass == null:
		return
	var material: StandardMaterial3D = _optic_glass.material_override as StandardMaterial3D
	if material == null:
		return
	var base_color: Color
	if _low_ammo_active:
		base_color = LOW_AMMO_GLASS_COLOR
	else:
		match _current_mode:
			MODE_PHOTON:
				base_color = PHOTON_GLASS_COLOR
			MODE_DOPPLER:
				base_color = DOPPLER_GLASS_COLOR
			_:
				base_color = MECH_GLASS_COLOR
	var flash_ratio: float = clampf(_glass_flash_remaining / GLASS_FLASH_DURATION, 0.0, 1.0)
	var flash_bright: float = 1.0 + (GLASS_FLASH_MULTIPLIER - 1.0) * flash_ratio
	material.albedo_color = Color(base_color.r, base_color.g, base_color.b, base_color.a)
	material.emission = Color(
		base_color.r * flash_bright,
		base_color.g * flash_bright,
		base_color.b * flash_bright,
		base_color.a
	)


func _set_material_color(mesh: MeshInstance3D, color: Color) -> void:
	if mesh == null:
		return
	var material: StandardMaterial3D = mesh.material_override as StandardMaterial3D
	if material == null:
		return
	material.albedo_color = color
	material.emission = color
