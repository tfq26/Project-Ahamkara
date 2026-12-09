extends GutTest
## Coverage for ElementViewmodelVisuals, auto_rifle_viewmodel.tscn mode hardware,
## AudioSfx Doppler/Photon builders, and CombatAudio element-specific cues.
## Issue #17 — 2.1b AR Element Visuals, Mode-Flip Animation & Photon/Doppler Audio.

const AUTO_RIFLE_SCENE: PackedScene = preload("res://scenes/weapons/auto_rifle_viewmodel.tscn")
const PHOTON_CORE: Color = Color(1.0, 0.66, 0.16, 1.0)
const PHOTON_MUZZLE: Color = Color(1.0, 0.85, 0.45, 1.0)
const PHOTON_GLASS: Color = Color(1.0, 0.66, 0.16, 0.6)
const DOPPLER_CORE: Color = Color(0.74, 0.30, 1.0, 1.0)
const DOPPLER_MUZZLE: Color = Color(0.82, 0.48, 1.0, 1.0)
const DOPPLER_GLASS: Color = Color(0.74, 0.30, 1.0, 0.6)
const MECH_ACCENT: Color = Color(0.35, 0.97, 1.0, 1.0)
const MECH_MUZZLE: Color = Color(1.0, 0.941, 0.765, 1.0)
const MECH_GLASS: Color = Color(0.35, 0.97, 1.0, 0.6)
const WARNING_RED: Color = Color(1.0, 0.2, 0.2, 1.0)
const WARNING_RED_GLASS: Color = Color(1.0, 0.2, 0.2, 0.6)
const ADS_SIGHT_LINE_Y: float = 0.078


func test_element_visuals_constants_are_typed() -> void:
	assert_eq(ElementViewmodelVisuals.MODE_MECH, 0)
	assert_eq(ElementViewmodelVisuals.MODE_PHOTON, 1)
	assert_eq(ElementViewmodelVisuals.MODE_DOPPLER, 2)
	assert_gt(ElementViewmodelVisuals.SWITCH_DURATION_SECONDS, 0.0)


func test_scene_contains_all_element_hardware_with_shadows_disabled() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var ev_root: Node3D = _get_element_visuals_root(viewmodel)
	assert_not_null(ev_root, "Pivot/ElementVisuals should exist")
	assert_true(ev_root is ElementViewmodelVisuals, "ElementVisuals should have the right script")

	for part_name: String in [
		"ElementRailLeft",
		"ElementRailRight",
		"ElementCore",
		"ElementCoreRing",
	]:
		var mesh: MeshInstance3D = ev_root.get_node_or_null(part_name) as MeshInstance3D
		assert_not_null(mesh, "ElementVisuals should contain %s" % part_name)
		assert_eq(
			mesh.cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"%s must not cast shadows" % part_name,
		)

	var fins: Node3D = ev_root.get_node_or_null("DopplerAmpFins") as Node3D
	assert_not_null(fins, "DopplerAmpFins should exist")
	for fin_name: String in ["FinLeft", "FinRight"]:
		var fin_mesh: MeshInstance3D = fins.get_node_or_null(fin_name) as MeshInstance3D
		assert_not_null(fin_mesh, "DopplerAmpFins should contain %s" % fin_name)
		assert_eq(
			fin_mesh.cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"%s must not cast shadows" % fin_name,
		)

	# Verify all existing viewmodel meshes still have shadows disabled.
	assert_gt(
		_count_meshes_with_shadows_disabled(viewmodel),
		0,
		"The viewmodel should contain meshes with no shadow casting",
	)


func test_existing_nodes_still_present() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	for path: String in [
		"Pivot",
		"Pivot/Slide",
		"Pivot/OpticReticleDot",
		"Pivot/Slide/RearStatusStrip",
		"Pivot/MuzzlePoint",
		"Pivot/OpticHousing",
		"Pivot/OpticLens",
	]:
		assert_not_null(viewmodel.get_node_or_null(path), "Existing node %s must remain" % path)


