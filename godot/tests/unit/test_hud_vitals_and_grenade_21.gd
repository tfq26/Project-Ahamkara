extends GutTest
## Unit tests for VitalsHudWidget and ElementModeBadge (Issue #18 / 2.1c).

const SHIELD_FILL_PATH: String = "VitalsPanel/VitalsVBox/ShieldBarBg/ShieldBarFill"

# ---------------------------------------------------------------------------
# VitalsHudWidget tests
# ---------------------------------------------------------------------------


func test_vitals_defaults_to_mech_shield() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	assert_almost_eq(widget.get_shield_ratio(), 0.0, 0.001)
	assert_almost_eq(widget.get_health_ratio(), 1.0, 0.001)
	assert_false(widget.is_recharging())


func test_vitals_full_shield_and_health() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(100.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.MECH, false)
	assert_almost_eq(widget.get_shield_ratio(), 1.0, 0.001)
	assert_almost_eq(widget.get_health_ratio(), 1.0, 0.001)
	assert_eq(widget.get_status_text(), "SHD 100 | HP 100")
	assert_false(widget.is_recharging())


func test_vitals_partial_shield_depleted_health() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(40.0, 100.0, 15.0, 100.0, VitalsHudWidget.ShieldType.PHOTON, true)
	assert_almost_eq(widget.get_shield_ratio(), 0.4, 0.001)
	assert_almost_eq(widget.get_health_ratio(), 0.15, 0.001)
	assert_eq(widget.get_status_text(), "SHD 40 | HP 15")
	assert_true(widget.is_recharging())


func test_vitals_zero_max_shield_yields_zero_ratio() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(10.0, 0.0, 50.0, 100.0, VitalsHudWidget.ShieldType.MECH, false)
	assert_almost_eq(widget.get_shield_ratio(), 0.0, 0.001)
	assert_almost_eq(widget.get_health_ratio(), 0.5, 0.001)


func test_vitals_zero_max_health_yields_zero_ratio() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(80.0, 100.0, 0.0, 0.0, VitalsHudWidget.ShieldType.DOPPLER, false)
	assert_almost_eq(widget.get_shield_ratio(), 0.8, 0.001)
	assert_almost_eq(widget.get_health_ratio(), 0.0, 0.001)


func test_vitals_shield_type_tint_mech_cyan() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(100.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.MECH, false)
	var fill: ColorRect = widget.get_node(SHIELD_FILL_PATH) as ColorRect
	assert_not_null(fill)
	assert_eq(fill.color, VitalsHudWidget.MECH_COLOR)


func test_vitals_shield_type_tint_photon_amber() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(100.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.PHOTON, false)
	var fill: ColorRect = widget.get_node(SHIELD_FILL_PATH) as ColorRect
	assert_not_null(fill)
	assert_eq(fill.color, VitalsHudWidget.PHOTON_COLOR)


func test_vitals_shield_type_tint_doppler_violet() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(100.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.DOPPLER, false)
	var fill: ColorRect = widget.get_node(SHIELD_FILL_PATH) as ColorRect
	assert_not_null(fill)
	assert_eq(fill.color, VitalsHudWidget.DOPPLER_COLOR)


func test_vitals_recharge_flag() -> void:
	var widget: VitalsHudWidget = _make_vitals_widget()
	widget.set_vitals(50.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.MECH, false)
	assert_false(widget.is_recharging())
	widget.set_vitals(50.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.MECH, true)
	assert_true(widget.is_recharging())
	widget.set_vitals(50.0, 100.0, 100.0, 100.0, VitalsHudWidget.ShieldType.MECH, false)
	assert_false(widget.is_recharging())


# ---------------------------------------------------------------------------
# ElementModeBadge tests
# ---------------------------------------------------------------------------


func test_badge_defaults_to_mech() -> void:
	var badge: ElementModeBadge = _make_badge()
	assert_eq(badge.get_element_text(), "MECH")
	assert_eq(badge.get_accent_color(), ElementModeBadge.MECH_COLOR)


func test_badge_photon_label_and_color() -> void:
	var badge: ElementModeBadge = _make_badge()
	badge.set_element_state(ElementModeBadge.DamageType.PHOTON, true)
	assert_eq(badge.get_element_text(), "PHOTON")
	assert_eq(badge.get_accent_color(), ElementModeBadge.PHOTON_COLOR)
	assert_eq(badge.get_hint_text(), "V / Hold R")


func test_badge_doppler_label_and_color() -> void:
	var badge: ElementModeBadge = _make_badge()
	badge.set_element_state(ElementModeBadge.DamageType.DOPPLER, false)
	assert_eq(badge.get_element_text(), "DOPPLER")
	assert_eq(badge.get_accent_color(), ElementModeBadge.DOPPLER_COLOR)


func test_badge_toggle_hint_visible_when_supported() -> void:
	var badge: ElementModeBadge = _make_badge()
	badge.set_element_state(ElementModeBadge.DamageType.MECH, true)
	var hint: HBoxContainer = (
		badge.get_node("ElementPanel/ElementHBox/HintContainer") as HBoxContainer
	)
	assert_not_null(hint)
	assert_true(hint.visible)


func test_badge_toggle_hint_hidden_when_unsupported() -> void:
	var badge: ElementModeBadge = _make_badge()
	badge.set_element_state(ElementModeBadge.DamageType.MECH, false)
	var hint: HBoxContainer = (
		badge.get_node("ElementPanel/ElementHBox/HintContainer") as HBoxContainer
	)
	assert_not_null(hint)
	assert_false(hint.visible)


func test_badge_custom_hint_text() -> void:
	var badge: ElementModeBadge = _make_badge()
	badge.set_element_state(ElementModeBadge.DamageType.DOPPLER, true, "Hold X")
	assert_eq(badge.get_hint_text(), "Hold X")


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


func _make_vitals_widget() -> VitalsHudWidget:
	var widget: VitalsHudWidget = VitalsHudWidget.new()
	add_child_autofree(widget)
	return widget


func _make_badge() -> ElementModeBadge:
	var badge: ElementModeBadge = ElementModeBadge.new()
	add_child_autofree(badge)
	return badge
