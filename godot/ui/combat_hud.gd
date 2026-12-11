class_name CombatHud
extends CombatHudWidgetSlots

const HITMARKER_SECONDS: float = 0.12
const HITMARKER_BODY_COLOR: Color = Color(1.0, 0.95, 0.85)
const HITMARKER_CRIT_COLOR: Color = Color(1.0, 0.85, 0.2)
const HITMARKER_KILL_COLOR: Color = Color(1.0, 0.35, 0.25)
const HITMARKER_BODY_FONT_SIZE: int = 30
const HITMARKER_CRIT_FONT_SIZE: int = 40
const HITMARKER_KILL_FONT_SIZE: int = 46
const LOW_AMMO_TINT: Color = Color(1.0, 0.3, 0.3)
const LOW_AMMO_RATIO: float = 0.2

var _crosshair_label: Label
var _dynamic_reticle: DynamicReticle
var _ability_widget: AbilityHudWidget
var _ammo_label: Label
var _active_weapon_label: Label
var _holstered_label: Label
var _hitmarker_label: Label
var _hitmarker_timer: Timer
var _current_ammo: int = 12
var _max_ammo: int = 12
var _is_reloading: bool = false
var _active_weapon_name: String = ""
var _holstered_name: String = ""
var _holstered_ammo: int = 0
var _holstered_max: int = 0
var _hitmarker_pending: bool = false
var _pending_hitmarker_color: Color = HITMARKER_BODY_COLOR
var _pending_hitmarker_font_size: int = HITMARKER_BODY_FONT_SIZE
var _ability_display_name: String = "FRAG"
var _ability_key_hint: String = "G / LB"
var _ability_cooldown_remaining: float = 0.0
var _ability_cooldown_total: float = 0.0
var _reticle_weapon_style: int = 0
var _reticle_target_hovered: bool = false
var _reticle_is_sprinting: bool = false
var _reticle_is_reloading: bool = false
var _reticle_movement_spread: float = 0.0
var _pending_ads_blend: float = 0.0
var _ui_zoom: float = 1.0


func _ready() -> void:
	_build_ui()
	on_ability_changed(
		_ability_display_name,
		_ability_key_hint,
		_ability_cooldown_remaining,
		_ability_cooldown_total,
	)
	on_barrier_changed(
		_barrier_display_name,
		_barrier_key_hint,
		_barrier_cooldown_remaining,
		_barrier_cooldown_total,
	)
	on_reticle_updated(
		_reticle_weapon_style,
		_reticle_target_hovered,
		_reticle_is_sprinting,
		_reticle_is_reloading,
		_reticle_movement_spread,
	)
	on_ads_changed(_pending_ads_blend, false)
	on_vitals_changed(
		_vitals_current_shield,
		_vitals_max_shield,
		_vitals_current_health,
		_vitals_max_health,
		_vitals_shield_type,
		_vitals_is_recharging,
	)
	on_element_changed(_element_damage_type, _element_supports_toggle)
	_refresh_ammo()
	_refresh_loadout()
	if _hitmarker_pending:
		_show_hitmarker()


func on_ammo_changed(current: int, max_ammo: int, is_reloading: bool) -> void:
	_current_ammo = current
	_max_ammo = max_ammo
	_is_reloading = is_reloading
	if _ammo_label != null:
		_refresh_ammo()


func on_loadout_changed(
	_active_index: int,
	active_name: String,
	holstered_name: String,
	holstered_ammo: int,
	holstered_max: int,
) -> void:
	_active_weapon_name = active_name
	_holstered_name = holstered_name
	_holstered_ammo = holstered_ammo
	_holstered_max = holstered_max
	if _active_weapon_label != null:
		_refresh_loadout()


func on_shot_fired(hit: bool) -> void:
	if not hit:
		return
	_flash_hitmarker(HITMARKER_BODY_COLOR, HITMARKER_BODY_FONT_SIZE)


func on_hit_landed(_hit_position: Vector3, _damage: float, is_crit: bool, killed: bool) -> void:
	var color: Color = HITMARKER_BODY_COLOR
	var font_size: int = HITMARKER_BODY_FONT_SIZE
	if killed:
		color = HITMARKER_KILL_COLOR
		font_size = HITMARKER_KILL_FONT_SIZE
	elif is_crit:
		color = HITMARKER_CRIT_COLOR
		font_size = HITMARKER_CRIT_FONT_SIZE
	_flash_hitmarker(color, font_size)


func _flash_hitmarker(color: Color, font_size: int) -> void:
	_hitmarker_pending = true
	_pending_hitmarker_color = color
	_pending_hitmarker_font_size = font_size
	if _hitmarker_label != null:
		_show_hitmarker()