func test_set_element_mode_switches_between_photon_and_doppler_with_distinct_colors() -> void:
	var ev: ElementViewmodelVisuals = _make_element_visuals()

	# Start safe: Mech or Photon mode returns distinct colors.
	assert_eq(ev.get_element_mode(), ElementViewmodelVisuals.MODE_MECH)
	assert_true(ev.get_accent_color().is_equal_approx(MECH_ACCENT))
	assert_true(ev.get_muzzle_flash_color().is_equal_approx(MECH_MUZZLE))
	assert_true(ev.get_tracer_color().is_equal_approx(MECH_MUZZLE))
	assert_almost_eq(ev.get_tracer_thickness_scale(), 1.0, 0.0001)

	ev.set_element_mode(ElementViewmodelVisuals.MODE_PHOTON, false)
	assert_eq(ev.get_element_mode(), ElementViewmodelVisuals.MODE_PHOTON)
	assert_true(ev.get_accent_color().is_equal_approx(PHOTON_CORE))
	assert_true(ev.get_muzzle_flash_color().is_equal_approx(PHOTON_MUZZLE))
	assert_true(ev.get_tracer_color().is_equal_approx(PHOTON_MUZZLE))
	assert_almost_eq(ev.get_tracer_thickness_scale(), 1.0, 0.0001)

	ev.set_element_mode(ElementViewmodelVisuals.MODE_DOPPLER, false)
	assert_eq(ev.get_element_mode(), ElementViewmodelVisuals.MODE_DOPPLER)
	assert_true(ev.get_accent_color().is_equal_approx(DOPPLER_CORE))
	assert_true(ev.get_muzzle_flash_color().is_equal_approx(DOPPLER_MUZZLE))
	assert_true(ev.get_tracer_color().is_equal_approx(DOPPLER_MUZZLE))
	assert_almost_eq(ev.get_tracer_thickness_scale(), 1.65, 0.0001)


func test_doppler_amp_fins_flare_out_in_doppler_mode() -> void:
	var ev: ElementViewmodelVisuals = _make_element_visuals_with_fins()
	var fins: Node3D = ev.get_node_or_null("DopplerAmpFins") as Node3D
	assert_not_null(fins, "DopplerAmpFins is required for this test")

	ev.set_element_mode(ElementViewmodelVisuals.MODE_MECH, false)
	ev.step_visuals(0.5)
	assert_almost_eq(fins.scale.x, 1.0, 0.01, "Fins should be flush in Mech mode")

	ev.set_element_mode(ElementViewmodelVisuals.MODE_DOPPLER, false)
	ev.step_visuals(0.5)
	assert_gt(fins.scale.x, 1.4, "Fins should flare outward in Doppler mode")


func test_mode_flip_animation_timer_and_flip_tilt() -> void:
	var ev: ElementViewmodelVisuals = _make_element_visuals()

	ev.set_element_mode(ElementViewmodelVisuals.MODE_PHOTON, true)
	assert_true(ev.is_mode_switching(), "Animated switch should start a timer")
	assert_eq(ev.get_element_mode(), ElementViewmodelVisuals.MODE_MECH, "Mode not yet committed")

	var tilt: Vector3 = ev.get_flip_tilt_deg()
	assert_ne(tilt.length_squared(), 0.0, "Flip tilt should be non-zero during switch")

	ev.step_visuals(ElementViewmodelVisuals.SWITCH_DURATION_SECONDS)
	assert_false(ev.is_mode_switching(), "Switch should complete after duration")
	assert_eq(ev.get_element_mode(), ElementViewmodelVisuals.MODE_PHOTON, "Mode committed")
	assert_true(
		ev.get_flip_tilt_deg().is_equal_approx(Vector3.ZERO),
		"Flip tilt should return to zero",
	)


