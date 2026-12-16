extends SceneTree
## Deterministic multi-shot xvfb screenshot capture for Stage 3 Visual QA.

const SHOTS: Array[Dictionary] = [
	{"frame": 8, "file": "01_idle.png", "action": ""},
	{"frame": 11, "file": "02_firing.png", "action": "fire"},
	{"frame": 15, "file": "03_reloading.png", "action": "reload"},
	{"frame": 20, "file": "04_wall_floor.png", "action": ""},
]

var _frame: int = 0
var _shot_idx: int = 0
var _out_dir: String = "/tmp/visual-qa"
var _active_action: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--out-dir" and i + 1 < args.size():
			_out_dir = args[i + 1]

	var packed: PackedScene = load("res://scenes/qa/combat_gym.tscn") as PackedScene
	if packed == null:
		push_error("Stage 3 QA: failed to load res://scenes/qa/combat_gym.tscn")
		quit(1)
		return

	var scene_root: Node = packed.instantiate()
	root.add_child(scene_root)


func _process(_delta: float) -> bool:
	if _shot_idx >= SHOTS.size():
		return true

	_frame += 1
	if _frame == 16:
		_capture_impacts()
	var target: Dictionary = SHOTS[_shot_idx]
	var target_frame: int = int(target["frame"])
	var action_name: String = str(target["action"])

	if _frame == target_frame - 1 and action_name != "" and InputMap.has_action(action_name):
		Input.action_press(action_name)
		_active_action = action_name

	if _frame < target_frame:
		return false

	var out_path: String = _out_dir.path_join(str(target["file"]))
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("Stage 3 QA: empty viewport image for %s" % out_path)
		quit(1)
		return true

	var err: Error = img.save_png(out_path)
	if err != OK:
		push_error("Stage 3 QA: failed saving %s (err=%d)" % [out_path, err])
		quit(1)
		return true

	print("STAGE3_SNAP_SAVED:%s (%dx%d)" % [out_path, img.get_width(), img.get_height()])
	if _active_action != "" and InputMap.has_action(_active_action):
		Input.action_release(_active_action)
		_active_action = ""

	_shot_idx += 1
	if _shot_idx >= SHOTS.size():
		quit(0)
		return true
	return false


func _capture_impacts() -> void:
	var gym: Node = root.get_node("CombatGym")
	var camera: Camera3D = Camera3D.new()
	gym.add_child(camera)
	camera.position = Vector3(-5.8, 0.65, -4.35)
	camera.look_at(Vector3(-6, 0.15, -5.24))
	camera.make_current()
	gym.get_node("CanvasLayer/CombatHud").hide()
	var rig: WeaponRig = gym.get_node("Player/WeaponRig") as WeaponRig
	for point: Vector3 in [Vector3(-6.18, 0.28, -5.4), Vector3(-5.86, 0, -5.09)]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			camera.position, point + (point - camera.position) * 0.1
		)
		var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(ray)
		hit["hit"] = true
		hit["end_point"] = hit["position"]
		rig.complete_fire(hit)
