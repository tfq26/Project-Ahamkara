class_name LowHpVignette
extends ColorRect
## Edge-only red vignette driven by Core HP. Purely presentational: the HUD
## feeds vitals through set_health_ratio() and the overlay pulses below the
## low-health threshold. The screen center always stays clear.

const HEALTH_THRESHOLD: float = 0.35
const PULSE_SPEED: float = 2.2
const MIN_PULSE_ALPHA: float = 0.28
const MAX_PULSE_ALPHA: float = 0.62
const FADE_IN_SPEED: float = 1.5
const VIGNETTE_SHADER: Shader = preload("res://ui/low_hp_vignette.gdshader")

var _health_ratio: float = 1.0
var _severity: float = 0.0
var _pulse_phase: float = 0.0
var _intensity: float = 0.0
var _vignette_material: ShaderMaterial


func _ready() -> void:
	name = "LowHpVignette"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color.WHITE
	_vignette_material = ShaderMaterial.new()
	_vignette_material.shader = VIGNETTE_SHADER
	material = _vignette_material
	visible = is_active()
	_apply_intensity(_intensity)


func _process(delta: float) -> void:
	step_visual(delta)


func set_health_ratio(ratio: float) -> void:
	_health_ratio = clampf(ratio, 0.0, 1.0)
	if _health_ratio < HEALTH_THRESHOLD:
		_severity = clampf(1.0 - _health_ratio / HEALTH_THRESHOLD, 0.0, 1.0)
	else:
		_severity = 0.0
	if _severity <= 0.0:
		_pulse_phase = 0.0
		_intensity = 0.0
		_apply_intensity(0.0)
		visible = false
		return
	visible = true


func step_visual(delta: float) -> void:
	if _severity <= 0.0:
		return
	_pulse_phase = fmod(_pulse_phase + maxf(delta, 0.0) * PULSE_SPEED, TAU)
	var pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
	var target: float = _severity * lerpf(MIN_PULSE_ALPHA, MAX_PULSE_ALPHA, pulse)
	_intensity = move_toward(_intensity, target, FADE_IN_SPEED * maxf(delta, 0.0))
	_apply_intensity(_intensity)


func is_active() -> bool:
	return _severity > 0.0


func get_intensity() -> float:
	return _intensity


func get_health_ratio() -> float:
	return _health_ratio


func get_severity() -> float:
	return _severity


func _apply_intensity(value: float) -> void:
	if _vignette_material == null:
		return
	_vignette_material.set_shader_parameter("intensity", clampf(value, 0.0, 1.0))