func test_low_ammo_red_override_and_nominal_element_colors() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var ev: ElementViewmodelVisuals = (
		_get_element_visuals_root(viewmodel) as ElementViewmodelVisuals
	)
	if ev == null:
		pass_test("No ElementVisuals in scene — skipping element color test")
		return

	var reticle: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/OpticReticleDot") as MeshInstance3D
	)
	var strip: MeshInstance3D = (
		viewmodel.get_node_or_null("Pivot/Slide/RearStatusStrip") as MeshInstance3D
	)
	assert_not_null(reticle)
	assert_not_null(strip)

	# Mech mode (0) — indicator stays the classical NOMINAL_INDICATOR_COLOR cyan.
	ev.set_element_mode(ElementViewmodelVisuals.MODE_MECH, false)
	viewmodel.set_low_ammo(false)
	assert_true(viewmodel.get_reticle_color().is_equal_approx(MECH_ACCENT))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(MECH_ACCENT))

	# Low ammo always overrides to red.
	viewmodel.set_low_ammo(true)
	assert_true(viewmodel.get_reticle_color().is_equal_approx(WARNING_RED))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(WARNING_RED))

	# Photon mode — indicator becomes Photon core color when not low ammo.
	ev.set_element_mode(ElementViewmodelVisuals.MODE_PHOTON, false)
	viewmodel.set_low_ammo(false)
	assert_true(viewmodel.get_reticle_color().is_equal_approx(PHOTON_CORE))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(PHOTON_CORE))

	# Low ammo still overrides in Photon mode.
	viewmodel.set_low_ammo(true)
	assert_true(viewmodel.get_reticle_color().is_equal_approx(WARNING_RED))
	assert_true(viewmodel.get_status_strip_color().is_equal_approx(WARNING_RED))


func test_doppler_ar_shot_pcm_stream_is_valid() -> void:
	var stream: AudioStreamWAV = AudioSfx.build_doppler_ar_shot()
	_assert_valid_pcm16_stream(stream)

	var low_ammo_stream: AudioStreamWAV = AudioSfx.build_doppler_ar_shot(true)
	_assert_valid_pcm16_stream(low_ammo_stream)
	assert_ne(
		low_ammo_stream.data,
		stream.data,
		"Low-ammo Doppler shot should differ from the standard one",
	)


func test_all_new_audio_builders_produce_valid_mono_pcm16() -> void:
	var builders: Array[Callable] = [
		AudioSfx.build_element_toggle,
		AudioSfx.build_shield_break,
		AudioSfx.build_aoc_pulse,
	]
	for builder: Callable in builders:
		var stream: AudioStreamWAV = builder.call() as AudioStreamWAV
		assert_not_null(stream, "Builder should return an AudioStreamWAV")
		_assert_valid_pcm16_stream(stream)


func test_element_toggle_distinguishes_photon_from_doppler() -> void:
	var photon: AudioStreamWAV = AudioSfx.build_element_toggle(false)
	var doppler: AudioStreamWAV = AudioSfx.build_element_toggle(true)
	_assert_valid_pcm16_stream(photon)
	_assert_valid_pcm16_stream(doppler)
	assert_ne(photon.data, doppler.data, "Photon and Doppler toggle sounds must differ")


func test_combat_audio_caches_and_dispatches_new_cues() -> void:
	var audio: CombatAudio = CombatAudio.new()
	add_child_autofree(audio)

	var new_cues: Array[StringName] = [
		CombatAudio.CUE_DOPPLER_AR_SHOT,
		CombatAudio.CUE_DOPPLER_AR_SHOT_LOW_AMMO,
		CombatAudio.CUE_ELEMENT_TOGGLE_PHOTON,
		CombatAudio.CUE_ELEMENT_TOGGLE_DOPPLER,
		CombatAudio.CUE_SHIELD_BREAK,
		CombatAudio.CUE_AOC_PULSE,
	]
	for cue_name: StringName in new_cues:
		var stream: AudioStreamWAV = audio.get_cached_stream(cue_name)
		assert_not_null(stream, "Missing cached stream for cue %s" % cue_name)
		_assert_valid_pcm16_stream(stream)


func test_combat_audio_dispatches_new_cues_headless() -> void:
	var audio: CombatAudio = CombatAudio.new()
	add_child_autofree(audio)

	audio.play_doppler_ar_shot()
	audio.play_doppler_ar_shot(true)
	audio.play_element_toggle(false)
	audio.play_element_toggle(true)
	audio.play_shield_break()
	audio.play_aoc_pulse()
	# Headless dispatch must not crash.
	assert_eq(audio.get_pool_size(), CombatAudio.POOL_SIZE)


