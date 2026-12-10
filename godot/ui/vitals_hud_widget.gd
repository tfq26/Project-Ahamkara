class_name VitalsHudWidget
extends Control
## Self-contained top-center HUD bars showing Active Capacitor Shield stacked above
## Core Plating HP. Purely visual: fill amount and tint carry the state, with no
## numeric readout. Anchored clear of the bottom-left ability and bottom-right ammo.

enum ShieldType { MECH = 0, PHOTON = 1, DOPPLER = 2 }

const MECH_COLOR: Color = Color(0.2, 0.85, 0.95, 1.0)
const PHOTON_COLOR: Color = Color(1.0, 0.78, 0.15, 1.0)
const DOPPLER_COLOR: Color = Color(0.7, 0.2, 1.0, 1.0)
const HEALTH_COLOR: Color = Color(0.25, 0.85, 0.35, 1.0)
const HEALTH_LOW_COLOR: Color = Color(0.95, 0.25, 0.25, 1.0)
const BG_COLOR: Color = Color(0.06, 0.08, 0.12, 0.68)
const BAR_HEIGHT: float = 7.0
const BAR_GAP: float = 3.0
const CORNER_RADIUS: int = 6
const WIDGET_WIDTH: float = 280.0
const WIDGET_HEIGHT: float = 28.0
const LOW_HEALTH_RATIO: float = 0.25

var _panel: PanelContainer
var _shield_bar_bg: ColorRect
var _shield_bar_fill: ColorRect
var _health_bar_bg: ColorRect
var _health_bar_fill: ColorRect

var _current_shield: float = 0.0
var _max_shield: float = 100.0
var _current_health: float = 100.0
var _max_health: float = 100.0
var _shield_type: int = ShieldType.MECH
var _is_recharging: bool = false
var _ui_zoom: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -WIDGET_WIDTH / 2.0
	offset_top = 18.0
	offset_right = WIDGET_WIDTH / 2.0
	offset_bottom = 18.0 + WIDGET_HEIGHT
	_build_ui()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "VitalsPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = BG_COLOR
	panel_style.set_corner_radius_all(CORNER_RADIUS)
	panel_style.content_margin_left = 10.0
	panel_style.content_margin_right = 10.0
	panel_style.content_margin_top = 4.0
	panel_style.content_margin_bottom = 4.0
	_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "VitalsVBox"
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", BAR_GAP)
	_panel.add_child(vbox)

	_shield_bar_bg = _make_bar_bg("ShieldBarBg")
	_shield_bar_fill = _make_bar_fill("ShieldBarFill", MECH_COLOR)
	_shield_bar_bg.add_child(_shield_bar_fill)
	vbox.add_child(_shield_bar_bg)

	_health_bar_bg = _make_bar_bg("HealthBarBg")
	_health_bar_fill = _make_bar_fill("HealthBarFill", HEALTH_COLOR)
	_health_bar_bg.add_child(_health_bar_fill)
	vbox.add_child(_health_bar_bg)

	_refresh_all()


# --- Call-Down API ---


func set_vitals(
	current_shield: float,
	max_shield: float,
	current_health: float,
	max_health: float,
	shield_type: int = ShieldType.MECH,
	is_recharging: bool = false,
) -> void:
	_current_shield = maxf(current_shield, 0.0)
	_max_shield = maxf(max_shield, 0.0)
	_current_health = maxf(current_health, 0.0)
	_max_health = maxf(max_health, 0.0)
	_shield_type = clampi(shield_type, 0, 2)
	_is_recharging = is_recharging
	if _health_bar_fill != null:
		_refresh_all()


func get_shield_ratio() -> float:
	if _max_shield <= 0.0:
		return 0.0
	return clampf(_current_shield / _max_shield, 0.0, 1.0)


func get_health_ratio() -> float:
	if _max_health <= 0.0:
		return 0.0
	return clampf(_current_health / _max_health, 0.0, 1.0)


func is_recharging() -> bool:
	return _is_recharging


func set_ui_scale(zoom: float) -> void:
	_ui_zoom = zoom
	var scaled_width: float = WIDGET_WIDTH * zoom
	var scaled_height: float = WIDGET_HEIGHT * zoom
	offset_left = -scaled_width / 2.0
	offset_top = 18.0 * zoom
	offset_right = scaled_width / 2.0
	offset_bottom = (18.0 + WIDGET_HEIGHT) * zoom
	if _panel != null:
		var panel_style: StyleBoxFlat = _panel.get_theme_stylebox("panel") as StyleBoxFlat
		if panel_style != null:
			panel_style.set_corner_radius_all(int(CORNER_RADIUS * zoom))
			panel_style.content_margin_left = 10.0 * zoom
			panel_style.content_margin_right = 10.0 * zoom
			panel_style.content_margin_top = 4.0 * zoom
			panel_style.content_margin_bottom = 4.0 * zoom
	if _shield_bar_bg != null:
		_shield_bar_bg.custom_minimum_size = Vector2(0.0, BAR_HEIGHT * zoom)
	if _health_bar_bg != null:
		_health_bar_bg.custom_minimum_size = Vector2(0.0, BAR_HEIGHT * zoom)
	if _shield_bar_fill != null:
		_shield_bar_fill.offset_bottom = BAR_HEIGHT * zoom
	if _health_bar_fill != null:
		_health_bar_fill.offset_bottom = BAR_HEIGHT * zoom


# --- Internal helpers ---


func _shield_fill_color() -> Color:
	match _shield_type:
		ShieldType.PHOTON:
			return PHOTON_COLOR
		ShieldType.DOPPLER:
			return DOPPLER_COLOR
		_:
			return MECH_COLOR


func _health_fill_color() -> Color:
	if _max_health > 0.0 and get_health_ratio() <= LOW_HEALTH_RATIO:
		return HEALTH_LOW_COLOR
	return HEALTH_COLOR


func _refresh_all() -> void:
	_shield_bar_fill.color = _shield_fill_color()
	var shield_ratio: float = get_shield_ratio()
	_shield_bar_fill.anchor_right = shield_ratio
	_shield_bar_bg.visible = _max_shield > 0.0

	_health_bar_fill.color = _health_fill_color()
	var health_ratio: float = get_health_ratio()
	_health_bar_fill.anchor_right = health_ratio


func _make_bar_bg(name: String) -> ColorRect:
	var bg: ColorRect = ColorRect.new()
	bg.name = name
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.14, 0.17, 0.22, 0.85)
	bg.custom_minimum_size = Vector2(0.0, BAR_HEIGHT)
	return bg


func _make_bar_fill(name: String, color: Color) -> ColorRect:
	var fill: ColorRect = ColorRect.new()
	fill.name = name
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.color = color
	fill.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	fill.anchor_right = 1.0
	fill.offset_left = 0.0
	fill.offset_top = 0.0
	fill.offset_right = 0.0
	fill.offset_bottom = BAR_HEIGHT
	return fill
