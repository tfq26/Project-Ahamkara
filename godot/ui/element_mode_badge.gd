class_name ElementModeBadge
extends Control
## Compact pill badge near the bottom-right weapon/ammo readout showing current
## active weapon's element (MECH / PHOTON / DOPPLER) and swap hint when toggle
## is supported.

enum DamageType { MECH = 0, PHOTON = 1, DOPPLER = 2 }

const MECH_COLOR: Color = Color(0.2, 0.85, 0.95, 1.0)
const PHOTON_COLOR: Color = Color(1.0, 0.78, 0.15, 1.0)
const DOPPLER_COLOR: Color = Color(0.7, 0.2, 1.0, 1.0)
const BG_COLOR: Color = Color(0.06, 0.08, 0.12, 0.78)
const CORNER_RADIUS: int = 6
const DEFAULT_HINT: String = "V / Hold R"

var _panel: PanelContainer
var _element_label: Label
var _hint_label: Label
var _hint_container: HBoxContainer

var _damage_type: int = DamageType.MECH
var _supports_toggle: bool = false
var _hint_text: String = DEFAULT_HINT
var _ui_zoom: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -175.0
	offset_top = -28.0
	offset_right = 0.0
	offset_bottom = 0.0
	_build_ui()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "ElementPanel"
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

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.name = "ElementHBox"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	_panel.add_child(hbox)

	_element_label = _make_outlined_label("ElementLabel", 14, HORIZONTAL_ALIGNMENT_LEFT)
	_element_label.text = "MECH"
	hbox.add_child(_element_label)

	_hint_container = HBoxContainer.new()
	_hint_container.name = "HintContainer"
	_hint_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_hint_container)

	_hint_label = _make_outlined_label("HintLabel", 12, HORIZONTAL_ALIGNMENT_LEFT)
	_hint_label.text = DEFAULT_HINT
	_hint_label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_hint_container.add_child(_hint_label)

	_refresh_all()


# --- Call-Down API ---


func set_element_state(
	damage_type: int, supports_toggle: bool, hint_text: String = DEFAULT_HINT
) -> void:
	_damage_type = clampi(damage_type, 0, 2)
	_supports_toggle = supports_toggle
	_hint_text = hint_text
	if _element_label != null:
		_refresh_all()


func get_element_text() -> String:
	return _element_name(_damage_type)


func get_hint_text() -> String:
	return _hint_text


func get_accent_color() -> Color:
	return _damage_type_color(_damage_type)


func set_ui_scale(zoom: float) -> void:
	_ui_zoom = zoom
	offset_left = -175.0 * zoom
	offset_top = -28.0 * zoom
	offset_right = 0.0
	offset_bottom = 0.0
	if _element_label != null:
		_element_label.add_theme_font_size_override("font_size", int(14.0 * zoom))
	if _hint_label != null:
		_hint_label.add_theme_font_size_override("font_size", int(12.0 * zoom))
	if _panel != null:
		var panel_style: StyleBoxFlat = _panel.get_theme_stylebox("panel") as StyleBoxFlat
		if panel_style != null:
			panel_style.set_corner_radius_all(int(CORNER_RADIUS * zoom))
			panel_style.content_margin_left = 10.0 * zoom
			panel_style.content_margin_right = 10.0 * zoom
			panel_style.content_margin_top = 4.0 * zoom
			panel_style.content_margin_bottom = 4.0 * zoom
	if _hint_container != null:
		_hint_container.add_theme_constant_override("separation", int(8.0 * zoom))


# --- Internal helpers ---


func _refresh_all() -> void:
	_element_label.text = _element_name(_damage_type)
	var accent: Color = _damage_type_color(_damage_type)
	_element_label.add_theme_color_override("font_color", accent)

	_hint_label.text = _hint_text
	_hint_container.visible = _supports_toggle


func _element_name(damage_type: int) -> String:
	match damage_type:
		DamageType.PHOTON:
			return "PHOTON"
		DamageType.DOPPLER:
			return "DOPPLER"
		_:
			return "MECH"


func _damage_type_color(damage_type: int) -> Color:
	match damage_type:
		DamageType.PHOTON:
			return PHOTON_COLOR
		DamageType.DOPPLER:
			return DOPPLER_COLOR
		_:
			return MECH_COLOR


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
