extends GutTest
## Unit and invariant tests for GrenadeProjectile physics, splash damage, and
## the distinct Auto Rifle + Grenade audio cues (Issue 1.5b).

const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")

# ------------------------------------------------------------------ GrenadeProjectile


func test_falloff_damage_zero_outside_radius() -> void:
	assert_eq(GrenadeProjectile.compute_falloff_damage(100.0, 6.0, 5.5), 0.0)
	assert_eq(GrenadeProjectile.compute_falloff_damage(100.0, 5.51, 5.5), 0.0)
	assert_eq(GrenadeProjectile.compute_falloff_damage(100.0, 0.0, 0.0), 0.0)
	assert_eq(GrenadeProjectile.compute_falloff_damage(100.0, 1.0, -1.0), 0.0)


func test_falloff_damage_full_and_edge() -> void:
	var full: float = GrenadeProjectile.compute_falloff_damage(100.0, 0.0, 5.5)
	assert_eq(full, 100.0, "Damage at 0 m should be full")

	var edge: float = GrenadeProjectile.compute_falloff_damage(100.0, 5.5, 5.5)
	assert_true(edge >= 35.0, "Edge damage should be >= 35% of max")
	assert_lt(edge, 101.0)

	var mid: float = GrenadeProjectile.compute_falloff_damage(120.0, 2.75, 5.5)
	assert_gt(mid, edge, "Mid-range damage should be higher than edge")
	assert_lt(mid, 120.0)


func test_arc_gravity_pulls_projectile_down() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	grenade.launch(Vector3.ZERO, Vector3(10.0, 8.0, 0.0), 120.0, 5.5, 0.5)

	var initial_y: float = grenade.get_velocity().y
	grenade.step_projectile(0.1)
	assert_lt(grenade.get_velocity().y, initial_y, "Gravity should reduce upward velocity")


func test_fuse_expiry_detonates() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	watch_signals(grenade)
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0, 120.0, 5.5, 0.1)

	assert_false(grenade.is_detonated())
	grenade.step_projectile(0.12)
	assert_true(grenade.is_detonated(), "Fuse expiry should detonate the projectile")
	assert_signal_emitted(grenade, "detonated")


func test_single_detonation_invariant() -> void:
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	watch_signals(grenade)
	grenade.launch(Vector3.ZERO, Vector3.FORWARD * 10.0, 120.0, 5.5, 0.1)

	grenade.step_projectile(0.12)
	assert_eq(get_signal_emit_count(grenade, "detonated"), 1)

	# Second step should NOT emit again — flash advances instead.
	grenade.step_projectile(0.12)
	assert_eq(get_signal_emit_count(grenade, "detonated"), 1)


func test_splash_damage_hits_nearby_combat_target() -> void:
	var target: CombatTarget = _make_target()
	watch_signals(target)

	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	watch_signals(grenade)

	grenade.launch(Vector3.ZERO, Vector3.UP * 20.0, 120.0, 5.5, 0.1)

	# Detonate at the body hitbox aim point.
	var body_hitbox: HitboxZone = target.get_node("VisualRoot/BodyHitbox") as HitboxZone
	var det_center: Vector3 = body_hitbox.get_aim_point()
	grenade._detonate(det_center)

	assert_true(grenade.is_detonated())
	assert_signal_emitted(grenade, "detonated")
	var emit_args: Array = get_signal_parameters(grenade, "detonated")
	assert_eq(emit_args[0], det_center, "Signal should report impact center")
	var hits: Array = emit_args[1] as Array
	assert_true(hits.size() >= 1, "At least one body hit should register")
	var first_hit: Dictionary = hits[0]
	assert_eq(bool(first_hit["is_crit"]), false, "Body splash must not be a crit")
	assert_gt(float(first_hit["damage"]), 0.0)


func test_splash_damage_only_hits_body_not_head() -> void:
	var target: CombatTarget = _make_target()
	var grenade: GrenadeProjectile = GrenadeProjectile.new()
	add_child_autofree(grenade)
	watch_signals(grenade)

	var head_hitbox: HitboxZone = target.get_node("VisualRoot/HeadHitbox") as HitboxZone
	grenade.launch(Vector3.ZERO, Vector3.UP * 20.0, 10.0, 5.5, 0.1)
	grenade._detonate(head_hitbox.get_aim_point())

	var emit_args: Array = get_signal_parameters(grenade, "detonated")
	var hits: Array = emit_args[1] as Array
	# Even if detonated at head position, splash uses body-only hitboxes.
	for hit_dict: Dictionary in hits:
		assert_eq(bool(hit_dict["is_crit"]), false, "Splash must never produce crit hits")


