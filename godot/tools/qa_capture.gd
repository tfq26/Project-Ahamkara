extends SceneTree
## Deterministic xvfb screenshot capture for Stage 3 Visual QA.

var _frames_left: int = 8
var _output_path: String = ""
var _captured: bool = false


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			_output_path = args[i + 1]
	if _output_path == "":
		_output_path = "/tmp/snap_combat_gym.png"

	var packed: PackedScene = load("res://scenes/qa/combat_gym.tscn") as PackedScene
	if packed == null:
		push_error("Stage 3 QA: failed to load res://scenes/qa/combat_gym.tscn")
		quit(1)
		return

	var scene_root: Node = packed.instantiate()
	root.add_child(scene_root)


func _process(_delta: float) -> bool:
	if _captured:
		return true
	_frames_left -= 1
	if _frames_left > 0:
		return false

	_captured = true
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("Stage 3 QA: captured viewport image is empty")
		quit(1)
		return true

	var err: Error = img.save_png(_output_path)
	if err != OK:
		push_error("Stage 3 QA: failed saving PNG to %s (err=%d)" % [_output_path, err])
		quit(1)
		return true

	print("STAGE3_SNAP_SAVED:%s (%dx%d)" % [_output_path, img.get_width(), img.get_height()])
	quit(0)
	return true
