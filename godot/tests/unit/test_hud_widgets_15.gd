extends GutTest
## Unit and invariant tests for DynamicReticle and AbilityHudWidget (Issue #14 / 1.5c).

# ---------------------------------------------------------------------------
# DynamicReticle tests
# ---------------------------------------------------------------------------


func test_reticle_defaults_to_precision_style() -> void:
	var reticle: DynamicReticle = _make_reticle()
	assert_eq(
		reticle.get_weapon_style(),
		DynamicReticle.WeaponStyle.STYLE_PRECISION,
		"Default weapon style should be STYLE_PRECISION",
	)
	assert_eq(reticle.get_current_gap(), DynamicReticle.BASE_RADIUS_PRECISION)
	assert_false(reticle.is_target_hovered())
	reticle.free()


func test_switch_to_carbine_changes_base_radius() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.set_weapon_style(DynamicReticle.WeaponStyle.STYLE_CARBINE)
	assert_eq(reticle.get_weapon_style(), DynamicReticle.WeaponStyle.STYLE_CARBINE)
	assert_eq(reticle.get_current_gap(), DynamicReticle.BASE_RADIUS_CARBINE)
	reticle.free()


func test_firing_bloom_expands_and_decays() -> void:
	var reticle: DynamicReticle = _make_reticle()
	var initial_gap: float = reticle.get_current_gap()
	assert_eq(initial_gap, DynamicReticle.BASE_RADIUS_PRECISION)

	reticle.add_bloom(10.0)
	reticle.step_reticle(0.016)  # Smoothing step to propagate bloom into current_spread
	assert_gt(reticle.get_current_gap(), initial_gap, "Gap should expand after firing bloom")

	# Step several frames to decay bloom
	for _i: int in range(60):
		reticle.step_reticle(0.016)

	# After decay, gap should return close to base radius
	assert_almost_eq(
		reticle.get_current_gap(),
		DynamicReticle.BASE_RADIUS_PRECISION,
		0.5,
		"Gap should decay back to base radius after sufficient time",
	)
	reticle.free()


func test_bloom_clamped_to_max() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.add_bloom(DynamicReticle.MAX_BLOOM_PIXELS * 2.0)
	reticle.step_reticle(0.016)

	var max_gap_allowed: float = (
		DynamicReticle.BASE_RADIUS_PRECISION + DynamicReticle.MAX_BLOOM_PIXELS
	)
	var current_gap: float = reticle.get_current_gap()
	assert_lt(current_gap, max_gap_allowed + 0.1, "Bloom should be clamped to MAX_BLOOM_PIXELS")
	reticle.free()


func test_movement_spread_adds_to_gap() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.set_movement_spread(8.0)
	reticle.step_reticle(0.2)  # Let it smooth

	var current_gap: float = reticle.get_current_gap()
	assert_gt(
		current_gap,
		DynamicReticle.BASE_RADIUS_PRECISION + 1.0,
		"Movement spread should increase gap beyond base radius"
	)
	assert_lt(
		current_gap,
		DynamicReticle.BASE_RADIUS_PRECISION + 10.0,
		"Movement spread should be bounded"
	)
	reticle.free()


func test_target_hovered_switches_color_to_hostile_red() -> void:
	var reticle: DynamicReticle = _make_reticle()
	assert_false(reticle.is_target_hovered())

	var nominal: Color = reticle.get_current_color()
	assert_eq(nominal, DynamicReticle.NOMINAL_COLOR, "Default color should be NOMINAL_COLOR")

	reticle.set_target_hovered(true)
	assert_true(reticle.is_target_hovered())
	assert_eq(
		reticle.get_current_color(),
		DynamicReticle.TARGET_HOSTILE_COLOR,
		"Halo-style red reticle when aimed at enemy"
	)

	reticle.set_target_hovered(false)
	assert_eq(reticle.get_current_color(), DynamicReticle.NOMINAL_COLOR)
	reticle.free()


func test_ads_blend_fades_alpha_to_zero() -> void:
	var reticle: DynamicReticle = _make_reticle()
	assert_almost_eq(reticle.get_effective_alpha(), 1.0, 0.001)

	reticle.set_ads_blend(0.5)
	assert_almost_eq(reticle.get_effective_alpha(), 0.5, 0.001)

	reticle.set_ads_blend(1.0)
	assert_almost_eq(reticle.get_effective_alpha(), 0.0, 0.001)

	reticle.set_ads_blend(0.0)
	assert_almost_eq(reticle.get_effective_alpha(), 1.0, 0.001)
	reticle.free()


func test_sprint_dims_alpha() -> void:
	var reticle: DynamicReticle = _make_reticle()
	assert_almost_eq(reticle.get_effective_alpha(), 1.0, 0.001)

	reticle.set_sprinting(true)
	assert_almost_eq(
		reticle.get_effective_alpha(),
		DynamicReticle.SPRINT_OR_RELOAD_ALPHA,
		0.001,
		"Sprint should dim reticle alpha",
	)

	reticle.set_sprinting(false)
	assert_almost_eq(reticle.get_effective_alpha(), 1.0, 0.001)
	reticle.free()


