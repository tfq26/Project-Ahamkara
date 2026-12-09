extends GutTest
## Unit tests for GrenadeProjectile compute_radial_damage, compute_self_damage,
## and self_damage_triggered signal (Issue #18 / 2.1c).


func test_radial_damage_full_at_center() -> void:
	var damage: float = GrenadeProjectile.compute_radial_damage(0.0, 5.5, 100.0)
	assert_eq(damage, 100.0)


func test_radial_damage_zero_outside_radius() -> void:
	assert_eq(GrenadeProjectile.compute_radial_damage(6.0, 5.5, 100.0), 0.0)
	assert_eq(GrenadeProjectile.compute_radial_damage(5.51, 5.5, 100.0), 0.0)


func test_radial_damage_edge_uses_min_falloff() -> void:
	var edge: float = GrenadeProjectile.compute_radial_damage(5.5, 5.5, 100.0)
	assert_true(edge >= 35.0)
	assert_lt(edge, 100.0)


func test_radial_damage_mid_range_falls_off_linearly() -> void:
	var mid: float = GrenadeProjectile.compute_radial_damage(2.75, 5.5, 100.0)
	var edge: float = GrenadeProjectile.compute_radial_damage(5.5, 5.5, 100.0)
	assert_gt(mid, edge)
	assert_lt(mid, 100.0)


func test_radial_damage_zero_blast_radius() -> void:
	assert_eq(GrenadeProjectile.compute_radial_damage(0.0, 0.0, 100.0), 0.0)
	assert_eq(GrenadeProjectile.compute_radial_damage(1.0, -1.0, 100.0), 0.0)


func test_radial_damage_scale_factor() -> void:
	var full: float = GrenadeProjectile.compute_radial_damage(0.0, 5.5, 100.0, 0.5)
	assert_almost_eq(full, 50.0, 0.01)
	var zero_scale: float = GrenadeProjectile.compute_radial_damage(0.0, 5.5, 100.0, 0.0)
	assert_eq(zero_scale, 0.0)


func test_radial_damage_matches_falloff_with_scale_one() -> void:
	var distance: float = 3.0
	var radial: float = GrenadeProjectile.compute_radial_damage(distance, 5.5, 100.0, 1.0)
	var falloff: float = GrenadeProjectile.compute_falloff_damage(100.0, distance, 5.5)
	assert_almost_eq(radial, falloff, 0.001)


func test_radial_damage_scale_above_one() -> void:
	var damage: float = GrenadeProjectile.compute_radial_damage(0.0, 5.5, 100.0, 2.0)
	assert_almost_eq(damage, 200.0, 0.01)


func test_self_damage_returns_zero_when_disabled() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0)
	var sd: float = grenade.compute_self_damage(Vector3(2.0, 0.0, 0.0))
	assert_eq(sd, 0.0)


func test_self_damage_returns_zero_with_zero_scale() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	var cfg: Dictionary = {
		"allows_self_damage": true,
		"self_damage_scale": 0.0,
	}
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0, 120.0, 5.5, 1.25, 0.45, 1, true, [], cfg)
	var sd: float = grenade.compute_self_damage(Vector3.ZERO)
	assert_eq(sd, 0.0)


func test_self_damage_at_center_is_scaled_full() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	var cfg: Dictionary = {
		"allows_self_damage": true,
		"self_damage_scale": 0.5,
	}
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0, 120.0, 5.5, 1.25, 0.45, 1, true, [], cfg)
	var sd: float = grenade.compute_self_damage(Vector3.ZERO)
	assert_almost_eq(sd, 60.0, 0.01)


func test_self_damage_scales_with_distance() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	var cfg: Dictionary = {
		"allows_self_damage": true,
		"self_damage_scale": 0.8,
	}
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0, 100.0, 5.5, 1.25, 0.45, 1, true, [], cfg)
	var near: float = grenade.compute_self_damage(Vector3.ZERO)
	var far: float = grenade.compute_self_damage(Vector3(5.0, 0.0, 0.0))
	assert_gt(near, far)


func test_self_damage_zero_outside_blast_radius() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	var cfg: Dictionary = {
		"allows_self_damage": true,
		"self_damage_scale": 1.0,
	}
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0, 100.0, 3.0, 1.25, 0.45, 1, true, [], cfg)
	var sd: float = grenade.compute_self_damage(Vector3(6.0, 0.0, 0.0))
	assert_eq(sd, 0.0)


func test_self_damage_signal_emitted_on_detonation() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	watch_signals(grenade)

	var provider: Callable = func() -> Vector3: return Vector3(1.0, 0.0, 0.0)
	var cfg: Dictionary = {
		"allows_self_damage": true,
		"self_damage_scale": 0.5,
		"damage_type": 1,
		"self_position_provider": provider,
	}
	grenade.launch(Vector3.ZERO, Vector3.UP * 20.0, 120.0, 5.5, 0.1, 0.45, 1, true, [], cfg)

	grenade.step_projectile(0.12)
	assert_signal_emitted(grenade, "self_damage_triggered")
	var emit_args: Array = get_signal_parameters(grenade, "self_damage_triggered")
	assert_gt(float(emit_args[0]), 0.0)
	assert_eq(int(emit_args[1]), 1)


func test_self_damage_signal_not_emitted_when_disabled() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	watch_signals(grenade)

	var provider: Callable = func() -> Vector3: return Vector3.ZERO
	var cfg: Dictionary = {
		"allows_self_damage": false,
		"self_damage_scale": 1.0,
		"damage_type": 0,
		"self_position_provider": provider,
	}
	grenade.launch(Vector3.ZERO, Vector3.UP * 20.0, 120.0, 5.5, 0.1, 0.45, 1, true, [], cfg)

	grenade.step_projectile(0.12)
	assert_eq(get_signal_emit_count(grenade, "self_damage_triggered"), 0)
