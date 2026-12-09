class_name ShieldShellVisual
extends Node3D
## Shield presentation for enemies: overhead micro-bars, AoC/break shockwave
## ring, and a mesh-fitting rim glow driven by HealthShieldComponent signals.

enum ShieldType { MECH = 0, PHOTON = 1, DOPPLER = 2 }

const MECH_COLOR: Color = Color(0.25, 0.78, 0.88, 1.0)
const PHOTON_COLOR: Color = Color(1.0, 0.76, 0.15, 1.0)
const DOPPLER_COLOR: Color = Color(0.68, 0.22, 0.96, 1.0)
const BAR_WIDTH: float = 0.8
const BAR_HEIGHT: float = 0.06
const BAR_Y_OFFSET: float = 2.0
const BAR_GAP: float = 0.03
const PULSE_MAX_SCALE: float = 4.5
const PULSE_FADE_SECONDS: float = 0.55
const SHIELD_ALPHA_NOMINAL: float = 0.55
const TARGET_DWELL_SECONDS: float = 0.5
const DAMAGE_LINGER_SECONDS: float = 2.0

var _rim_glow: ShieldRimGlow
var _bar_root: Node3D
var _shield_bar_bg: MeshInstance3D
var _shield_bar_fill: MeshInstance3D
var _health_bar_bg: MeshInstance3D
var _health_bar_fill: MeshInstance3D
var _pulse_ring: MeshInstance3D

var _shield_type: int = ShieldType.MECH
var _shield_ratio: float = 0.0
var _health_ratio: float = 1.0
var _has_shield: bool = false

var _pulse_remaining: float = 0.0
var _pulse_base_scale: float = 0.3
var _pulse_color: Color = Color.WHITE
var _pulse_initial_scale: float = 0.3

var _match_flash_remaining: float = 0.0
var _mismatch_flash_remaining: float = 0.0

var _targeted: bool = false
var _targeted_dwell_remaining: float = TARGET_DWELL_SECONDS
var _damage_linger_remaining: float = 0.0
var _alive: bool = true


func _init() -> void:
	_rim_glow = ShieldRimGlow.new()
	_rim_glow.name = "ShieldRimGlow"
	add_child(_rim_glow)

	_bar_root = Node3D.new()
	_bar_root.name = "BarRoot"
	add_child(_bar_root)

	_shield_bar_bg = _make_bar_quad("ShieldBarBg", Color(0.1, 0.1, 0.1, 0.6))
	_shield_bar_bg.position = Vector3(-BAR_WIDTH / 2.0, BAR_Y_OFFSET, 0.0)
	_bar_root.add_child(_shield_bar_bg)

	_shield_bar_fill = _make_bar_quad("ShieldBarFill", MECH_COLOR)
	_shield_bar_fill.position = Vector3(-BAR_WIDTH / 2.0, BAR_Y_OFFSET, 0.001)
	_bar_root.add_child(_shield_bar_fill)

	_health_bar_bg = _make_bar_quad("HealthBarBg", Color(0.1, 0.1, 0.1, 0.6))
	_health_bar_bg.position = Vector3(-BAR_WIDTH / 2.0, BAR_Y_OFFSET - BAR_HEIGHT - BAR_GAP, 0.0)
	_bar_root.add_child(_health_bar_bg)

	_health_bar_fill = _make_bar_quad("HealthBarFill", Color(0.3, 0.85, 0.35, 1.0))
	_health_bar_fill.position = Vector3(
		-BAR_WIDTH / 2.0, BAR_Y_OFFSET - BAR_HEIGHT - BAR_GAP, 0.001
	)
	_bar_root.add_child(_health_bar_fill)

	_pulse_ring = _make_pulse_ring()
	_pulse_ring.visible = false
	add_child(_pulse_ring)


# --- Call-Down API ---


func bind_rig(rig: Node3D) -> void:
	_rim_glow.bind_rig(rig)


func configure_shield(shield_type: int, has_shield: bool) -> void:
	_shield_type = clampi(shield_type, 0, 2)
	_has_shield = has_shield
	if _has_shield:
		_rim_glow.set_base_color(_shield_type_color(_shield_type))
	else:
		_shield_ratio = 0.0
	_targeted = false
	_targeted_dwell_remaining = TARGET_DWELL_SECONDS
	_damage_linger_remaining = 0.0
	_alive = true
	_rim_glow.set_alive(true)
	_rim_glow.set_has_shield(_has_shield)
	_apply_bar_visibility()


func set_targeted(is_targeted: bool) -> void:
	_targeted = is_targeted
	if not _targeted:
		_targeted_dwell_remaining = TARGET_DWELL_SECONDS


func notify_damaged() -> void:
	_damage_linger_remaining = DAMAGE_LINGER_SECONDS


func flare_shield() -> void:
	_rim_glow.flare()


func set_alive(alive: bool) -> void:
	_alive = alive
	_rim_glow.set_alive(alive)


func is_bar_visible() -> bool:
	return _bar_root.visible


func update_ratios(shield_ratio: float, health_ratio: float) -> void:
	_shield_ratio = clampf(shield_ratio, 0.0, 1.0)
	_health_ratio = clampf(health_ratio, 0.0, 1.0)
	_rim_glow.set_shield_ratio(_shield_ratio)
	_update_bar_fill(_shield_bar_fill, _shield_ratio, BAR_WIDTH)
	_update_bar_fill(_health_bar_fill, _health_ratio, BAR_WIDTH)


