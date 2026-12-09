class_name DamageNumber3D
extends Node3D
## Floating world-space damage readout. Self-animates via _process:
## subtle pop-in scale (0.55 -> 1.12 -> 1.0) over POP_IN_SECONDS,
## holds crisp visibility until HOLD_END_SECONDS, then fades alpha
## to zero by LIFETIME_SECONDS and calls queue_free.

const LIFETIME_SECONDS: float = 0.50
const RISE_SPEED_MPS: float = 1.25
const SPAWN_OFFSET: Vector3 = Vector3(0.0, 0.15, 0.0)
const BODY_FONT_SIZE: int = 42
const CRIT_FONT_SIZE: int = 64
const BODY_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const CRIT_COLOR: Color = Color(1.0, 0.85, 0.2, 1.0)

## Seconds for the pop-in scale animation (0.55 -> 1.12 -> 1.0).
const POP_IN_SECONDS: float = 0.08
## Scale starts at this value at t=0.
const POP_IN_START: float = 0.55
## Scale peaks at this value before settling to 1.0.
const POP_IN_PEAK: float = 1.12
## Alpha stays fully opaque until this age (seconds).
const HOLD_END_SECONDS: float = 0.24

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
	# Reset scale for fresh pop-in animation
	_label.scale = Vector3(POP_IN_START, POP_IN_START, 1.0)


func _process(delta: float) -> void:
	step_visual(delta)


func step_visual(delta: float) -> void:
	if delta <= 0.0:
		return
	if _label == null:
		return
	_age += delta
	position.y += RISE_SPEED_MPS * delta

	# Pop-in scale animation over POP_IN_SECONDS
	if _age <= POP_IN_SECONDS:
		var t: float = _age / POP_IN_SECONDS  # 0.0 .. 1.0
		# Quadratic ease: 0.55 -> peak (1.12) -> 1.0
		var scale_val: float
		if t < 0.5:
			# Ramp up: START to PEAK
			var u: float = t / 0.5
			scale_val = lerpf(POP_IN_START, POP_IN_PEAK, u)
		else:
			# Ramp down: PEAK to 1.0
			var u: float = (t - 0.5) / 0.5
			scale_val = lerpf(POP_IN_PEAK, 1.0, u)
		_label.scale = Vector3(scale_val, scale_val, 1.0)

	# Alpha: hold fully opaque until HOLD_END_SECONDS, then fade to 0
	if _age < HOLD_END_SECONDS:
		_label.modulate.a = 1.0
		_label.outline_modulate.a = 1.0
	else:
		var fade_duration: float = LIFETIME_SECONDS - HOLD_END_SECONDS
		var fade_elapsed: float = _age - HOLD_END_SECONDS
		var alpha: float = 1.0 - clampf(fade_elapsed / fade_duration, 0.0, 1.0)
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


static func spawn_for(owner: Node, hit_position: Vector3, damage: float, is_crit: bool) -> void:
	if not owner.is_inside_tree():
		return
	var parent: Node = owner.get_tree().current_scene
	if parent == null:
		parent = owner.get_parent()
	if parent == null:
		return
	var damage_number: DamageNumber3D = DamageNumber3D.new()
	parent.add_child(damage_number)
	damage_number.global_position = hit_position + SPAWN_OFFSET
	damage_number.setup(damage, is_crit)
