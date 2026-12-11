class_name SniperZoom
extends RefCounted
## Continuous, data-driven sniper magnification and ADS sensitivity.

signal zoom_changed(level: float)

const DEFAULT_MIN_ZOOM: float = 1.0
const DEFAULT_MAX_ZOOM: float = 8.0
const WHEEL_ZOOM_STEP: float = 0.5
const STICK_ZOOM_RATE: float = 4.0

var min_zoom: float = DEFAULT_MIN_ZOOM
var max_zoom: float = DEFAULT_MAX_ZOOM
var zoom_level: float = DEFAULT_MIN_ZOOM
var is_aiming: bool = false


func configure(weapon_data: WeaponData) -> void:
	if weapon_data == null:
		min_zoom = DEFAULT_MIN_ZOOM
		max_zoom = DEFAULT_MIN_ZOOM
		set_zoom(DEFAULT_MIN_ZOOM)
		return
	min_zoom = maxf(weapon_data.min_zoom, DEFAULT_MIN_ZOOM)
	max_zoom = clampf(weapon_data.max_zoom, min_zoom, DEFAULT_MAX_ZOOM)
	set_zoom(zoom_level)


func set_aiming(aiming: bool) -> void:
	is_aiming = aiming


func set_zoom(value: float) -> void:
	var next_zoom: float = clampf(value, min_zoom, max_zoom)
	if is_equal_approx(next_zoom, zoom_level):
		return
	zoom_level = next_zoom
	zoom_changed.emit(zoom_level)


func adjust_zoom(amount: float) -> void:
	set_zoom(zoom_level + amount)


func get_zoom() -> float:
	return zoom_level


func get_sensitivity_scale() -> float:
	return 1.0 / zoom_level


func handle_wheel(direction: int) -> bool:
	if not is_aiming or direction == 0 or is_equal_approx(min_zoom, max_zoom):
		return false
	adjust_zoom(float(direction) * WHEEL_ZOOM_STEP)
	return true


func update_stick(axis_value: float, delta: float) -> bool:
	if (
		not is_aiming
		or is_equal_approx(min_zoom, max_zoom)
		or absf(axis_value) < 0.01
		or delta <= 0.0
	):
		return false
	adjust_zoom(-axis_value * STICK_ZOOM_RATE * delta)
	return true
