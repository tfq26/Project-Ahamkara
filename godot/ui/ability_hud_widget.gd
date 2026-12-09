class_name AbilityHudWidget
extends Control
## Self-contained bottom-left ability cluster (key hint + fill bar + status text).
## Anchored cleanly with crisp dark outlines on text.

const READY_COLOR: Color = Color(0.35, 0.97, 1.0, 1.0)
const CHARGING_COLOR: Color = Color(0.55, 0.65, 0.78, 0.9)
const BG_COLOR: Color = Color(0.06, 0.08, 0.12, 0.78)
const BAR_HEIGHT: float = 8.0
const CORNER_RADIUS: int = 4

var _panel: PanelContainer
var _content_vbox: VBoxContainer
var _title_label: Label
var _bar_bg: ColorRect
var _bar_fill: ColorRect
var _status_label: Label

var _display_name: String = "FRAG"
var _key_hint: String = "G / LB"
var _cooldown_remaining: float = 0.0
var _cooldown_total: float = 10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 32.0
	offset_top = -96.0
	offset_right = 232.0
	offset_bottom = -32.0
	_build_ui()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "AbilityPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = BG_COLOR
	panel_style.set_corner_radius_all(CORNER_RADIUS)
	panel_style.content_margin_left = 10.0
	panel_style.content_margin_right = 10.0
	panel_style.content_margin_top = 6.0
	panel_style.content_margin_bottom = 6.0
	_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)

	_content_vbox = VBoxContainer.new()
	_content_vbox.name = "AbilityVBox"
	_content_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(_content_vbox)

	_title_label = _make_outlined_label("AbilityTitle", 16, HORIZONTAL_ALIGNMENT_LEFT)
	_title_label.text = "[G / LB]  FRAG"
	_content_vbox.add_child(_title_label)

	_bar_bg = ColorRect.new()
	_bar_bg.name = "BarBg"
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.color = Color(0.14, 0.17, 0.22, 0.85)
	_bar_bg.custom_minimum_size = Vector2(0.0, BAR_HEIGHT)
	_content_vbox.add_child(_bar_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.name = "BarFill"
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.color = READY_COLOR
	_bar_fill.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_bar_fill.anchor_right = 1.0
	_bar_fill.offset_left = 0.0
	_bar_fill.offset_top = 0.0
	_bar_fill.offset_right = 0.0
	_bar_fill.offset_bottom = BAR_HEIGHT
	_bar_bg.add_child(_bar_fill)

	_status_label = _make_outlined_label("AbilityStatus", 14, HORIZONTAL_ALIGNMENT_RIGHT)
	_status_label.text = "READY"
	_content_vbox.add_child(_status_label)

	_refresh_fill()


# --- Call-Down API ---


func set_ability_state(
	display_name: String, key_hint: String, cooldown_remaining: float, cooldown_total: float
) -> void:
	_display_name = display_name
	_key_hint = key_hint
	_cooldown_remaining = cooldown_remaining
	_cooldown_total = cooldown_total
	if _title_label != null:
		_title_label.text = "[%s]  %s" % [key_hint, display_name]
	if _status_label != null:
		_status_label.text = _format_status()
	_refresh_fill()


# --- Read-only getters for testing ---


func get_status_text() -> String:
	if _status_label != null:
		return _status_label.text
	return _format_status()


func get_title_text() -> String:
	if _title_label != null:
		return _title_label.text
	return "[%s]  %s" % [_key_hint, _display_name]


func get_fill_ratio() -> float:
	if _cooldown_total <= 0.0:
		return 1.0
	return clampf(1.0 - _cooldown_remaining / _cooldown_total, 0.0, 1.0)


func is_ready_visual() -> bool:
	return _cooldown_remaining <= 0.0


# --- Internal helpers ---


func _format_status() -> String:
	if _cooldown_remaining <= 0.0:
		return "READY"
	return "%.1fs" % _cooldown_remaining


func _refresh_fill() -> void:
	if _bar_fill == null:
		return
	var ratio: float = get_fill_ratio()
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_right = ratio
	_bar_fill.offset_left = 0.0
	_bar_fill.offset_right = 0.0
	_bar_fill.color = READY_COLOR if ratio >= 1.0 else CHARGING_COLOR


func _make_outlined_label(
	label_name: String, font_size: int, alignment: HorizontalAlignment
) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.09, 0.82))
	label.add_theme_constant_override("outline_size", 4)
	return label
