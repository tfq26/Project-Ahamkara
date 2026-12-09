class_name CombatHud
extends Control

const HITMARKER_SECONDS: float = 0.12

var _crosshair_label: Label
var _ammo_label: Label
var _hitmarker_label: Label
var _hitmarker_timer: Timer
var _current_ammo: int = 12
var _max_ammo: int = 12
var _is_reloading: bool = false
var _hitmarker_pending: bool = false


func _ready() -> void:
	_build_ui()
	_refresh_ammo()
	if _hitmarker_pending:
		_show_hitmarker()


func on_ammo_changed(current: int, max_ammo: int, is_reloading: bool) -> void:
	_current_ammo = current
	_max_ammo = max_ammo
	_is_reloading = is_reloading
	if _ammo_label != null:
		_refresh_ammo()


func on_shot_fired(hit: bool) -> void:
	if not hit:
		return

	_hitmarker_pending = true
	if _hitmarker_label != null:
		_show_hitmarker()


func on_ads_changed(ads_blend: float, _is_aiming: bool) -> void:
	if _crosshair_label != null:
		_crosshair_label.modulate.a = clampf(1.0 - ads_blend, 0.0, 1.0)


func get_crosshair_alpha() -> float:
	if _crosshair_label != null:
		return _crosshair_label.modulate.a
	return 1.0


func get_ammo_text() -> String:
	if _ammo_label != null:
		return _ammo_label.text
	return _format_ammo()


func is_hitmarker_visible() -> bool:
	return _hitmarker_label != null and _hitmarker_label.visible


func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_crosshair_label = _make_centered_label("Crosshair", "+", 24)
	add_child(_crosshair_label)

	_hitmarker_label = _make_centered_label("Hitmarker", "×", 30)
	_hitmarker_label.modulate = Color(1.0, 0.85, 0.3)
	_hitmarker_label.visible = false
	add_child(_hitmarker_label)

	_ammo_label = Label.new()
	_ammo_label.name = "AmmoLabel"
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_label.add_theme_font_size_override("font_size", 24)
	_ammo_label.add_theme_color_override("font_color", Color.WHITE)
	_ammo_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_label.offset_left = -260.0
	_ammo_label.offset_top = -72.0
	_ammo_label.offset_right = -32.0
	_ammo_label.offset_bottom = -32.0
	add_child(_ammo_label)

	_hitmarker_timer = Timer.new()
	_hitmarker_timer.name = "HitmarkerTimer"
	_hitmarker_timer.wait_time = HITMARKER_SECONDS
	_hitmarker_timer.one_shot = true
	_hitmarker_timer.timeout.connect(_on_hitmarker_timeout)
	add_child(_hitmarker_timer)


func _make_centered_label(label_name: String, text: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.offset_left = -32.0
	label.offset_top = -32.0
	label.offset_right = 32.0
	label.offset_bottom = 32.0
	return label


func _refresh_ammo() -> void:
	if _ammo_label != null:
		_ammo_label.text = _format_ammo()


func _format_ammo() -> String:
	if _is_reloading:
		return "RELOADING..."
	return "%d / %d" % [_current_ammo, _max_ammo]


func _show_hitmarker() -> void:
	_hitmarker_pending = false
	_hitmarker_label.visible = true
	_hitmarker_timer.start()


func _on_hitmarker_timeout() -> void:
	_hitmarker_label.visible = false