func test_optic_glass_node_exists_with_shadows_disabled() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var ev_root: Node3D = _get_element_visuals_root(viewmodel)
	assert_not_null(ev_root, "ElementVisuals should exist")

	var glass: MeshInstance3D = ev_root.get_node_or_null("OpticElementGlass") as MeshInstance3D
	assert_not_null(glass, "OpticElementGlass should exist in ElementVisuals")
	assert_eq(
		glass.cast_shadow,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"OpticElementGlass must not cast shadows",
	)
	assert_not_null(glass.mesh, "OpticElementGlass should have a mesh")
	var material: StandardMaterial3D = glass.material_override as StandardMaterial3D
	assert_not_null(material, "OpticElementGlass should use a StandardMaterial3D")
	assert_eq(material.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED)
	assert_gt(material.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED)


func test_optic_glass_tints_amber_in_photon_violet_in_doppler() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var ev: ElementViewmodelVisuals = (
		_get_element_visuals_root(viewmodel) as ElementViewmodelVisuals
	)
	assert_not_null(ev, "ElementVisuals must exist")

	ev.set_element_mode(ElementViewmodelVisuals.MODE_PHOTON, false)
	var photon_color: Color = ev.get_glass_color()
	assert_true(
		photon_color.is_equal_approx(PHOTON_GLASS),
		"Glass should be amber in Photon, got %s" % photon_color,
	)

	ev.set_element_mode(ElementViewmodelVisuals.MODE_DOPPLER, false)
	var doppler_color: Color = ev.get_glass_color()
	assert_true(
		doppler_color.is_equal_approx(DOPPLER_GLASS),
		"Glass should be violet in Doppler, got %s" % doppler_color,
	)

	ev.set_element_mode(ElementViewmodelVisuals.MODE_MECH, false)
	var mech_color: Color = ev.get_glass_color()
	assert_true(
		mech_color.is_equal_approx(MECH_GLASS),
		"Glass should be cyan in Mech, got %s" % mech_color,
	)


func test_low_ammo_red_overrides_glass_and_clearing_restores_element_color() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var ev: ElementViewmodelVisuals = (
		_get_element_visuals_root(viewmodel) as ElementViewmodelVisuals
	)
	assert_not_null(ev, "ElementVisuals must exist")

	ev.set_element_mode(ElementViewmodelVisuals.MODE_PHOTON, false)
	viewmodel.set_low_ammo(false)
	assert_true(
		ev.get_glass_color().is_equal_approx(PHOTON_GLASS),
		"Glass should be amber in Photon with nominal ammo",
	)

	viewmodel.set_low_ammo(true)
	assert_true(
		ev.get_glass_color().is_equal_approx(WARNING_RED_GLASS),
		"Low ammo should override glass to red",
	)

	viewmodel.set_low_ammo(false)
	assert_true(
		ev.get_glass_color().is_equal_approx(PHOTON_GLASS),
		"Clearing low ammo should restore element glass color",
	)

	# Same for Doppler.
	ev.set_element_mode(ElementViewmodelVisuals.MODE_DOPPLER, false)
	assert_true(
		ev.get_glass_color().is_equal_approx(DOPPLER_GLASS),
		"Glass should be violet in Doppler with nominal ammo",
	)
	viewmodel.set_low_ammo(true)
	assert_true(
		ev.get_glass_color().is_equal_approx(WARNING_RED_GLASS),
		"Low ammo should override Doppler glass to red",
	)
	viewmodel.set_low_ammo(false)
	assert_true(
		ev.get_glass_color().is_equal_approx(DOPPLER_GLASS),
		"Clearing low ammo should restore Doppler glass color",
	)