func on_ads_changed(ads_blend: float, _is_aiming: bool) -> void:
	_pending_ads_blend = clampf(ads_blend, 0.0, 1.0)
	if _crosshair_label != null:
		_crosshair_label.modulate.a = 1.0 - _pending_ads_blend
	if _dynamic_reticle != null:
		_dynamic_reticle.set_ads_blend(_pending_ads_blend)


func on_ability_changed(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
) -> void:
	_ability_display_name = display_name
	_ability_key_hint = key_hint
	_ability_cooldown_remaining = cooldown_remaining
	_ability_cooldown_total = cooldown_total
	if _ability_widget != null:
		(
			_ability_widget
			. set_ability_state(
				display_name,
				key_hint,
				cooldown_remaining,
				cooldown_total,
			)
		)


func on_reticle_updated(
	weapon_style: int,
	target_hovered: bool,
	is_sprinting: bool,
	is_reloading: bool,
	movement_spread: float,
) -> void:
	_reticle_weapon_style = weapon_style
	_reticle_target_hovered = target_hovered
	_reticle_is_sprinting = is_sprinting
	_reticle_is_reloading = is_reloading
	_reticle_movement_spread = movement_spread
	if _dynamic_reticle == null:
		return
	_dynamic_reticle.visible = weapon_style >= 0
	if weapon_style < 0:
		return
	_dynamic_reticle.set_weapon_style(_weapon_style_from_index(weapon_style))
	_dynamic_reticle.set_target_hovered(target_hovered)
	_dynamic_reticle.set_sprinting(is_sprinting)
	_dynamic_reticle.set_reloading(is_reloading)
	_dynamic_reticle.set_movement_spread(movement_spread)


func on_ui_scale_changed(scale_factor: float) -> void:
	var clamped: float = clampf(
		scale_factor, PlayerSettings.UI_SCALE_MIN, PlayerSettings.UI_SCALE_MAX
	)
	_apply_ui_zoom(clamped)


func _apply_ui_zoom(zoom: float) -> void:
	_ui_zoom = zoom

	if _crosshair_label != null:
		_crosshair_label.add_theme_font_size_override("font_size", int(24.0 * zoom))
	if _dynamic_reticle != null:
		_dynamic_reticle.set_ui_scale(zoom)
	if _ammo_label != null:
		_ammo_label.add_theme_font_size_override("font_size", int(24.0 * zoom))
	if _active_weapon_label != null:
		_active_weapon_label.add_theme_font_size_override("font_size", int(20.0 * zoom))
	if _holstered_label != null:
		_holstered_label.add_theme_font_size_override("font_size", int(16.0 * zoom))
	if _hitmarker_label != null:
		_hitmarker_label.add_theme_font_size_override(
			"font_size", int(_pending_hitmarker_font_size * zoom)
		)
	if _ability_widget != null:
		_ability_widget.set_ui_scale(zoom)
	if _vitals_widget != null:
		_vitals_widget.set_ui_scale(zoom)
	if _element_badge != null:
		_element_badge.set_ui_scale(zoom)
	if _ammo_label != null:
		_ammo_label.offset_left = -260.0 * zoom
		_ammo_label.offset_top = -72.0 * zoom
		_ammo_label.offset_right = -32.0 * zoom
		_ammo_label.offset_bottom = -32.0 * zoom
	if _active_weapon_label != null:
		_set_loadout_label_scale(_active_weapon_label, -116.0, -78.0, zoom)
	if _holstered_label != null:
		_set_loadout_label_scale(_holstered_label, -152.0, -118.0, zoom)
	if _hitmarker_label != null:
		_hitmarker_label.offset_left = -32.0 * zoom
		_hitmarker_label.offset_top = -32.0 * zoom
		_hitmarker_label.offset_right = 32.0 * zoom
		_hitmarker_label.offset_bottom = 32.0 * zoom


func _set_loadout_label_scale(label: Label, top: float, bottom: float, zoom: float) -> void:
	label.offset_left = -460.0 * zoom
	label.offset_top = top * zoom
	label.offset_right = -32.0 * zoom
	label.offset_bottom = bottom * zoom


func on_shot_bloom_added(pixels: float) -> void:
	if _dynamic_reticle != null:
		_dynamic_reticle.add_bloom(pixels)


func get_crosshair_alpha() -> float:
	if _dynamic_reticle != null:
		return _dynamic_reticle.get_effective_alpha()
	return 1.0


func get_dynamic_reticle() -> DynamicReticle:
	return _dynamic_reticle


func get_ability_widget() -> AbilityHudWidget:
	return _ability_widget


func get_ammo_text() -> String:
	if _ammo_label != null:
		return _ammo_label.text
	return _format_ammo()


func get_active_weapon_text() -> String:
	if _active_weapon_label != null:
		return _active_weapon_label.text
	return _active_weapon_name


func get_holstered_text() -> String:
	if _holstered_label != null:
		return _holstered_label.text
	return _format_holstered()


