extends GutTest

const MAP_SCENE: PackedScene = preload("res://scenes/maps/caligo_surface.tscn")
const TOOL_SCRIPT: GDScript = preload("res://tools/map_top_render.gd")
const IMAGE_SIZE: int = 2048
const IMAGE_FILE_NAME: String = "caligo_top.png"
const JSON_FILE_NAME: String = "caligo_top.json"
const OUTPUT_DIR: String = "user://map_top_render_smoke"


func test_camera_frame_contains_every_target() -> void:
	var map: Node3D = MAP_SCENE.instantiate() as Node3D
	add_child_autofree(map)

	var map_bounds: AABB = TOOL_SCRIPT.world_bounds_of(map)
	assert_gt(map_bounds.size.x, 0.0, "Map should have visible geometry")
	assert_gt(map_bounds.size.z, 0.0, "Map should have visible geometry")

	var frame: AABB = TOOL_SCRIPT.frame_for_bounds(map_bounds)
	_assert_targets_inside(frame.position.x, frame.position.z, frame.end.x, frame.end.z, map)


func test_tool_writes_png_and_json() -> void:
	if DisplayServer.get_name() == "headless":
		pass_test("Headless display server has no renderer; skipping capture smoke test")
		return

	var out_dir: String = ProjectSettings.globalize_path(OUTPUT_DIR)
	var args: PackedStringArray = PackedStringArray(
		[
			"--path",
			ProjectSettings.globalize_path("res://"),
			"--audio-driver",
			"Dummy",
			"-s",
			"res://tools/map_top_render.gd",
			"--",
			"--out-dir",
			out_dir,
		]
	)
	var output: Array = []
	var exit_code: int = OS.execute(OS.get_executable_path(), args, output, true)
	assert_eq(exit_code, 0, "Map tool should exit 0:\n%s" % "\n".join(output))

	var png_path: String = out_dir.path_join(IMAGE_FILE_NAME)
	var json_path: String = out_dir.path_join(JSON_FILE_NAME)
	assert_true(FileAccess.file_exists(png_path), "PNG should be written")
	assert_true(FileAccess.file_exists(json_path), "JSON should be written")

	var image: Image = Image.load_from_file(png_path)
	assert_not_null(image, "PNG should load as an image")
	if image != null:
		assert_eq(image.get_width(), IMAGE_SIZE, "PNG should be 2048 px wide")
		assert_eq(image.get_height(), IMAGE_SIZE, "PNG should be 2048 px tall")
		assert_false(image.is_empty(), "PNG should contain rendered pixels")

	var json_text: String = FileAccess.get_file_as_string(json_path)
	assert_false(json_text.is_empty(), "JSON should be readable")
	var parsed: Variant = JSON.parse_string(json_text)
	assert_true(parsed is Dictionary, "JSON should be an object")
	if not parsed is Dictionary:
		return
	var data: Dictionary = parsed as Dictionary
	assert_eq(str(data.get("image", "")), IMAGE_FILE_NAME, "JSON should name the PNG")
	assert_eq(int(data.get("width", 0)), IMAGE_SIZE, "JSON width should be 2048")
	assert_eq(int(data.get("height", 0)), IMAGE_SIZE, "JSON height should be 2048")

	var world_min: Array = data.get("world_min", []) as Array
	var world_max: Array = data.get("world_max", []) as Array
	assert_eq(world_min.size(), 2, "world_min should be [x, z]")
	assert_eq(world_max.size(), 2, "world_max should be [x, z]")
	if world_min.size() != 2 or world_max.size() != 2:
		return
	_assert_targets_inside(
		float(world_min[0]), float(world_min[1]), float(world_max[0]), float(world_max[1]), null
	)


func _assert_targets_inside(
	min_x: float, min_z: float, max_x: float, max_z: float, map: Node3D
) -> void:
	var target_map: Node3D = map
	if target_map == null:
		target_map = MAP_SCENE.instantiate() as Node3D
		add_child_autofree(target_map)
	var targets: Array[Node] = target_map.find_children("Tg_*", "Node3D", true, false)
	assert_eq(targets.size(), 33, "Caligo should place 33 targets")
	for target_node: Node in targets:
		var target: Node3D = target_node as Node3D
		var pos: Vector3 = target.global_position
		var inside: bool = pos.x >= min_x and pos.x <= max_x and pos.z >= min_z and pos.z <= max_z
		assert_true(
			inside,
			"Target %s at (%.1f, %.1f) should be inside world bounds" % [target.name, pos.x, pos.z]
		)