# ------------------------------------------------------------------ AudioSfx


func test_auto_rifle_shot_is_valid_mono_pcm16() -> void:
	var stream: AudioStreamWAV = AudioSfx.build_auto_rifle_shot()
	_assert_valid_pcm16_stream(stream)


func test_auto_rifle_low_ammo_is_distinct() -> void:
	var standard: AudioStreamWAV = AudioSfx.build_auto_rifle_shot()
	var low: AudioStreamWAV = AudioSfx.build_auto_rifle_shot(true)
	_assert_valid_pcm16_stream(standard)
	_assert_valid_pcm16_stream(low)
	assert_ne(low.data, standard.data, "Low-ammo AR shot should differ from standard")


func test_grenade_audio_builders_are_valid_mono_pcm16() -> void:
	var builders: Array[Callable] = [
		AudioSfx.build_grenade_throw,
		AudioSfx.build_grenade_bounce,
		AudioSfx.build_grenade_explosion,
	]
	for builder: Callable in builders:
		var stream: AudioStreamWAV = builder.call() as AudioStreamWAV
		assert_not_null(stream, "%s should return AudioStreamWAV" % builder)
		_assert_valid_pcm16_stream(stream)


func test_grenade_audio_distinct_from_each_other() -> void:
	var throw_stream: AudioStreamWAV = AudioSfx.build_grenade_throw()
	var bounce_stream: AudioStreamWAV = AudioSfx.build_grenade_bounce()
	var explode_stream: AudioStreamWAV = AudioSfx.build_grenade_explosion()
	assert_ne(throw_stream.data, bounce_stream.data, "Throw and bounce should differ")
	assert_ne(throw_stream.data, explode_stream.data, "Throw and explosion should differ")
	assert_ne(bounce_stream.data, explode_stream.data, "Bounce and explosion should differ")


# ------------------------------------------------------------------ CombatAudio


func test_combat_audio_caches_all_new_cues() -> void:
	var audio: CombatAudio = CombatAudio.new()
	add_child_autofree(audio)

	var new_cues: Array[StringName] = [
		CombatAudio.CUE_AR_SHOT,
		CombatAudio.CUE_AR_SHOT_LOW_AMMO,
		CombatAudio.CUE_GRENADE_THROW,
		CombatAudio.CUE_GRENADE_BOUNCE,
		CombatAudio.CUE_GRENADE_EXPLOSION,
	]
	for cue_name: StringName in new_cues:
		var stream: AudioStreamWAV = audio.get_cached_stream(cue_name)
		assert_not_null(stream, "Missing cached stream for cue %s" % cue_name)
		_assert_valid_pcm16_stream(stream)


func test_combat_audio_dispatches_new_cues_headless() -> void:
	var audio: CombatAudio = CombatAudio.new()
	add_child_autofree(audio)

	audio.play_auto_rifle_shot()
	audio.play_auto_rifle_shot(true)
	audio.play_grenade_throw()
	audio.play_grenade_bounce()
	audio.play_grenade_explosion()
	assert_eq(audio.get_pool_size(), CombatAudio.POOL_SIZE)

	# Existing cues should still work.
	audio.play_shot()
	audio.play_shot(true)
	audio.play_reload()
	audio.play_hit(false)
	audio.play_hit(true, true)


# ------------------------------------------------------------------ Helpers


func _make_target() -> CombatTarget:
	var target: CombatTarget = TARGET_SCENE.instantiate() as CombatTarget
	add_child_autofree(target)
	target.set_process(false)
	return target


func _assert_valid_pcm16_stream(stream: AudioStreamWAV) -> void:
	assert_not_null(stream, "Stream should exist")
	if stream == null:
		return
	assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, "Stream must be 16-bit PCM")
	assert_eq(stream.mix_rate, AudioSfx.SAMPLE_RATE, "Stream must use AudioSfx sample rate")
	assert_false(stream.stereo, "Stream must be mono")
	assert_gt(stream.data.size(), 0, "Stream data must not be empty")
	assert_eq(stream.data.size() % 2, 0, "PCM16 buffer must contain whole samples")
