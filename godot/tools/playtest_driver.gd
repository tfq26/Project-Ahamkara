extends SceneTree

var _scenario_path: String = ""
var _out_dir: String = "/tmp/playtest-out"
var _steps: Array[Dictionary] = []
var _step_idx: int = 0
var _frame: int = 0
var _all_ok: bool = true
var _active_action: String = ""
var _scene_root: Node = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		if args[i] == "--scenario" and i + 1 < args.size():
			_scenario_path = args[i + 1]
			i += 2
		elif args[i] == "--out" and i + 1 < args.size():
			_out_dir = args[i + 1]
			i += 2
		else:
			i += 1

	if _scenario_path.is_empty():
		print(JSON.stringify({"step": "init", "ok": false, "errors": ["Missing --scenario"]}))
		quit(1)
		return

	var raw: String = FileAccess.get_file_as_string(_scenario_path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		print(JSON.stringify({"step": "init", "ok": false, "errors": ["Invalid scenario JSON"]}))
		quit(1)
		return

	var spec: Dictionary = parsed
	DirAccess.make_dir_recursive_absolute(_out_dir)

	var scene_path: String = str(spec.get("scene", ""))
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		print(JSON.stringify({"step": "load", "ok": false, "errors": ["Failed to load " + scene_path]}))
		quit(1)
		return

	_scene_root = packed.instantiate()
	root.add_child(_scene_root)
	current_scene = _scene_root

	var raw_steps: Array = spec.get("steps", [])
	var cursor: int = 8
	for idx: int in range(raw_steps.size()):
		var st: Dictionary = raw_steps[idx]
		var hold_f: int = clampi(int(ceil(float(st.get("hold_sec", 0.1)) * 8.0)), 1, 4)
		var wait_f: int = clampi(int(ceil(float(st.get("wait_sec", 0.0)) * 8.0)), 0, 4)
		var press_f: int = cursor
		var cap_f: int = cursor + hold_f + wait_f
		_steps.append({
			"name": str(st.get("name", st.get("snap", "step_" + str(idx)))),
			"press": str(st.get("press", "")),
			"press_frame": press_f,
			"cap_frame": cap_f,
			"expect_in_view": st.get("expect_in_view", []),
			"snap": str(st.get("snap", "")),
		})
		cursor = cap_f + 3


func _process(_delta: float) -> bool:
	if _step_idx >= _steps.size():
		quit(0 if _all_ok else 1)
		return true

	_frame += 1
	var st: Dictionary = _steps[_step_idx]
	var action: String = str(st["press"])
	var errs: Array[String] = []

	if _frame == int(st["press_frame"]) and not action.is_empty():
		if InputMap.has_action(action):
			Input.action_press(action)
			_active_action = action
		else:
			errs.append("Unknown input action: " + action)

	if _frame < int(st["cap_frame"]):
		return false

	if not _active_action.is_empty():
		Input.action_release(_active_action)
		_active_action = ""

	var cam: Camera3D = root.get_camera_3d()
	for raw_name: Variant in st["expect_in_view"]:
		var node_name: String = str(raw_name)
		var found: Node = _scene_root.find_child(node_name, true, false)
		if found == null:
			errs.append("Missing node: " + node_name)
		elif found is Node3D:
			var n3: Node3D = found as Node3D
			if not n3.is_visible_in_tree():
				errs.append("Node hidden: " + node_name)
			elif cam != null and not _is_node_in_frustum(cam, n3):
				errs.append("Node outside camera frustum: " + node_name)

	var snap_rel: String = str(st["snap"])
	var snap_out: String = ""
	if not snap_rel.is_empty():
		var img: Image = root.get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			snap_out = _out_dir.path_join(snap_rel)
			img.save_png(snap_out)
		else:
			errs.append("Empty viewport image")

	var ok: bool = errs.is_empty()
	if not ok:
		_all_ok = false
	print(JSON.stringify({
		"step": str(st["name"]),
		"ok": ok,
		"errors": errs,
		"snap": snap_out,
	}))
	_step_idx += 1

	if _step_idx >= _steps.size():
		quit(0 if _all_ok else 1)
		return true
	return false


func _is_node_in_frustum(cam: Camera3D, node: Node3D) -> bool:
	if cam.is_position_in_frustum(node.global_position):
		return true
	for child: Node in node.find_children("*", "VisualInstance3D", true, false):
		var vi: VisualInstance3D = child as VisualInstance3D
		if vi != null and vi.is_visible_in_tree():
			var aabb: AABB = vi.global_transform * vi.get_aabb()
			if cam.is_position_in_frustum(aabb.get_center()):
				return true
	return false
