extends GutTest

const CALIGO_SCENE: PackedScene = preload("res://scenes/maps/caligo_surface.tscn")
const TARGET_SCENE: PackedScene = preload("res://scenes/combat/combat_target.tscn")


func test_caligo_surface_loads_headless() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)
	assert_not_null(map, "CaligoSurface scene should instantiate")


func test_main_scene_configured() -> void:
	var main_scene := ProjectSettings.get_setting("application/run/main_scene", "") as String
	assert_eq(
		main_scene, "res://scenes/maps/caligo_surface.tscn", "Project main scene should be caligo"
	)


func test_player_spawns_at_home_base_a() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var player: FpsController = map.get_node_or_null("Player") as FpsController
	assert_not_null(player, "CaligoSurface should have a single Player node")
	assert_eq(player.global_position, Vector3(-126, 1.0, 0), "Player should spawn at HomeBaseA")


func test_caligo_surface_structure() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	assert_null(map.get_node_or_null("Concourse"), "Old Concourse should be removed")
	assert_not_null(map.get_node_or_null("HomeBaseA"), "HomeBaseA should be present")
	assert_not_null(map.get_node_or_null("HomeBaseB"), "HomeBaseB should be present")
	assert_not_null(map.get_node_or_null("CentralObjective"), "CentralObjective should be present")
	assert_null(map.get_node_or_null("FloatingPlatform"), "FloatingPlatform should be removed")
	assert_null(map.get_node_or_null("BridgeA"), "Origin BridgeA should be removed")
	assert_null(map.get_node_or_null("BridgeB"), "Origin BridgeB should be removed")
	var pit: Node3D = map.get_node_or_null("CaligoPit") as Node3D
	assert_not_null(pit, "CaligoPit should be present")
	assert_eq(pit.position, Vector3.ZERO, "CaligoPit should be at the origin")
	if pit != null:
		var rim: CSGBox3D = pit.get_node_or_null("RimRing/RimN") as CSGBox3D
		assert_not_null(rim, "CaligoPit should have its ground-level rim")
		if rim != null:
			assert_almost_eq(rim.position.y + rim.size.y * 0.5, 0.0, 0.001)
		var floor_assembly: Node3D = pit.get_node_or_null("FloorAssembly") as Node3D
		assert_not_null(floor_assembly, "CaligoPit should have a recessed floor")
		if floor_assembly != null:
			assert_almost_eq(floor_assembly.position.y, -5.0, 0.001)
	assert_not_null(
		map.get_node_or_null("OutpostA"), "OutpostA (research wing outpost) should be present"
	)
	assert_not_null(
		map.get_node_or_null("OutpostB"), "OutpostB (transformer route outpost) should be present"
	)
	_assert_prong_joins(map, "ProngWest", "HomeBaseA", true, -1.0)
	_assert_prong_joins(map, "ProngEast", "HomeBaseB", true, 1.0)
	_assert_prong_joins(map, "ProngNorth", "OutpostA", false, -1.0)
	_assert_prong_joins(map, "ProngSouth", "OutpostB", false, 1.0)

	var fall_catch: FallCatchZone = map.get_node_or_null("FallCatchPlane") as FallCatchZone
	assert_not_null(fall_catch, "FallCatchPlane should be present")
	assert_almost_eq(fall_catch.global_position.y, -6.0, 0.0001)

	var hud: Control = map.get_node_or_null("CanvasLayer/CombatHud") as Control
	assert_not_null(hud, "CombatHud should be present")

	var pause: Control = map.get_node_or_null("CanvasLayer/PauseMenu") as Control
	assert_not_null(pause, "PauseMenu should be present")


func test_fps_controller_present_with_components() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var player: FpsController = map.get_node_or_null("Player") as FpsController
	assert_not_null(player, "Player should be FpsController")
	assert_not_null(player.camera_pivot, "Player should have CameraPivot")
	assert_not_null(player.camera, "Player should have Camera3D")

	var vitals: PlayerVitals = player.player_vitals
	assert_not_null(vitals, "Player should own player_vitals")

	var loadout: WeaponLoadout = player.loadout
	assert_not_null(loadout, "Player should own a weapon loadout")


