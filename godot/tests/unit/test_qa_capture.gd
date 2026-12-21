extends GutTest

const CAPTURE = preload("res://tools/qa_capture.gd")


func test_visual_review_covers_each_camera_setup() -> void:
	var path: String = "res://tools/qa_views.json"
	assert_true(FileAccess.file_exists(path))
	if not FileAccess.file_exists(path):
		return
	var views: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for shot: Dictionary in CAPTURE.SHOTS:
		var view: String = views.get(shot["file"], "")
		if shot["file"] == "04_wall_floor.png":
			assert_string_contains(view, "impact")
			assert_string_contains(view, "no HUD")
		else:
			assert_string_contains(view, "first-person")
