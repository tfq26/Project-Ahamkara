class_name AbilityHudWidget
extends Control
## Self-contained bottom-left ability widget. Purely visual: a cooldown fill
## bar carries readiness without key hints, labels, or status text.

const READY_COLOR: Color = Color(0.35, 0.97, 1.0, 1.0)
const CHARGING_COLOR: Color = Color(0.55, 0.65, 0.78, 0.9)
const BG_COLOR: Color = Color(0.06, 0.08, 0.12, 0.68)
const BAR_HEIGHT: float = 8.0
const CORNER_RADIUS: int = 6
const WIDGET_WIDTH: float = 200.0
const WIDGET_HEIGHT: float = 32.0

var _panel: PanelContainer
var _content_vbox: VBoxContainer
var _bar_bg: ColorRect
var _bar_fill: ColorRect

var _cooldown_remaining: float = 0.0
var _cooldown_total: float = 10.0
var _ui_zoom: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 32.0
	offset_top = -32.0 - WIDGET_HEIGHT
	offset_right = 32.0 + WIDGET_WIDTH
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

	_refresh_fill()


# --- Call-Down API ---


func set_ability_state(
	_display_name: String,
	_key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
) -> void:
	_cooldown_remaining = cooldown_remaining
	_cooldown_total = cooldown_total
	_refresh_fill()


# --- Read-only getters for testing ---


func get_fill_ratio() -> float:
	if _cooldown_total <= 0.0:
		return 1.0
	return clampf(1.0 - _cooldown_remaining / _cooldown_total, 0.0, 1.0)


func set_ui_scale(zoom: float) -> void:
	_ui_zoom = zoom
	offset_left = 32.0 * zoom
	offset_top = -(32.0 + WIDGET_HEIGHT) * zoom
	offset_right = (32.0 + WIDGET_WIDTH) * zoom
	offset_bottom = -32.0 * zoom
	if _panel != null:
		var panel_style: StyleBoxFlat = _panel.get_theme_stylebox("panel") as StyleBoxFlat
		if panel_style != null:
			panel_style.set_corner_radius_all(int(CORNER_RADIUS * zoom))
			panel_style.content_margin_left = 10.0 * zoom
			panel_style.content_margin_right = 10.0 * zoom
			panel_style.content_margin_top = 6.0 * zoom
			panel_style.content_margin_bottom = 6.0 * zoom
	if _bar_bg != null:
		_bar_bg.custom_minimum_size = Vector2(0.0, BAR_HEIGHT * zoom)
	if _bar_fill != null:
		_bar_fill.offset_bottom = BAR_HEIGHT * zoom
	if _content_vbox != null:
		_content_vbox.add_theme_constant_override("separation", int(4.0 * zoom))


func is_ready_visual() -> bool:
	return _cooldown_remaining <= 0.0


# --- Internal helpers ---


func _refresh_fill() -> void:
	if _bar_fill == null:
		return
	var ratio: float = get_fill_ratio()
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_right = ratio
	_bar_fill.offset_left = 0.0
	_bar_fill.offset_right = 0.0
	_bar_fill.color = READY_COLOR if ratio >= 1.0 else CHARGING_COLOR
