extends GutTest
## Validates procedural PCM streams and headless-safe CombatAudio pool dispatch.

const CUE_NAMES: Array[StringName] = [
	&"shot",
	&"shot_low_ammo",
	&"reload",
	&"hit_body",
	&"hit_crit",
	&"kill_confirm",
]


func test_all_procedural_streams_are_valid_mono_pcm16() -> void:
	var builders: Array[Callable] = [
		AudioSfx.build_magnum_shot,
		AudioSfx.build_reload_cue,
		AudioSfx.build_hit_body,
		AudioSfx.build_hit_crit,
		AudioSfx.build_kill_confirm,
	]
	for builder: Callable in builders:
		var stream: AudioStreamWAV = builder.call() as AudioStreamWAV
		assert_not_null(stream, "Builder should return an AudioStreamWAV")
		_assert_valid_pcm16_stream(stream)


func test_low_ammo_shot_contains_distinct_warning_tick() -> void:
	var standard_shot: AudioStreamWAV = AudioSfx.build_magnum_shot()
	var low_ammo_shot: AudioStreamWAV = AudioSfx.build_magnum_shot(true)
	_assert_valid_pcm16_stream(standard_shot)
	_assert_valid_pcm16_stream(low_ammo_shot)
	assert_ne(
		low_ammo_shot.data,
		standard_shot.data,
		"Low-ammo shot should layer the warning tick over the standard shot",
	)


func test_combat_audio_builds_master_bus_pool_and_caches_every_cue() -> void:
	var audio: CombatAudio = CombatAudio.new()
	add_child_autofree(audio)

	assert_eq(audio.get_pool_size(), CombatAudio.POOL_SIZE)
	var player_count: int = 0
	for child: Node in audio.get_children():
		if child is AudioStreamPlayer:
			var player: AudioStreamPlayer = child as AudioStreamPlayer
			assert_eq(player.bus, &"Master", "Pool players must route through Master bus")
			player_count += 1
	assert_eq(player_count, CombatAudio.POOL_SIZE)

	for cue_name: StringName in CUE_NAMES:
		var stream: AudioStreamWAV = audio.get_cached_stream(cue_name)
		assert_not_null(stream, "Missing cached stream for cue %s" % cue_name)
		_assert_valid_pcm16_stream(stream)
	assert_null(audio.get_cached_stream(&"missing_cue"))


func test_combat_audio_dispatches_cues_without_errors_headless() -> void:
	var audio: CombatAudio = CombatAudio.new()
	add_child_autofree(audio)

	audio.play_shot()
	audio.play_shot(true)
	audio.play_reload()
	audio.play_hit(false)
	audio.play_hit(true)
	audio.play_hit(true, true)
	assert_eq(audio.get_pool_size(), CombatAudio.POOL_SIZE)


func _assert_valid_pcm16_stream(stream: AudioStreamWAV) -> void:
	assert_not_null(stream, "Stream should exist")
	if stream == null:
		return
	assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, "Stream must be 16-bit PCM")
	assert_eq(stream.mix_rate, AudioSfx.SAMPLE_RATE, "Stream must use AudioSfx sample rate")
	assert_false(stream.stereo, "Stream must be mono")
	assert_gt(stream.data.size(), 0, "Stream data must not be empty")
	assert_eq(stream.data.size() % 2, 0, "PCM16 buffer must contain whole samples")
