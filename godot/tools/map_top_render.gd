extends SceneTree
## Renders Caligo from an orthographic top-down camera for the #51 map overlay.
##
## Loads res://scenes/maps/caligo_surface.tscn, frames the map's visible world
## bounds with a small margin, and writes a 2048x2048 PNG plus the world-to-pixel
## mapping JSON. The HUD CanvasLayers are hidden; game scenes are not modified.
##
## Run from the repo root through the qa_capture.gd capture path (xvfb + OpenGL):
##   godot --headless --path godot --import --quit
##   xvfb-run -a -s "-screen 0 2048x2048x24" \
##       godot --rendering-driver opengl3 --path godot \
##       -s res://tools/map_top_render.gd
##
## Optional output override (defaults to <repo>/logs/maps):
##   ... -s res://tools/map_top_render.gd -- --out-dir /absolute/path
##
## Player builds exclude res://tools via export_presets.cfg.

const MAP_SCENE_PATH: String = "res://scenes/maps/caligo_surface.tscn"
const IMAGE_FILE_NAME: String = "caligo_top.png"
const JSON_FILE_NAME: String = "caligo_top.json"
const IMAGE_SIZE: int = 2048
const MARGIN_METERS: float = 8.0
const CAMERA_CLEARANCE: float = 80.0
const FRAMES_TO_SETTLE: int = 3

var _frame_count: int = 0
var _out_dir: String = ""
var _world_frame: AABB = AABB()


static func world_bounds_of(root_node: Node) -> AABB:
	"""World-space AABB of every visible VisualInstance3D under root_node."""
	var combined: AABB = AABB()
	var has_visual: bool = false
	var visual_nodes: Array[Node] = root_node.find_children(
		"*", "VisualInstance3D", true, false
	)
	for visual_node: Node in visual_nodes:
		var visual: VisualInstance3D = visual_node as VisualInstance3D
		if visual == null or not visual.is_visible_in_tree():
			continue
		var local_bounds: AABB = visual.get_aabb()
		if local_bounds.size == Vector3.ZERO:
			continue
		var world_bounds: AABB = _transform_aabb(visual.global_transform, local_bounds)
		combined = world_bounds if not has_visual else combined.merge(world_bounds)
		has_visual = true
	return combined


static func frame_for_bounds(map_bounds: AABB) -> AABB:
	"""Square camera footprint on world XZ: full map plus MARGIN_METERS per side."""
	var center_x: float = map_bounds.position.x + map_bounds.size.x * 0.5
	var center_z: float = map_bounds.position.z + map_bounds.size.z * 0.5
	var span: float = maxf(map_bounds.size.x, map_bounds.size.z) + MARGIN_METERS * 2.0
	return AABB(
		Vector3(center_x - span * 0.5, 0.0, center_z - span * 0.5),
		Vector3(span, 0.0, span)
	)


func _initialize() -> void:
	_parse_args()
	if _out_dir.is_empty():
		_out_dir = ProjectSettings.globalize_path("res://").path_join("../logs/maps")
		_out_dir = _out_dir.simplify_path()

	root.size = Vector2i(IMAGE_SIZE, IMAGE_SIZE)

	var packed: PackedScene = load(MAP_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("MapTopRender: failed to load %s" % MAP_SCENE_PATH)
		quit(1)
		return

	var map_root: Node3D = packed.instantiate() as Node3D
	if map_root == null:
		push_error("MapTopRender: %s is not a Node3D scene" % MAP_SCENE_PATH)
		quit(1)
		return
	root.add_child(map_root)

	_hide_screen_ui(map_root)

	var map_bounds: AABB = world_bounds_of(map_root)
	if map_bounds.size == Vector3.ZERO:
		push_error("MapTopRender: no visible geometry found in %s" % MAP_SCENE_PATH)
		quit(1)
		return

	_world_frame = frame_for_bounds(map_bounds)
	var center_x: float = _world_frame.position.x + _world_frame.size.x * 0.5
	var center_z: float = _world_frame.position.z + _world_frame.size.z * 0.5

	var camera: Camera3D = Camera3D.new()
	camera.name = "MapTopCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _world_frame.size.x
	camera.near = 0.1
	camera.far = 1000.0
	camera.position = Vector3(center_x, map_bounds.end.y + CAMERA_CLEARANCE, center_z)
	root.add_child(camera)
	camera.look_at(Vector3(center_x, 0.0, center_z), Vector3(0.0, 0.0, -1.0))
	camera.current = true


func _process(_delta: float) -> bool:
	_frame_count += 1
	if _frame_count < FRAMES_TO_SETTLE:
		return false

	var image: Image = root.get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("MapTopRender: empty viewport image (renderer unavailable?)")
		quit(1)
		return true
	if image.get_width() != IMAGE_SIZE or image.get_height() != IMAGE_SIZE:
		push_error(
			"MapTopRender: expected %dx%d, got %dx%d"
			% [IMAGE_SIZE, IMAGE_SIZE, image.get_width(), image.get_height()]
		)
		quit(1)
		return true

	if not DirAccess.dir_exists_absolute(_out_dir):
		var dir_err: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
		if dir_err != OK:
			push_error("MapTopRender: cannot create %s (err=%d)" % [_out_dir, dir_err])
			quit(1)
			return true

	var png_path: String = _out_dir.path_join(IMAGE_FILE_NAME)
	var png_err: Error = image.save_png(png_path)
	if png_err != OK:
		push_error("MapTopRender: failed saving %s (err=%d)" % [png_path, png_err])
		quit(1)
		return true

	var json_path: String = _out_dir.path_join(JSON_FILE_NAME)
	var payload: Dictionary = {
		"image": IMAGE_FILE_NAME,
		"width": IMAGE_SIZE,
		"height": IMAGE_SIZE,
		"world_min": [_world_frame.position.x, _world_frame.position.z],
		"world_max": [_world_frame.end.x, _world_frame.end.z],
	}
	var file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	if file == null:
		push_error(
			"MapTopRender: failed opening %s (err=%d)"
			% [json_path, FileAccess.get_open_error()]
		)
		quit(1)
		return true
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()

	print(
		"MAP_TOP_RENDER_SAVED:%s (%dx%d) world_min=%s world_max=%s"
		% [png_path, IMAGE_SIZE, IMAGE_SIZE, payload["world_min"], payload["world_max"]]
	)
	quit(0)
	return true


func _parse_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--out-dir" and i + 1 < args.size():
			_out_dir = args[i + 1]


func _hide_screen_ui(map_root: Node) -> void:
	var canvas_nodes: Array[Node] = map_root.find_children("*", "CanvasLayer", true, false)
	for canvas_node: Node in canvas_nodes:
		var canvas: CanvasLayer = canvas_node as CanvasLayer
		if canvas != null:
			canvas.visible = false


static func _transform_aabb(world_transform: Transform3D, local_bounds: AABB) -> AABB:
	var half: Vector3 = local_bounds.size * 0.5
	var center: Vector3 = local_bounds.position + half
	var result: AABB = AABB()
	var has_point: bool = false
	for x_sign: float in [-1.0, 1.0]:
		for y_sign: float in [-1.0, 1.0]:
			for z_sign: float in [-1.0, 1.0]:
				var corner: Vector3 = world_transform * (
					center + Vector3(half.x * x_sign, half.y * y_sign, half.z * z_sign)
				)
				if not has_point:
					result = AABB(corner, Vector3.ZERO)
					has_point = true
				else:
					result = result.expand(corner)
	return result