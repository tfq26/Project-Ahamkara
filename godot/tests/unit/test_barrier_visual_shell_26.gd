extends GutTest
## Issue #26: BarrierVisualShell — steel frame, element-tinted glass, staged
## cracks, deploy rise mirroring the collision shape, no health bar.

const BARRIER_MECH: BarrierData = preload("res://data/abilities/barrier_mech.tres")
const BARRIER_PHOTON: BarrierData = preload("res://data/abilities/barrier_photon.tres")
const BARRIER_DOPPLER: BarrierData = preload("res://data/abilities/barrier_doppler.tres")

const EPSILON: float = 0.001


func test_shell_exists_after_configure() -> void:
	var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
	var shell: BarrierVisualShell = (
		barrier.get_node_or_null("BarrierVisualShell") as BarrierVisualShell
	)
	assert_not_null(shell, "Barrier must build a visual shell on configure")
	assert_true(shell.is_shell_visible())
	assert_almost_eq(shell.get_glass_material_alpha(), BarrierVisualShell.GLASS_ALPHA_FULL, EPSILON)


func test_glass_tint_matches_each_element() -> void:
	var cases: Array = [
		[BARRIER_MECH, DamageType.Type.MECH],
		[BARRIER_PHOTON, DamageType.Type.PHOTON],
		[BARRIER_DOPPLER, DamageType.Type.DOPPLER],
	]
	for entry: Array in cases:
		var barrier: DeployableBarrier = _make_barrier(entry[0] as BarrierData)
		var shell: BarrierVisualShell = _get_shell(barrier)
		var expected: Color = DamageType.color_for(entry[1] as int)
		var actual: Color = shell.get_glass_color()
		assert_almost_eq(actual.r, expected.r, EPSILON)
		assert_almost_eq(actual.g, expected.g, EPSILON)
		assert_almost_eq(actual.b, expected.b, EPSILON)


func test_deploy_progress_drives_shell_rise() -> void:
	var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
	var shell: BarrierVisualShell = _get_shell(barrier)
	assert_almost_eq(
		shell.scale.y,
		DeployableBarrier.DEPLOY_START_SCALE_Y,
		EPSILON,
		"Shell must start at the rise animation's start scale"
	)

	# Mech deploys over 1.0s: half a step puts progress at 0.5.
	barrier.step_barrier(0.5)
	assert_almost_eq(
		shell.scale.y,
		lerpf(DeployableBarrier.DEPLOY_START_SCALE_Y, 1.0, 0.5),
		EPSILON,
		"Shell rise must mirror the collision-shape deploy lerp"
	)

	barrier.step_barrier(1.0)
	assert_almost_eq(shell.scale.y, 1.0, EPSILON)


func test_cracks_appear_at_health_thresholds() -> void:
	var barrier: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
	var shell: BarrierVisualShell = _get_shell(barrier)
	barrier.step_barrier(1.0)

	assert_eq(shell.get_visible_crack_count(), 0, "Full-health barrier has no cracks")

	# Photon barrier: 160 HP. Doppler mismatch hits at 0.8x.
	barrier.take_damage(100.0, DamageType.Type.DOPPLER)  # -80 -> ratio 0.5
	assert_eq(shell.get_visible_crack_count(), 1, "Below 75% health: one crack")

	barrier.take_damage(30.0, DamageType.Type.DOPPLER)  # -24 -> ratio 0.35
	assert_eq(shell.get_visible_crack_count(), 2, "Below 50% health: two cracks")
	assert_lt(
		shell.get_glass_material_alpha(),
		BarrierVisualShell.GLASS_ALPHA_FULL,
		"Glass must dim as the barrier breaks"
	)

	barrier.take_damage(30.0, DamageType.Type.DOPPLER)  # -24 -> ratio 0.2
	assert_eq(shell.get_visible_crack_count(), 3, "Below 25% health: three cracks")


func test_destroy_hides_shell() -> void:
	var barrier: DeployableBarrier = _make_barrier(BARRIER_PHOTON)
	var shell: BarrierVisualShell = _get_shell(barrier)
	barrier.step_barrier(1.0)

	barrier.take_damage(500.0, DamageType.Type.DOPPLER)
	assert_true(barrier.is_destroyed())
	assert_false(shell.is_shell_visible(), "Destroyed barrier must hide its visual shell")


func test_shell_has_no_health_bar() -> void:
	var barrier: DeployableBarrier = _make_barrier(BARRIER_MECH)
	var shell: BarrierVisualShell = _get_shell(barrier)
	for child: Node in shell.get_children():
		assert_false(child is Control, "Barrier readability must come from cracks, not a bar")
		assert_false("bar" in child.name.to_lower(), "Barrier must not carry an HP bar node")


func _make_barrier(p_data: BarrierData) -> DeployableBarrier:
	var barrier: DeployableBarrier = DeployableBarrier.new()
	barrier.configure(p_data, TeamId.Team.GOVERNMENT)
	add_child_autofree(barrier)
	return barrier


func _get_shell(barrier: DeployableBarrier) -> BarrierVisualShell:
	return barrier.get_node("BarrierVisualShell") as BarrierVisualShell