func get_holstered_ammo_text() -> String:
	return "%d / %d" % [_holstered_ammo, _holstered_max]


func is_hitmarker_visible() -> bool:
	return _hitmarker_label != null and _hitmarker_label.visible


func get_hitmarker_color() -> Color:
	if _hitmarker_label != null:
		return _hitmarker_label.modulate
	return Color.WHITE


func get_hitmarker_font_size() -> int:
	if _hitmarker_label != null:
		return _hitmarker_label.get_theme_font_size("font_size")
	return 0


func get_ammo_color() -> Color:
	if _ammo_label != null:
		return _ammo_label.get_theme_color("font_color")
	return Color.WHITE


func _build_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_crosshair_label = _make_centered_label("Crosshair", "+", 24)
	_crosshair_label.visible = false
	add_child(_crosshair_label)

	_dynamic_reticle = DynamicReticle.new()
	_dynamic_reticle.name = "DynamicReticle"
	add_child(_dynamic_reticle)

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
	_ammo_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.92))
	_ammo_label.add_theme_constant_override("outline_size", 4)
	_ammo_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_label.offset_left = -260.0
	_ammo_label.offset_top = -72.0
	_ammo_label.offset_right = -32.0
	_ammo_label.offset_bottom = -32.0
	add_child(_ammo_label)

	_active_weapon_label = _make_loadout_label("ActiveWeaponLabel", 20, -116.0, -78.0)
	_active_weapon_label.add_theme_color_override("font_color", Color.WHITE)
	add_child(_active_weapon_label)

	_holstered_label = _make_loadout_label("HolsteredWeaponLabel", 16, -152.0, -118.0)
	_holstered_label.add_theme_color_override("font_color", Color(0.86, 0.91, 0.97))
	add_child(_holstered_label)

	_ability_widget = AbilityStackWidget.new()
	_ability_widget.name = "AbilityHudWidget"
	_ability_stack = _ability_widget as AbilityStackWidget
	add_child(_ability_widget)

	_vitals_widget = VitalsHudWidget.new()
	_vitals_widget.name = "VitalsHudWidget"
	add_child(_vitals_widget)

	_element_badge = ElementModeBadge.new()
	_element_badge.name = "ElementModeBadge"
	add_child(_element_badge)
	_element_badge.offset_left = -260.0
	_element_badge.offset_top = -28.0
	_element_badge.offset_right = -32.0
	_element_badge.offset_bottom = 0.0

	_hitmarker_timer = Timer.new()
	_hitmarker_timer.name = "HitmarkerTimer"
	_hitmarker_timer.wait_time = HITMARKER_SECONDS
	_hitmarker_timer.one_shot = true
	_hitmarker_timer.timeout.connect(_on_hitmarker_timeout)
	add_child(_hitmarker_timer)

	_build_blind_flash_overlay()
	_apply_ui_zoom(_ui_zoom)


func _make_loadout_label(
	label_name: String,
	font_size: int,
	top: float,
	bottom: float,
) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.92))
	label.add_theme_constant_override("outline_size", 4)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	label.offset_left = -460.0
	label.offset_top = top
	label.offset_right = -32.0
	label.offset_bottom = bottom
	return label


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


func _weapon_style_from_index(weapon_style: int) -> DynamicReticle.WeaponStyle:
	if weapon_style == 1:
		return DynamicReticle.WeaponStyle.STYLE_CARBINE
	return DynamicReticle.WeaponStyle.STYLE_PRECISION


func _refresh_ammo() -> void:
	if _ammo_label == null:
		return
	_ammo_label.text = _format_ammo()
	var low_ammo: bool = (
		not _is_reloading
		and _max_ammo > 0
		and float(_current_ammo) / float(_max_ammo) <= LOW_AMMO_RATIO
	)
	_ammo_label.add_theme_color_override("font_color", LOW_AMMO_TINT if low_ammo else Color.WHITE)


func _refresh_loadout() -> void:
	if _active_weapon_label != null:
		_active_weapon_label.text = _active_weapon_name
	if _holstered_label != null:
		_holstered_label.text = _format_holstered()


func _format_holstered() -> String:
	if _holstered_name.is_empty():
		return ""
	return "%s  %d / %d" % [_holstered_name, _holstered_ammo, _holstered_max]


func _format_ammo() -> String:
	if _is_reloading:
		return "RELOADING..."
	return "%d / %d" % [_current_ammo, _max_ammo]


func _show_hitmarker() -> void:
	_hitmarker_pending = false
	_hitmarker_label.modulate = _pending_hitmarker_color
	_hitmarker_label.add_theme_font_size_override(
		"font_size", int(_pending_hitmarker_font_size * _ui_zoom)
	)
	_hitmarker_label.visible = true
	_hitmarker_timer.start()


func _on_hitmarker_timeout() -> void:
	_hitmarker_label.visible = false
