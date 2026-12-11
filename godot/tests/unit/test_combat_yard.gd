extends GutTest

const YARD_SCENE_PATH: String = "res://scenes/qa/combat_yard.tscn"
const TARGET_NAMES: Array[String] = [
	"TargetYard_01",
	"TargetYard_02",
	"TargetYard_03",
	"TargetYard_04",
	"TargetYard_05",
	"TargetYard_06",
]
const BRIDGE_X_POSITIONS: Array[float] = [-10.0, 10.0]
const BRIDGE_LANE_CLEARANCE: float = 2.5
const TARGET_CLEARANCE: float = 4.0


func test_yard_has_six_targets_along_north_edge() -> void:
	var yard: Node3D = _make_yard()
	var targets: Array[Node3D] = _find_direct_children(yard, "TargetYard_")
	assert_eq(targets.size(), 6)
	for target_name: String in TARGET_NAMES:
		var target: Node3D = yard.get_node_or_null(target_name) as Node3D
		assert_not_null(target, "Missing %s" % target_name)
		if target != null:
			assert_lte(target.position.z, -30.0)


func test_yard_floor_slabs_leave_chasm_open_except_for_bridges() -> void:
	var yard: Node3D = _make_yard()
	var south: CSGBox3D = yard.get_node_or_null("SouthFloor") as CSGBox3D
	var north: CSGBox3D = yard.get_node_or_null("NorthFloor") as CSGBox3D
	assert_not_null(south, "Missing south floor slab")
	assert_not_null(north, "Missing north floor slab")
	assert_true(_overlaps(south, Rect2(Vector2(-40.0, 2.0), Vector2(80.0, 38.0))))
	assert_true(_overlaps(north, Rect2(Vector2(-40.0, -40.0), Vector2(80.0, 38.0))))
	for child: Node in yard.get_children():
		if child is CSGBox3D and child.name != "SouthFloor" and child.name != "NorthFloor":
			var box: CSGBox3D = child as CSGBox3D
			if box.name.begins_with("Bridge"):
				continue
			assert_false(
				_overlaps(box, Rect2(Vector2(-40.0, -2.0), Vector2(80.0, 4.0))),
				"Solid %s overlaps the chasm" % box.name,
			)


func test_yard_has_two_bridges_at_required_positions() -> void:
	var yard: Node3D = _make_yard()
	var bridges: Array[Node3D] = _find_direct_children(yard, "Bridge")
	assert_eq(bridges.size(), 2)
	for index: int in range(BRIDGE_X_POSITIONS.size()):
		var bridge: CSGBox3D = yard.get_node_or_null("Bridge%d" % (index + 1)) as CSGBox3D
		assert_not_null(bridge)
		if bridge != null:
			assert_almost_eq(bridge.position.x, BRIDGE_X_POSITIONS[index], 0.001)
			assert_gte(bridge.size.z, 4.0)
			assert_true(bridge.use_collision)


func test_player_spawns_south_and_fall_catch_covers_yard_width() -> void:
	var yard: Node3D = _make_yard()
	var player: Node3D = yard.get_node_or_null("Player") as Node3D
	assert_not_null(player)
	if player != null:
		assert_gt(player.position.z, 2.0)
	var fall_catch: FallCatchZone = yard.get_node_or_null("FallCatchPlane") as FallCatchZone
	assert_not_null(fall_catch)
	if fall_catch != null:
		var shape_node: CollisionShape3D = (
			fall_catch.get_node("CollisionShape3D") as CollisionShape3D
		)
		var shape: BoxShape3D = shape_node.shape as BoxShape3D
		assert_gte(shape.size.x, 80.0)


func test_cover_avoids_bridge_lanes_and_targets() -> void:
	var yard: Node3D = _make_yard()
	var covers: Array[Node3D] = _find_direct_children(yard, "Cover")
	var targets: Array[Node3D] = _find_direct_children(yard, "TargetYard_")
	assert_gte(covers.size(), 8)
	assert_lte(covers.size(), 10)
	for cover_node: Node3D in covers:
		var cover: CSGBox3D = cover_node as CSGBox3D
		for bridge_x: float in BRIDGE_X_POSITIONS:
			var x_distance: float = absf(cover.position.x - bridge_x) - cover.size.x * 0.5
			assert_gt(x_distance, BRIDGE_LANE_CLEARANCE, "%s blocks a bridge lane" % cover.name)
		for target: Node3D in targets:
			var delta: Vector3 = cover.position - target.position
			var clearance: float = (
				delta.length() - Vector2(cover.size.x, cover.size.z).length() * 0.5
			)
			assert_gte(
				clearance, TARGET_CLEARANCE, "%s is too close to %s" % [cover.name, target.name]
			)


func _make_yard() -> Node3D:
	var packed_scene: PackedScene = load(YARD_SCENE_PATH) as PackedScene
	assert_not_null(packed_scene, "Combat yard scene should load")
	if packed_scene == null:
		var missing_yard: Node3D = Node3D.new()
		add_child_autofree(missing_yard)
		return missing_yard
	var yard: Node3D = packed_scene.instantiate() as Node3D
	add_child_autofree(yard)
	return yard


func _find_direct_children(parent: Node, prefix: String) -> Array[Node3D]:
	var matches: Array[Node3D] = []
	for child: Node in parent.get_children():
		if child.name.begins_with(prefix) and child is Node3D:
			matches.append(child as Node3D)
	return matches


func _overlaps(box: CSGBox3D, rect: Rect2) -> bool:
	var box_rect: Rect2 = Rect2(
		Vector2(box.position.x - box.size.x * 0.5, box.position.z - box.size.z * 0.5),
		Vector2(box.size.x, box.size.z),
	)
	return box_rect.intersects(rect, true)