func test_target_count_and_positions() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var targets: Array[Node] = map.find_children("Tg_*", "Node3D", false, false)
	assert_eq(targets.size(), 33, "CaligoSurface should have exactly 33 placed targets")

	var target_names: Array[String] = [
		"Tg_OutpostA_01",
		"Tg_OutpostA_02",
		"Tg_OutpostA_03",
		"Tg_OutpostA_04",
		"Tg_OutpostA_05",
		"Tg_OutpostA_06",
		"Tg_OutpostB_01",
		"Tg_OutpostB_02",
		"Tg_OutpostB_03",
		"Tg_OutpostB_04",
		"Tg_OutpostB_05",
		"Tg_OutpostB_06",
		"Tg_Central_01",
		"Tg_Central_02",
		"Tg_Central_03",
		"Tg_Central_04",
		"Tg_Central_05",
		"Tg_Central_06",
		"Tg_Central_07",
		"Tg_Central_08",
		"Tg_Central_09",
		"Tg_Central_10",
		"Tg_Central_11",
		"Tg_Central_12",
		"Tg_BridgeA_01",
		"Tg_BridgeA_02",
		"Tg_BridgeA_03",
		"Tg_BridgeB_01",
		"Tg_BridgeB_02",
		"Tg_BridgeB_03",
		"Tg_Ground_01",
		"Tg_Ground_02",
		"Tg_Ground_03",
	]
	for name: String in target_names:
		var target: CombatTarget = map.get_node_or_null(name) as CombatTarget
		assert_not_null(target, "Target %s should exist" % name)
		assert_true(target.has_shield, "Target %s should have a shield" % name)


func test_targets_are_outside_solid_geometry() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)
	var targets: Array[Node] = map.find_children("Tg_*", "Node3D", false, false)
	var boxes: Array[Node] = map.find_children("*", "CSGBox3D", true, false)

	for target_node: Node in targets:
		var target: Node3D = target_node as Node3D
		for box_node: Node in boxes:
			var box: CSGBox3D = box_node as CSGBox3D
			if _is_walkable_surface(box):
				continue
			var bounds: AABB = _world_box_bounds(box)
			if bounds.position.y + bounds.size.y <= 0.5:
				continue
			var position: Vector3 = target.global_position
			var inside_x: bool = position.x >= bounds.position.x and position.x <= bounds.end.x
			var inside_z: bool = position.z >= bounds.position.z and position.z <= bounds.end.z
			assert_false(
				inside_x and inside_z,
				"Target %s is inside solid geometry %s" % [target.name, box.get_path()],
			)


func _is_walkable_surface(node: Node) -> bool:
	var current: Node = node
	while current != null:
		if current.is_in_group("walkable_surfaces"):
			return true
		current = current.get_parent()
	return false


func _world_box_bounds(box: CSGBox3D) -> AABB:
	var half_size: Vector3 = box.size * 0.5
	var bounds: AABB = AABB()
	var has_point: bool = false
	for x_sign: float in [-1.0, 1.0]:
		for y_sign: float in [-1.0, 1.0]:
			for z_sign: float in [-1.0, 1.0]:
				var corner: Vector3 = (
					box.global_transform
					* Vector3(half_size.x * x_sign, half_size.y * y_sign, half_size.z * z_sign)
				)
				if not has_point:
					bounds = AABB(corner, Vector3.ZERO)
					has_point = true
				else:
					bounds = bounds.expand(corner)
	return bounds


