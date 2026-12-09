class_name ShieldRimGlow
extends Node
## Mesh-fitting fresnel rim glow for shielded enemies. Duplicates the rig's
## render meshes under the same Skeleton3D so the glow follows skinning exactly.

const RIM_SHADER: Shader = preload("res://gameplay/combat/shield_rim_glow.gdshader")
const BASE_INTENSITY: float = 1.15
const FLARE_INTENSITY: float = 1.8
const FLARE_SECONDS: float = 0.18
const BREAK_INTENSITY: float = 3.0
const BREAK_FADE_SECONDS: float = 0.25

var _material: ShaderMaterial = null
var _meshes: Array[MeshInstance3D] = []
var _base_color: Color = Color(0.75, 0.9, 1.0, 1.0)
var _flash_color: Color = Color.WHITE
var _flash_active: bool = false
var _ratio: float = 0.0
var _has_shield: bool = false
var _alive: bool = true
var _flare_remaining: float = 0.0
var _break_remaining: float = 0.0
var _visible: bool = false
var _intensity: float = 0.0


func _init() -> void:
	_material = ShaderMaterial.new()
	_material.shader = RIM_SHADER


func bind_rig(rig: Node3D) -> void:
	if rig == null:
		return
	for source: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		var duplicate: MeshInstance3D = source.duplicate() as MeshInstance3D
		if duplicate == null:
			continue
		duplicate.name = source.name + "Rim"
		duplicate.material_override = _material
		duplicate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		source.get_parent().add_child(duplicate)
		duplicate.transform = source.transform
		_meshes.append(duplicate)
	_apply_visibility()


func set_base_color(color: Color) -> void:
	_base_color = color
	_update_material()


func set_flash(color: Color, active: bool) -> void:
	_flash_color = color
	_flash_active = active
	_update_material()


func set_has_shield(has_shield: bool) -> void:
	_has_shield = has_shield
	if not _has_shield:
		_ratio = 0.0
	_apply_visibility()
	_update_material()


func set_shield_ratio(ratio: float) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	_apply_visibility()
	_update_material()


func set_alive(alive: bool) -> void:
	_alive = alive
	_apply_visibility()


func flare() -> void:
	_flare_remaining = FLARE_SECONDS
	_update_material()


func break_pop() -> void:
	_break_remaining = BREAK_FADE_SECONDS
	_ratio = 0.0
	_apply_visibility()
	_update_material()


func step_visuals(delta: float) -> void:
	if delta <= 0.0:
		return
	_flare_remaining = maxf(_flare_remaining - delta, 0.0)
	if _break_remaining > 0.0:
		_break_remaining = maxf(_break_remaining - delta, 0.0)
		if _break_remaining <= 0.0:
			_apply_visibility()
	_update_material()


func is_glow_visible() -> bool:
	return _visible


func get_intensity() -> float:
	return _intensity


func get_glow_color() -> Color:
	if _break_remaining > 0.0:
		return Color.WHITE
	if _flash_active:
		return _flash_color
	return _base_color


func _apply_visibility() -> void:
	_visible = _alive and _has_shield and (_ratio > 0.0 or _break_remaining > 0.0)
	for mesh: MeshInstance3D in _meshes:
		mesh.visible = _visible


func _update_material() -> void:
	var color: Color = get_glow_color()
	_intensity = BASE_INTENSITY * _ratio
	if _flare_remaining > 0.0:
		_intensity += FLARE_INTENSITY * (_flare_remaining / FLARE_SECONDS)
	if _break_remaining > 0.0:
		_intensity = BREAK_INTENSITY * (_break_remaining / BREAK_FADE_SECONDS)
	_material.set_shader_parameter("rim_color", color)
	_material.set_shader_parameter("intensity", _intensity)
