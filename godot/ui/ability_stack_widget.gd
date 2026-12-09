class_name AbilityStackWidget
extends AbilityHudWidget
## Shared bottom-left grenade + barrier ability widget. Grenade controls remain
## inherited from AbilityHudWidget; the barrier row adds element stance pips and
## a cooldown fill that follows the active weapon element.

const BARRIER_MECH_COLOR: Color = Color(1.0, 0.72, 0.25, 1.0)
const BARRIER_PHOTON_COLOR: Color = Color(1.0, 0.45, 0.2, 1.0)
const BARRIER_DOPPLER_COLOR: Color = Color(0.35, 0.85, 1.0, 1.0)
const BARRIER_INACTIVE_PIP_COLOR: Color = Color(0.2, 0.24, 0.3, 0.85)

var _barrier_title_label: Label
var _barrier_bar_bg: ColorRect
var _barrier_bar_fill: ColorRect
var _barrier_status_label: Label
var _barrier_pips: Array[ColorRect] = []

var _barrier_display_name: String = "BARRIER"
var _barrier_key_hint: String = "F / RB"
var _barrier_cooldown_remaining: float = 0.0
var _barrier_cooldown_total: float = 25.0
var _barrier_element_type: int = DamageType.Type.MECH


func _ready() -> void:
	super._ready()
	offset_top = -168.0
	_build_barrier_row()
	_refresh_barrier()


func set_barrier_state(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
) -> void:
	_barrier_display_name = display_name
	_barrier_key_hint = key_hint
	_barrier_cooldown_remaining = cooldown_remaining
	_barrier_cooldown_total = cooldown_total
	_refresh_barrier()


func set_barrier_element(element_type: int) -> void:
	_barrier_element_type = element_type
	_refresh_barrier()


func set_barrier_element_type(element_type: int) -> void:
	set_barrier_element(element_type)


func get_barrier_status_text() -> String:
	if _barrier_status_label != null:
		return _barrier_status_label.text
	return _format_barrier_status()


func get_barrier_title_text() -> String:
	if _barrier_title_label != null:
		return _barrier_title_label.text
	return "[%s]  %s" % [_barrier_key_hint, _barrier_display_name]


func get_barrier_fill_ratio() -> float:
	if _barrier_cooldown_total <= 0.0:
		return 1.0
	return clampf(1.0 - _barrier_cooldown_remaining / _barrier_cooldown_total, 0.0, 1.0)


func is_barrier_ready_visual() -> bool:
	return _barrier_cooldown_remaining <= 0.0


func get_barrier_element_type() -> int:
	return _barrier_element_type


func get_barrier_tint() -> Color:
	return _element_color(_barrier_element_type)


func _build_barrier_row() -> void:
	var separator: HSeparator = HSeparator.new()
	separator.name = "BarrierSeparator"
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_child(separator)

	var header: HBoxContainer = HBoxContainer.new()
	header.name = "BarrierHeader"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 6)
	_content_vbox.add_child(header)

	_barrier_title_label = _make_outlined_label("BarrierTitle", 16, HORIZONTAL_ALIGNMENT_LEFT)
	_barrier_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_barrier_title_label)

	var pip_row: HBoxContainer = HBoxContainer.new()
	pip_row.name = "BarrierElementPips"
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_row.add_theme_constant_override("separation", 3)
	header.add_child(pip_row)
	_barrier_pips.clear()
	for element_type: int in [
		DamageType.Type.MECH,
		DamageType.Type.PHOTON,
		DamageType.Type.DOPPLER,
	]:
		var pip: ColorRect = ColorRect.new()
		pip.name = "ElementPip%d" % element_type
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.custom_minimum_size = Vector2(8.0, 8.0)
		pip_row.add_child(pip)
		_barrier_pips.append(pip)

	_barrier_bar_bg = ColorRect.new()
	_barrier_bar_bg.name = "BarrierBarBg"
	_barrier_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrier_bar_bg.color = Color(0.14, 0.17, 0.22, 0.85)
	_barrier_bar_bg.custom_minimum_size = Vector2(0.0, BAR_HEIGHT)
	_content_vbox.add_child(_barrier_bar_bg)

	_barrier_bar_fill = ColorRect.new()
	_barrier_bar_fill.name = "BarrierBarFill"
	_barrier_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrier_bar_fill.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_barrier_bar_fill.offset_bottom = BAR_HEIGHT
	_barrier_bar_bg.add_child(_barrier_bar_fill)

	_barrier_status_label = _make_outlined_label("BarrierStatus", 14, HORIZONTAL_ALIGNMENT_RIGHT)
	_content_vbox.add_child(_barrier_status_label)


func _refresh_barrier() -> void:
	if _barrier_title_label != null:
		_barrier_title_label.text = ("[%s]  %s" % [_barrier_key_hint, _barrier_display_name])
	if _barrier_status_label != null:
		_barrier_status_label.text = _format_barrier_status()
	_refresh_barrier_fill()
	_refresh_barrier_pips()


func _refresh_barrier_fill() -> void:
	if _barrier_bar_fill == null:
		return
	var ratio: float = get_barrier_fill_ratio()
	_barrier_bar_fill.anchor_left = 0.0
	_barrier_bar_fill.anchor_right = ratio
	_barrier_bar_fill.offset_left = 0.0
	_barrier_bar_fill.offset_right = 0.0
	_barrier_bar_fill.color = (get_barrier_tint() if ratio >= 1.0 else BARRIER_INACTIVE_PIP_COLOR)


func _refresh_barrier_pips() -> void:
	for index: int in range(_barrier_pips.size()):
		var pip: ColorRect = _barrier_pips[index]
		if pip == null:
			continue
		var pip_element: int = index
		pip.color = (
			_element_color(pip_element)
			if pip_element == _barrier_element_type
			else BARRIER_INACTIVE_PIP_COLOR
		)


func _format_barrier_status() -> String:
	if _barrier_cooldown_remaining <= 0.0:
		return "READY"
	return "%.1fs" % _barrier_cooldown_remaining


static func _element_color(element_type: int) -> Color:
	match element_type:
		DamageType.Type.PHOTON:
			return BARRIER_PHOTON_COLOR
		DamageType.Type.DOPPLER:
			return BARRIER_DOPPLER_COLOR
		_:
			return BARRIER_MECH_COLOR