func test_no_targets_inside_pit_or_on_cross_prongs() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)
	var targets: Array[Node] = map.find_children("Tg_*", "Node3D", false, false)
	assert_eq(targets.size(), 33, "CaligoSurface should retain exactly 33 targets")
	var prong_names: Array[String] = ["ProngWest", "ProngEast", "ProngNorth", "ProngSouth"]
	for target_node: Node in targets:
		var target: Node3D = target_node as Node3D
		assert_false(
			absf(target.global_position.x) < 6.0 and absf(target.global_position.z) < 6.0,
			"Target %s should be outside the pit" % target.name,
		)
		for prong_name: String in prong_names:
			var walkway: CSGBox3D = map.get_node_or_null("%s/Walkway" % prong_name) as CSGBox3D
			assert_not_null(walkway, "%s should have a walkway" % prong_name)
			if walkway == null:
				continue
			var bounds: AABB = _world_box_bounds(walkway)
			var inside_x: bool = (
				target.global_position.x >= bounds.position.x
				and target.global_position.x <= bounds.end.x
			)
			var inside_z: bool = (
				target.global_position.z >= bounds.position.z
				and target.global_position.z <= bounds.end.z
			)
			assert_false(
				inside_x and inside_z,
				"Target %s should be outside %s" % [target.name, prong_name],
			)


func _assert_prong_joins(
	map: Node3D, prong_name: String, destination_name: String, along_x: bool, sign: float
) -> void:
	var walkway: CSGBox3D = map.get_node_or_null("%s/Walkway" % prong_name) as CSGBox3D
	assert_not_null(walkway, "%s should have a Walkway" % prong_name)
	if walkway == null:
		return
	assert_true(walkway.use_collision, "%s should be walkable" % prong_name)
	assert_true(
		walkway.is_in_group("walkable_surfaces"), "%s should be a walkable surface" % prong_name
	)
	var bounds: AABB = _world_box_bounds(walkway)
	var near_rim: float = bounds.end.x if along_x and sign < 0.0 else bounds.position.x
	var near_axis: float = bounds.end.z if not along_x and sign < 0.0 else bounds.position.z
	var rim_coordinate: float = near_rim if along_x else near_axis
	assert_almost_eq(absf(rim_coordinate), 6.5, 0.6, "%s should meet the pit rim" % prong_name)
	var destination: Node3D = map.get_node_or_null(destination_name) as Node3D
	assert_not_null(destination, "%s should exist" % destination_name)
	if destination == null:
		return
	var destination_coordinate: float = (
		destination.position.x if along_x else destination.position.z
	)
	var far_coordinate: float = bounds.position.x if along_x and sign < 0.0 else bounds.end.x
	if not along_x:
		far_coordinate = bounds.position.z if sign < 0.0 else bounds.end.z
	assert_almost_eq(
		absf(far_coordinate),
		absf(destination_coordinate) - (8.0 if along_x else 12.0),
		1.0,
		"%s should meet %s's floor" % [prong_name, destination_name],
	)


func test_target_shield_types_cover_all_three() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var seen_mech: bool = false
	var seen_photon: bool = false
	var seen_doppler: bool = false

	for child: Node in map.get_children():
		var target: CombatTarget = child as CombatTarget
		if target == null:
			continue
		if not target.has_shield:
			continue
		match target.shield_type:
			0:
				seen_mech = true
			1:
				seen_photon = true
			2:
				seen_doppler = true

	assert_true(seen_mech, "At least one target should have MECH (0) shield")
	assert_true(seen_photon, "At least one target should have PHOTON (1) shield")
	assert_true(seen_doppler, "At least one target should have DOPPLER (2) shield")


func test_targets_have_head_crit_zone() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	for child: Node in map.get_children():
		var target: CombatTarget = child as CombatTarget
		if target == null:
			continue
		var head: HitboxZone = target.get_node_or_null("VisualRoot/HeadHitbox") as HitboxZone
		assert_not_null(head, "Target %s should have a HeadHitbox" % child.name)
		assert_true(head.is_crit, "Target %s HeadHitbox should be crit" % child.name)


