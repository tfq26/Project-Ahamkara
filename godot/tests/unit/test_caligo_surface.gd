extends GutTest

const CALIGO_SCENE: PackedScene = preload("res://scenes/maps/caligo_surface.tscn")


func test_caligo_surface_loads_headless() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)
	assert_not_null(map, "CaligoSurface scene should instantiate")


func test_spawn_transforms_valid() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var player_a: FpsController = map.get_node_or_null("PlayerA") as FpsController
	assert_not_null(player_a, "CaligoSurface should have a PlayerA node")
	assert_eq(
		player_a.global_position, Vector3(-126, 1.0, 0), "PlayerA should spawn at Team A home"
	)

	var player_b: FpsController = map.get_node_or_null("PlayerB") as FpsController
	assert_not_null(player_b, "CaligoSurface should have a PlayerB node")
	assert_eq(player_b.global_position, Vector3(126, 1.0, 0), "PlayerB should spawn at Team B home")


func test_caligo_surface_structure() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	assert_not_null(map.get_node_or_null("Concourse"), "Concourse lane should be present")
	assert_not_null(map.get_node_or_null("ResearchWing"), "ResearchWing lane should be present")
	assert_not_null(
		map.get_node_or_null("TransformerRoute"), "TransformerRoute lane should be present"
	)
	assert_not_null(map.get_node_or_null("CrossLinkWest"), "CrossLinkWest should be present")
	assert_not_null(map.get_node_or_null("CrossLinkEast"), "CrossLinkEast should be present")
	assert_not_null(map.get_node_or_null("HomeBaseA"), "HomeBaseA should be present")
	assert_not_null(map.get_node_or_null("HomeBaseB"), "HomeBaseB should be present")
	assert_not_null(map.get_node_or_null("CentralObjective"), "CentralObjective should be present")
	assert_not_null(
		map.get_node_or_null("OutpostA"), "OutpostA (research wing outpost) should be present"
	)
	assert_not_null(
		map.get_node_or_null("OutpostB"), "OutpostB (transformer route outpost) should be present"
	)

	var fall_catch: FallCatchZone = map.get_node_or_null("FallCatchPlane") as FallCatchZone
	assert_not_null(fall_catch, "FallCatchPlane should be present")
	assert_almost_eq(fall_catch.global_position.y, -6.0, 0.0001)

	var hud: Control = map.get_node_or_null("CanvasLayer/CombatHud") as Control
	assert_not_null(hud, "CombatHud should be present")

	var pause: Control = map.get_node_or_null("CanvasLayer/PauseMenu") as Control
	assert_not_null(pause, "PauseMenu should be present")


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


func test_players_have_vitals_and_weapons() -> void:
	var map: Node3D = CALIGO_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	for player_name: String in ["PlayerA", "PlayerB"]:
		var player: FpsController = map.get_node_or_null(player_name) as FpsController
		assert_not_null(player, "%s should exist" % player_name)

		var vitals: PlayerVitals = player.player_vitals
		assert_not_null(vitals, "%s should own player_vitals" % player_name)

		var loadout: WeaponLoadout = player.loadout
		assert_not_null(loadout, "%s should own a weapon loadout" % player_name)
