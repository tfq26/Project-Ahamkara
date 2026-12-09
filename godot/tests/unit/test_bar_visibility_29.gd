extends GutTest
## Issue #29: bar billboard anchoring + target/damage-gated visibility.

const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")
const EPSILON: float = 0.001


func _make_shielded_target(shield_type: int, shield_max: float) -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	target.has_shield = true
	target.shield_type = shield_type
	target.max_shield = shield_max
	add_child_autofree(target)
	target.set_process(false)
	return target


func _shell(target: CombatTarget) -> ShieldShellVisual:
	return target.get_node("ShieldShellVisual") as ShieldShellVisual


func _bar_quad(shell: ShieldShellVisual, quad_name: String) -> MeshInstance3D:
	return shell.get_node("BarRoot/" + quad_name) as MeshInstance3D


func test_bar_quads_are_corner_anchored_for_angle_stable_drain() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.PHOTON, 60.0)
	var shell: ShieldShellVisual = _shell(target)
	var fill: MeshInstance3D = _bar_quad(shell, "ShieldBarFill")
	assert_almost_eq(fill.mesh.get_aabb().position.x, 0.0, EPSILON, "Left edge pinned at origin")

	# Drain: only the mesh shrinks; the pinned edge must NOT move.
	var pin_x: float = fill.position.x
	shell.update_ratios(1.0, 1.0)
	shell.update_ratios(0.5, 1.0)
	assert_almost_eq(fill.position.x, pin_x, EPSILON)
	assert_almost_eq(fill.mesh.get_aabb().size.x, ShieldShellVisual.BAR_WIDTH * 0.5, EPSILON)


func test_bars_hidden_by_default_and_on_death() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.PHOTON, 60.0)
	var shell: ShieldShellVisual = _shell(target)
	target.step_target(0.05)
	assert_false(shell.is_bar_visible(), "Untargeted, undamaged target shows no bars")

	# Damage shows the bar...
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	body.take_hit(20.0, Vector3.ZERO, DamageType.Type.PHOTON)
	target.step_target(0.05)
	assert_true(shell.is_bar_visible(), "Recent damage shows the bars")

	# ...but a kill must hide them fully (regression: lingering bar shadow).
	# Shields do not bleed through: break the shield, then land the kill on flesh.
	body.take_hit(500.0, Vector3.ZERO, DamageType.Type.PHOTON)
	body.take_hit(500.0, Vector3.ZERO, DamageType.Type.PHOTON)
	assert_false(target.is_alive())
	target.step_target(0.05)
	assert_false(shell.is_bar_visible(), "Dead target must not show bars")


func test_targeted_dwell_delay_then_visible() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.MECH, 60.0)
	var shell: ShieldShellVisual = _shell(target)
	target.set_targeted(true)
	target.step_target(0.25)
	assert_false(shell.is_bar_visible(), "0.5s dwell: still inside the delay window")
	target.step_target(0.3)
	assert_true(shell.is_bar_visible(), "Continuous targeting past 0.5s shows the bars")

	# Losing the target hides them again and resets the dwell timer.
	target.set_targeted(false)
	target.step_target(0.05)
	assert_false(shell.is_bar_visible())
	target.set_targeted(true)
	target.step_target(0.25)
	assert_false(shell.is_bar_visible(), "Dwell timer must reset after re-targeting")


func test_damage_linger_expires() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.DOPPLER, 200.0)
	var shell: ShieldShellVisual = _shell(target)
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	body.take_hit(10.0, Vector3.ZERO, DamageType.Type.DOPPLER)
	target.step_target(0.05)
	assert_true(shell.is_bar_visible())
	target.step_target(2.5)
	assert_false(shell.is_bar_visible(), "Damage linger (2s) must expire")


func test_respawn_restores_bar_rules() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.PHOTON, 60.0)
	var shell: ShieldShellVisual = _shell(target)
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	body.take_hit(500.0, Vector3.ZERO, DamageType.Type.PHOTON)
	body.take_hit(500.0, Vector3.ZERO, DamageType.Type.PHOTON)
	target.step_target(0.05)
	assert_false(shell.is_bar_visible())

	target.step_target(2.0)
	assert_true(target.is_alive())
	target.set_targeted(true)
	target.step_target(0.6)
	assert_true(shell.is_bar_visible(), "Respawned target shows bars again under targeting")


func test_hitbox_zone_exposes_target() -> void:
	var target: CombatTarget = _make_shielded_target(DamageType.Type.MECH, 60.0)
	var body: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	assert_eq(body.get_target(), target)