func test_reload_dims_alpha() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.set_reloading(true)
	assert_almost_eq(
		reticle.get_effective_alpha(),
		DynamicReticle.SPRINT_OR_RELOAD_ALPHA,
		0.001,
		"Reload should dim reticle alpha",
	)
	reticle.free()


func test_ads_overrides_sprint_alpha() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.set_sprinting(true)
	reticle.set_ads_blend(1.0)
	assert_almost_eq(
		reticle.get_effective_alpha(),
		0.0,
		0.001,
		"ADS should drive alpha to zero even while sprinting",
	)
	reticle.free()


func test_zero_delta_in_step_reticle_is_noop() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.add_bloom(20.0)
	var gap_after_bloom: float = reticle.get_current_gap()
	reticle.step_reticle(0.0)
	assert_eq(reticle.get_current_gap(), gap_after_bloom, "Zero delta should not change state")
	reticle.free()


func test_set_weapon_style_preserves_current_bloom() -> void:
	var reticle: DynamicReticle = _make_reticle()
	reticle.add_bloom(5.0)
	var gap_before_switch: float = reticle.get_current_gap()

	reticle.set_weapon_style(DynamicReticle.WeaponStyle.STYLE_CARBINE)
	var gap_after_switch: float = reticle.get_current_gap()

	# The gap should change by the base radius delta, preserving the bloom spread
	var expected_delta: float = (
		DynamicReticle.BASE_RADIUS_CARBINE - DynamicReticle.BASE_RADIUS_PRECISION
	)
	assert_almost_eq(
		gap_after_switch - gap_before_switch,
		expected_delta,
		0.01,
		"Style switch should preserve bloom spread, only shifting base radius",
	)
	reticle.free()


# ---------------------------------------------------------------------------
# AbilityHudWidget tests
# ---------------------------------------------------------------------------


func test_ability_widget_displays_ready_state() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("FRAG", "G / LB", 0.0, 10.0)

	assert_eq(widget.get_status_text(), "READY")
	assert_almost_eq(widget.get_fill_ratio(), 1.0, 0.001)
	assert_true(widget.is_ready_visual(), "Zero cooldown should show ready state")
	assert_eq(widget.get_title_text(), "[G / LB]  FRAG")


func test_ability_widget_displays_cooldown_state() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("FRAG", "G / LB", 4.0, 8.0)

	assert_eq(widget.get_status_text(), "4.0s")
	assert_almost_eq(widget.get_fill_ratio(), 0.5, 0.001)
	assert_false(widget.is_ready_visual(), "Positive cooldown should not show ready")


func test_ability_widget_fill_bar_at_zero_for_full_cooldown() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("FRAG", "G / LB", 10.0, 10.0)

	assert_eq(widget.get_status_text(), "10.0s")
	assert_almost_eq(widget.get_fill_ratio(), 0.0, 0.001)
	assert_false(widget.is_ready_visual())


func test_ability_widget_cooldown_defaults_to_ready() -> void:
	var widget: AbilityHudWidget = _make_widget()
	# No call to set_ability_state — should default to ready
	assert_eq(widget.get_status_text(), "READY")
	assert_almost_eq(widget.get_fill_ratio(), 1.0, 0.001)
	assert_true(widget.is_ready_visual())


func test_ability_widget_zero_total_cooldown_falls_back_to_ready() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("SPRINT", "Shift", 0.0, 0.0)

	assert_eq(widget.get_status_text(), "READY")
	assert_almost_eq(widget.get_fill_ratio(), 1.0, 0.001)
	assert_true(widget.is_ready_visual())


func test_ability_widget_negative_cooldown_treated_as_ready() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("FRAG", "G / LB", -1.0, 10.0)

	assert_eq(widget.get_status_text(), "READY")
	assert_almost_eq(widget.get_fill_ratio(), 1.0, 0.001)
	assert_true(widget.is_ready_visual())


func test_ability_widget_fractional_cooldown_format() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("FRAG", "G / LB", 3.7, 10.0)

	assert_eq(widget.get_status_text(), "3.7s")
	assert_almost_eq(widget.get_fill_ratio(), 0.63, 0.01)
	assert_false(widget.is_ready_visual())


func test_ability_widget_different_display_names() -> void:
	var widget: AbilityHudWidget = _make_widget()
	widget.set_ability_state("SHIELD", "Q / RB", 2.0, 5.0)

	assert_eq(widget.get_title_text(), "[Q / RB]  SHIELD")
	assert_almost_eq(widget.get_fill_ratio(), 0.6, 0.001)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


func _make_reticle() -> DynamicReticle:
	var reticle: DynamicReticle = DynamicReticle.new()
	reticle.set_process(false)
	return reticle


func _make_widget() -> AbilityHudWidget:
	var widget: AbilityHudWidget = AbilityHudWidget.new()
	add_child_autofree(widget)
	return widget
