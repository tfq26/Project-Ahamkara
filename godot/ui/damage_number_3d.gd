class_name DamageNumber3D
extends Node3D
## Floating world-space damage readout. Deterministic: callers drive motion via
## step_visual(delta); the node frees itself once its lifetime elapses.

const LIFETIME_SECONDS: float = 0.65
const RISE_SPEED_MPS: float = 1.1
const SPAWN_OFFSET: Vector3 = Vector3(0.0, 0.15, 0.0)
const BODY_FONT_SIZE: int = 42
const CRIT_FONT_SIZE: int = 64
const BODY_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const CRIT_COLOR: Color = Color(1.0, 0.85, 0.2, 1.0)

var _label: Label3D = null
var _age: float = 0.0
var _is_crit: bool = false


func _init() -> void:
	_label = Label3D.new()
	_label.name = "DamageLabel"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = false
	_label.pixel_size = 0.005
	_label.text = ""
	add_child(_label)


func setup(damage: float, is_crit: bool) -> void:
	_is_crit = is_crit
	_age = 0.0
	if _label == null:
		return
	_label.text = "%d" % int(roundf(damage))
	if is_crit:
		_label.font_size = CRIT_FONT_SIZE
		_label.modulate = CRIT_COLOR
		_label.outline_size = 12
	else:
		_label.font_size = BODY_FONT_SIZE
		_label.modulate = BODY_COLOR
		_label.outline_size = 6


func step_visual(delta: float) -> void:
	if delta <= 0.0:
		return
	_age += delta
	position.y += RISE_SPEED_MPS * delta
	var alpha: float = clampf(1.0 - _age / LIFETIME_SECONDS, 0.0, 1.0)
	if _label != null:
		_label.modulate.a = alpha
		_label.outline_modulate.a = alpha
	if _age >= LIFETIME_SECONDS:
		queue_free()


func is_crit() -> bool:
	return _is_crit


func get_label() -> Label3D:
	return _label


func get_age() -> float:
	return _age
