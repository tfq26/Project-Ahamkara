extends GutTest

const CALIGO_SCENE: String = "res://scenes/maps/caligo_surface.tscn"
const GYM_SCENE: String = "res://scenes/qa/combat_gym.tscn"
const YARD_SCENE: String = "res://scenes/qa/combat_yard.tscn"


func test_f8_scene_cycle_includes_yard_in_order() -> void:
	assert_true(DebugSceneSwitcher.SCENE_CYCLE.has(YARD_SCENE))
	assert_eq(DebugSceneSwitcher.next_scene_path(CALIGO_SCENE), GYM_SCENE)
	assert_eq(DebugSceneSwitcher.next_scene_path(GYM_SCENE), YARD_SCENE)
	assert_eq(DebugSceneSwitcher.next_scene_path(YARD_SCENE), CALIGO_SCENE)