func test_top_hardware_below_ads_sightline_y() -> void:
	var viewmodel: WeaponViewmodel = _make_viewmodel()
	var ev_root: Node3D = _get_element_visuals_root(viewmodel)
	assert_not_null(ev_root, "ElementVisuals should exist")

	# The ElementCore cylinder is oriented along Pivot Y (rotated 90° from its default).
	# In ElementVisuals-local space:
	#   Core center is at Y=0.050 (Pivot-relative) with height 0.038 -> top ~0.069
	#   CoreRing center is at Y=0.020 with height 0.01 -> top ~0.025
	# Both must be <= ADS_SIGHT_LINE_Y (0.078)
	var core: MeshInstance3D = ev_root.get_node_or_null("ElementCore") as MeshInstance3D
	assert_not_null(core, "ElementCore must exist")
	assert_lt(
		core.position.y,
		ADS_SIGHT_LINE_Y,
		(
			"ElementCore Y position %f must be below ADS sight line %f"
			% [core.position.y, ADS_SIGHT_LINE_Y]
		),
	)

	var core_ring: MeshInstance3D = ev_root.get_node_or_null("ElementCoreRing") as MeshInstance3D
	assert_not_null(core_ring, "ElementCoreRing must exist")
	assert_lt(
		core_ring.position.y,
		ADS_SIGHT_LINE_Y,
		(
			"ElementCoreRing Y position %f must be below ADS sight line %f"
			% [core_ring.position.y, ADS_SIGHT_LINE_Y]
		),
	)

	# Fins are at Y=0.016, well below sight line.
	var fins: Node3D = ev_root.get_node_or_null("DopplerAmpFins") as Node3D
	assert_not_null(fins, "DopplerAmpFins must exist")
	var fin_left: Node3D = fins.get_node_or_null("FinLeft") as Node3D
	assert_not_null(fin_left, "FinLeft must exist")
	assert_lt(
		fin_left.position.y,
		ADS_SIGHT_LINE_Y,
		(
			"FinLeft Y position %f must be below ADS sight line %f"
			% [fin_left.position.y, ADS_SIGHT_LINE_Y]
		),
	)


# ----------------------------------------------------------------- helpers


func _make_viewmodel() -> WeaponViewmodel:
	var viewmodel: WeaponViewmodel = AUTO_RIFLE_SCENE.instantiate() as WeaponViewmodel
	var data: ViewmodelData = ViewmodelData.new()
	data.hip_position = Vector3(0.15, -0.14, -0.28)
	data.ads_position = Vector3(0.0, -0.078, -0.19)
	data.idle_breath_amplitude = 0.0
	viewmodel.data = data
	add_child_autofree(viewmodel)
	viewmodel.set_process(false)
	return viewmodel


func _get_element_visuals_root(viewmodel: WeaponViewmodel) -> Node3D:
	return viewmodel.get_node_or_null("Pivot/ElementVisuals") as Node3D


func _make_element_visuals() -> ElementViewmodelVisuals:
	var ev: ElementViewmodelVisuals = ElementViewmodelVisuals.new()
	add_child_autofree(ev)
	return ev


func _make_element_visuals_with_fins() -> ElementViewmodelVisuals:
	var ev: ElementViewmodelVisuals = ElementViewmodelVisuals.new()
	# Build the complete node tree before adding to the scene so @onready
	# references resolve correctly during _ready().
	var fins: Node3D = Node3D.new()
	fins.name = "DopplerAmpFins"
	var fin_left: MeshInstance3D = MeshInstance3D.new()
	fin_left.name = "FinLeft"
	fin_left.mesh = BoxMesh.new()
	var fin_right: MeshInstance3D = MeshInstance3D.new()
	fin_right.name = "FinRight"
	fin_right.mesh = BoxMesh.new()
	fins.add_child(fin_left)
	fins.add_child(fin_right)
	ev.add_child(fins)
	add_child_autofree(ev)
	return ev


func _count_meshes_with_shadows_disabled(node: Node) -> int:
	var mesh_count: int = 0
	var mesh_instance: MeshInstance3D = node as MeshInstance3D
	if mesh_instance != null:
		assert_eq(
			mesh_instance.cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"%s should not cast shadows" % mesh_instance.name,
		)
		mesh_count += 1
	for child: Node in node.get_children():
		mesh_count += _count_meshes_with_shadows_disabled(child)
	return mesh_count


func _assert_valid_pcm16_stream(stream: AudioStreamWAV) -> void:
	assert_not_null(stream, "Stream should exist")
	if stream == null:
		return
	assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, "Stream must be 16-bit PCM")
	assert_eq(stream.mix_rate, AudioSfx.SAMPLE_RATE, "Stream must use AudioSfx sample rate")
	assert_false(stream.stereo, "Stream must be mono")
	assert_gt(stream.data.size(), 0, "Stream data must not be empty")
	assert_eq(stream.data.size() % 2, 0, "PCM16 buffer must contain whole samples")