func trigger_shield_hit(is_match: bool, is_mismatch: bool) -> void:
	if is_match:
		_match_flash_remaining = 0.15
	elif is_mismatch:
		_mismatch_flash_remaining = 0.15


func trigger_shield_break() -> void:
	_shield_ratio = 0.0
	_rim_glow.break_pop()
	_update_bar_fill(_shield_bar_fill, 0.0, BAR_WIDTH)


func trigger_aoc_pulse(radius: float, color: Color) -> void:
	_pulse_remaining = PULSE_FADE_SECONDS
	_pulse_base_scale = maxf(radius, 0.05)
	_pulse_initial_scale = _pulse_base_scale
	_pulse_color = color
	_pulse_ring.visible = true
	_pulse_ring.scale = Vector3(_pulse_initial_scale, _pulse_initial_scale, _pulse_initial_scale)
	_apply_pulse_material(color, 0.8)


func step_visuals(delta: float) -> void:
	_advance_pulse(delta)
	_advance_flashes(delta)
	_rim_glow.step_visuals(delta)
	if _targeted:
		_targeted_dwell_remaining = maxf(0.0, _targeted_dwell_remaining - delta)
	_damage_linger_remaining = maxf(0.0, _damage_linger_remaining - delta)
	_apply_bar_visibility()


func is_shield_visible() -> bool:
	return _rim_glow.is_glow_visible()


func get_shield_material_alpha() -> float:
	return SHIELD_ALPHA_NOMINAL * _shield_ratio


func get_rim_intensity() -> float:
	return _rim_glow.get_intensity()


func get_rim_color() -> Color:
	return _rim_glow.get_glow_color()


# --- Internal helpers ---


func _shield_type_color(shield_type: int) -> Color:
	match shield_type:
		ShieldType.PHOTON:
			return PHOTON_COLOR
		ShieldType.DOPPLER:
			return DOPPLER_COLOR
		_:
			return MECH_COLOR


func _apply_bar_visibility() -> void:
	_bar_root.visible = (
		_alive
		and (_damage_linger_remaining > 0.0 or (_targeted and _targeted_dwell_remaining <= 0.0))
	)


func _update_bar_fill(bar_fill: MeshInstance3D, ratio: float, full_width: float) -> void:
	if bar_fill == null:
		return
	bar_fill.mesh = _make_corner_quad(maxf(full_width * ratio, 0.0), BAR_HEIGHT)


static func _make_corner_quad(width: float, height: float) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if width <= 0.0 or height <= 0.0:
		return mesh
	var vertices: PackedVector3Array = PackedVector3Array(
		[
			Vector3(0.0, -height / 2.0, 0.0),
			Vector3(width, -height / 2.0, 0.0),
			Vector3(width, height / 2.0, 0.0),
			Vector3(0.0, height / 2.0, 0.0),
		]
	)
	var indices: PackedInt32Array = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _make_bar_quad(name: String, color: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = name
	# Corner-anchored quad: the left edge sits at the node origin, so the
	# fill drain stays pinned on screen regardless of view angle (QuadMesh
	# has no `centered` in 4.4, so the anchor is built into the vertices).
	mi.mesh = _make_corner_quad(BAR_WIDTH, BAR_HEIGHT)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi


func _make_pulse_ring() -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "PulseRingMesh"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.4
	torus.outer_radius = 0.5
	mi.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.8)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 1.0, 1.0, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	return mi


func _advance_pulse(delta: float) -> void:
	if _pulse_remaining <= 0.0:
		return
	_pulse_remaining = maxf(_pulse_remaining - delta, 0.0)
	var progress: float = (
		1.0 - _pulse_remaining / PULSE_FADE_SECONDS if PULSE_FADE_SECONDS > 0.0 else 1.0
	)
	var current_scale: float = lerpf(_pulse_initial_scale, PULSE_MAX_SCALE, progress)
	_pulse_ring.scale = Vector3(current_scale, current_scale, current_scale)
	_apply_pulse_material(_pulse_color, clampf(1.0 - progress, 0.0, 1.0) * 0.8)
	if _pulse_remaining <= 0.0:
		_pulse_ring.visible = false


func _advance_flashes(delta: float) -> void:
	if _match_flash_remaining > 0.0:
		_match_flash_remaining = maxf(_match_flash_remaining - delta, 0.0)
		var pulse: float = sin(_match_flash_remaining * 40.0) * 0.5 + 0.5
		_rim_glow.set_flash(Color.GREEN, true)
		_rim_glow.set_base_color(_shield_type_color(_shield_type).lerp(Color.GREEN, pulse * 0.5))
		if _match_flash_remaining <= 0.0:
			_rim_glow.set_flash(Color.WHITE, false)
			_rim_glow.set_base_color(_shield_type_color(_shield_type))

	if _mismatch_flash_remaining > 0.0:
		_mismatch_flash_remaining = maxf(_mismatch_flash_remaining - delta, 0.0)
		var pulse: float = sin(_mismatch_flash_remaining * 45.0) * 0.5 + 0.5
		_rim_glow.set_flash(Color.RED, true)
		_rim_glow.set_base_color(_shield_type_color(_shield_type).lerp(Color.RED, pulse * 0.5))
		if _mismatch_flash_remaining <= 0.0:
			_rim_glow.set_flash(Color.WHITE, false)
			_rim_glow.set_base_color(_shield_type_color(_shield_type))


func _apply_pulse_material(color: Color, alpha: float) -> void:
	var mat: StandardMaterial3D = _pulse_ring.material_override as StandardMaterial3D
	if mat == null:
		return
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.emission = Color(color.r, color.g, color.b, alpha)