func test_f8_swap_input_registered() -> void:
	# Verify the scanner action is registered (debug builds only — this is a headless debug run).
	if not OS.is_debug_build():
		pass_test("F8 input is debug-only; skipping in release")
		return
	var registered: bool = DebugSceneSwitcher.register_swap_input(true)
	assert_true(registered, "F8 scene-swap input should register in debug builds")
	assert_true(
		InputMap.has_action("dev_swap_scene"),
		"dev_swap_scene action should exist in the InputMap",
	)

	var has_key: bool = false
	for event: InputEvent in InputMap.action_get_events("dev_swap_scene"):
		if event is InputEventKey and (event as InputEventKey).keycode == KEY_F8:
			has_key = true
			break
	assert_true(has_key, "F8 key should be bound to dev_swap_scene action")


func test_scene_switcher_present() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var switcher: DebugSceneSwitcher = (
		map.get_node_or_null("DebugSceneSwitcher") as DebugSceneSwitcher
	)
	assert_not_null(switcher, "DebugSceneSwitcher should be present in caligo_surface")


func test_dusk_mood_parameters() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var world_env: WorldEnvironment = map.get_node_or_null("WorldEnvironment") as WorldEnvironment
	assert_not_null(world_env, "WorldEnvironment should exist")
	var env: Environment = world_env.environment
	assert_not_null(env, "Environment resource should be set")

	assert_true(env.fog_enabled, "Dusk mood: fog should be enabled")
	assert_gt(env.fog_density, 0.0, "Dusk mood: fog density should be > 0")
	assert_lt(env.ambient_light_color.r, 0.35, "Dusk mood: ambient should be dim (low R)")
	assert_lt(env.ambient_light_color.g, 0.30, "Dusk mood: ambient should be dim (low G)")
	assert_gt(env.fog_light_color.r, 0.45, "Dusk mood: fog light should have warm hue (R > 0.45)")

	var sun: DirectionalLight3D = map.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	assert_not_null(sun, "DirectionalLight3D should exist")
	assert_gt(sun.light_color.r, 0.7, "Dusk mood: sun should be warm (R > 0.7)")
	assert_lt(sun.light_color.b, 0.4, "Dusk mood: sun should be warm (B < 0.4)")


func test_all_zone_subscenes_have_no_missing_resources() -> void:
	var zone_paths: Array[String] = [
		"res://scenes/maps/zones/caligo_concourse.tscn",
		"res://scenes/maps/zones/caligo_research_wing.tscn",
		"res://scenes/maps/zones/caligo_transformer_route.tscn",
		"res://scenes/maps/zones/caligo_cross_link.tscn",
		"res://scenes/maps/zones/caligo_home_base.tscn",
		"res://scenes/maps/zones/caligo_central_objective.tscn",
		"res://scenes/maps/zones/caligo_outpost.tscn",
	]
	for zone_path in zone_paths:
		var packed: PackedScene = load(zone_path) as PackedScene
		assert_not_null(packed, "Should load zone scene: " + zone_path)
		var instance: Node3D = packed.instantiate() as Node3D
		assert_not_null(instance, "Should instantiate zone scene: " + zone_path)
		instance.free()


func test_all_map_materials_exist_and_valid() -> void:
	var mat_paths: Array[String] = [
		"res://data/maps/caligo_material_floor.tres",
		"res://data/maps/caligo_material_home_base.tres",
		"res://data/maps/caligo_material_concourse.tres",
		"res://data/maps/caligo_material_research_wing.tres",
		"res://data/maps/caligo_material_transformer.tres",
		"res://data/maps/caligo_material_cross_link.tres",
		"res://data/maps/caligo_material_central.tres",
		"res://data/maps/caligo_material_outpost.tres",
	]
	for mat_path in mat_paths:
		var mat: StandardMaterial3D = load(mat_path) as StandardMaterial3D
		assert_not_null(mat, "Should load material: " + mat_path)
		assert_gt(mat.albedo_color.a, 0.0, "Material should have visible alpha: " + mat_path)
