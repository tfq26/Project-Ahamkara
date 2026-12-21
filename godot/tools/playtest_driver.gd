extends SceneTree

var _scenario_path: String = ""
var _out_dir: String = "/tmp/playtest-out"


func _initialize() -> void:
	_parse_args()
	call_deferred("_run")


func _parse_args() -> void:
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


func _run() -> void:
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

	var inst: Node = packed.instantiate()
	root.add_child(inst)
	current_scene = inst
	await _wait_frames(3)

	var steps: Array = spec.get("steps", [])
	var all_ok: bool = true
	for idx in range(steps.size()):
		var st: Dictionary = steps[idx]
		var ok: bool = await _exec_step(idx, st)
		if not ok:
			all_ok = false

	quit(0 if all_ok else 1)


func _exec_step(idx: int, st: Dictionary) -> bool:
	var step_name: String = str(st.get("name", st.get("snap", "step_" + str(idx))))
	var errs: Array[String] = []

	var action: String = str(st.get("press", ""))
	if not action.is_empty():
		if InputMap.has_action(action):
			Input.action_press(action)
			var hold: float = float(st.get("hold_sec", 0.1))
			await _wait_sec(hold)
			Input.action_release(action)
		else:
			errs.append("Unknown input action: " + action)

	var wf: int = int(st.get("wait_frames", 0))
	if wf > 0:
		await _wait_frames(wf)

	var ws: float = float(st.get("wait_sec", 0.0))
	if ws > 0.0:
		await _wait_sec(ws)

	var expected: Array = st.get("expect_in_view", [])
	var cam: Camera3D = root.get_camera_3d()
	for raw_name in expected:
		var node_name: String = str(raw_name)
		var found: Node = current_scene.find_child(node_name, true, false)
		if found == null:
			errs.append("Missing node: " + node_name)
		elif found is Node3D:
			var n3: Node3D = found as Node3D
			if not n3.is_visible_in_tree():
				errs.append("Node hidden: " + node_name)
			elif cam != null and not _is_node_in_frustum(cam, n3):
				errs.append("Node outside camera frustum: " + node_name)

	var snap_rel: String = str(st.get("snap", ""))
	var snap_out: String = ""
	if not snap_rel.is_empty():
		await _wait_frames(2)
		var img: Image = root.get_texture().get_image()
		if img != null:
			snap_out = _out_dir.path_join(snap_rel)
			img.save_png(snap_out)
		else:
			errs.append("Failed to capture viewport image")

	var ok: bool = errs.is_empty()
	print(JSON.stringify({
		"step": step_name,
		"ok": ok,
		"errors": errs,
		"snap": snap_out,
	}))
	return ok


func _is_node_in_frustum(cam: Camera3D, node: Node3D) -> bool:
	if cam.is_position_in_frustum(node.global_position):
		return true
	for child in node.find_children("*", "VisualInstance3D", true, false):
		var vi: VisualInstance3D = child as VisualInstance3D
		if vi != null and vi.is_visible_in_tree():
			var aabb: AABB = vi.global_transform * vi.get_aabb()
			if cam.is_position_in_frustum(aabb.get_center()):
				return true
	return false


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _wait_sec(sec: float) -> void:
	var frames: int = clampi(int(ceil(sec * 8.0)), 2, 6)
	await _wait_frames(frames)
