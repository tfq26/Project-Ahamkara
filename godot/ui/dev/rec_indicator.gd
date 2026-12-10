class_name RecIndicator
extends CanvasLayer
## Small REC dot shown while the dev clip recorder is recording.

const DOT_COLOR: Color = Color(1.0, 0.15, 0.15, 1.0)
const DOT_DIAMETER: float = 14.0
const SCREEN_MARGIN: Vector2 = Vector2(24.0, 20.0)

var _recording: bool = false
var _dot: RecDot


func _ready() -> void:
	layer = 20
	_dot = RecDot.new()
	_dot.color = DOT_COLOR
	_dot.diameter = DOT_DIAMETER
	_dot.anchor_left = 1.0
	_dot.anchor_right = 1.0
	_dot.offset_left = -SCREEN_MARGIN.x - DOT_DIAMETER
	_dot.offset_right = -SCREEN_MARGIN.x
	_dot.offset_top = SCREEN_MARGIN.y
	_dot.offset_bottom = SCREEN_MARGIN.y + DOT_DIAMETER
	add_child(_dot)
	visible = false


func set_recording(active: bool) -> void:
	_recording = active
	visible = active


func is_recording() -> bool:
	return _recording


class RecDot:
	extends Control

	var color: Color = Color.RED
	var diameter: float = 12.0

	func _draw() -> void:
		draw_circle(Vector2(diameter, diameter) * 0.5, diameter * 0.5, color)
