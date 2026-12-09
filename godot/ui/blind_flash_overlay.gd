class_name BlindFlashOverlay
extends ColorRect
## Full-screen Photon blind flash. Purely presentational; gameplay decides when
## the local player is inside a blind pulse and calls flash().

const DEFAULT_DURATION_SECONDS: float = 0.55
const PEAK_ALPHA: float = 0.86
const FLASH_COLOR: Color = Color(1.0, 0.96, 0.82, 1.0)

var _duration: float = DEFAULT_DURATION_SECONDS
var _remaining: float = 0.0


func _ready() -> void:
	name = "BlindFlashOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = FLASH_COLOR
	visible = false
	_apply_alpha(0.0)


func _process(delta: float) -> void:
	step_visual(delta)


func flash(
	duration_seconds: float = DEFAULT_DURATION_SECONDS,
	peak_alpha: float = PEAK_ALPHA,
) -> void:
	_duration = maxf(duration_seconds, 0.001)
	_remaining = _duration
	visible = true
	_apply_alpha(clampf(peak_alpha, 0.0, 1.0))


func trigger_blind(duration_seconds: float = DEFAULT_DURATION_SECONDS) -> void:
	flash(duration_seconds)


func step_visual(delta: float) -> void:
	if _remaining <= 0.0:
		return
	_remaining = maxf(0.0, _remaining - maxf(delta, 0.0))
	var ratio: float = _remaining / _duration if _duration > 0.0 else 0.0
	_apply_alpha(PEAK_ALPHA * ratio)
	if _remaining <= 0.0:
		visible = false


func is_flashing() -> bool:
	return _remaining > 0.0


func get_flash_alpha() -> float:
	return color.a


func get_remaining_seconds() -> float:
	return _remaining


func _apply_alpha(alpha: float) -> void:
	var next_color: Color = FLASH_COLOR
	next_color.a = clampf(alpha, 0.0, 1.0)
	color = next_color
