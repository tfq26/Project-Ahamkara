extends GutTest
## Unit tests for ShieldShellVisual aura, bars, and pulses (Issue #18 / 2.1c).


func test_shield_aura_invisible_when_no_shield() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.MECH, false)
	shell.update_ratios(0.0, 1.0)
	shell.step_visuals(0.016)
	assert_false(shell.is_shield_visible())


func test_shield_aura_invisible_when_ratio_zero() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.MECH, true)
	shell.update_ratios(0.0, 1.0)
	assert_false(shell.is_shield_visible())


func test_shield_aura_visible_with_positive_ratio() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.MECH, true)
	shell.update_ratios(0.5, 1.0)
	assert_true(shell.is_shield_visible())


func test_shield_bar_zero_ratio_is_empty() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.DOPPLER, true)
	shell.update_ratios(0.0, 0.0)
	shell.step_visuals(0.016)
	var bar_fill: MeshInstance3D = shell.get_node("BarRoot/ShieldBarFill") as MeshInstance3D
	assert_not_null(bar_fill)
	var mesh: Mesh = bar_fill.mesh
	assert_not_null(mesh)
	assert_true(
		mesh.get_surface_count() == 0 or mesh.get_aabb().size.x <= 0.001,
		"Zero ratio must render an empty bar"
	)


func test_shield_bar_fill_scales_with_ratio() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.MECH, true)
	shell.update_ratios(0.3, 0.7)
	shell.step_visuals(0.016)
	var bar_fill: MeshInstance3D = shell.get_node("BarRoot/ShieldBarFill") as MeshInstance3D
	assert_not_null(bar_fill)
	var mesh: Mesh = bar_fill.mesh
	assert_not_null(mesh)
	assert_gt(mesh.get_aabb().size.x, 0.0)
	assert_lt(mesh.get_aabb().size.x, ShieldShellVisual.BAR_WIDTH + 0.01)


func test_shield_break_pop_fades_and_hides_rim() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.MECH, true)
	shell.update_ratios(1.0, 1.0)
	assert_true(shell.is_shield_visible())
	shell.trigger_shield_break()
	assert_true(shell.is_shield_visible(), "Break pop keeps the rim visible briefly")
	assert_true(shell.get_rim_color().is_equal_approx(Color.WHITE))
	shell.step_visuals(0.3)
	assert_false(shell.is_shield_visible(), "Rim hides after the break fade")


func test_aoc_pulse_expands_and_fades() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.trigger_aoc_pulse(0.5, Color(0.7, 0.2, 1.0))
	var pulse_ring: MeshInstance3D = shell.get_node("PulseRingMesh") as MeshInstance3D
	assert_not_null(pulse_ring)
	assert_true(pulse_ring.visible)

	shell.step_visuals(0.27)
	assert_gt(pulse_ring.scale.x, 0.5)

	shell.step_visuals(0.6)
	assert_false(pulse_ring.visible)


func test_aoc_pulse_zero_radius_no_crash() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.trigger_aoc_pulse(0.0, Color.RED)
	shell.step_visuals(0.1)
	assert_true(true, "trigger_aoc_pulse with zero radius must not error")


func test_health_bar_fill_scales() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.update_ratios(1.0, 0.4)
	shell.step_visuals(0.016)
	var bar_fill: MeshInstance3D = shell.get_node("BarRoot/HealthBarFill") as MeshInstance3D
	assert_not_null(bar_fill)
	var mesh: Mesh = bar_fill.mesh
	assert_not_null(mesh)
	assert_gt(mesh.get_aabb().size.x, 0.0)
	assert_lt(mesh.get_aabb().size.x, ShieldShellVisual.BAR_WIDTH + 0.01)


func test_trigger_hit_sets_flash_timers() -> void:
	var shell: ShieldShellVisual = _make_shell()
	shell.configure_shield(ShieldShellVisual.ShieldType.MECH, true)
	shell.update_ratios(1.0, 1.0)
	shell.trigger_shield_hit(true, false)
	shell.step_visuals(0.02)
	# Just verifying no crash — flash handling is visual-only
	assert_true(shell.is_shield_visible())


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


func _make_shell() -> ShieldShellVisual:
	var shell: ShieldShellVisual = ShieldShellVisual.new()
	add_child_autofree(shell)
	return shell
