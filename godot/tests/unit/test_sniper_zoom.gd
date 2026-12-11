extends GutTest
## Issue #53: continuous sniper zoom helper invariants.

const SNIPER_DATA: WeaponData = preload("res://data/weapons/sniper_proto.tres")


func test_zoom_clamps_to_1x_8x_and_preserves_fractional_values() -> void:
	var zoom: SniperZoom = SniperZoom.new()

	assert_almost_eq(zoom.get_zoom(), 1.0, 0.0001, "Zoom should start at 1x")
	zoom.set_zoom(3.25)
	assert_almost_eq(zoom.get_zoom(), 3.25, 0.0001, "Zoom must be continuous")
	zoom.adjust_zoom(0.5)
	assert_almost_eq(zoom.get_zoom(), 3.75, 0.0001, "Zoom should advance by the delta")

	zoom.adjust_zoom(-100.0)
	assert_almost_eq(zoom.get_zoom(), 1.0, 0.0001, "Zoom must clamp to 1x")
	zoom.adjust_zoom(100.0)
	assert_almost_eq(zoom.get_zoom(), 8.0, 0.0001, "Zoom must clamp to 8x")


func test_sensitivity_scale_decreases_as_zoom_rises() -> void:
	var zoom: SniperZoom = SniperZoom.new()

	zoom.set_zoom(1.0)
	var sensitivity_at_1x: float = zoom.get_sensitivity_scale()
	zoom.set_zoom(8.0)
	var sensitivity_at_8x: float = zoom.get_sensitivity_scale()

	assert_gt(sensitivity_at_1x, sensitivity_at_8x, "8x sensitivity must be lower than 1x")
	assert_gt(sensitivity_at_8x, 0.0, "Sensitivity must stay positive")


func test_wheel_and_stick_only_zoom_while_aiming() -> void:
	var zoom: SniperZoom = SniperZoom.new()

	zoom.set_aiming(false)
	assert_false(zoom.handle_wheel(1), "Wheel must be ignored while not aiming")
	assert_false(zoom.update_stick(-1.0, 0.5), "Stick must be ignored while not aiming")
	assert_almost_eq(zoom.get_zoom(), 1.0, 0.0001)

	zoom.set_aiming(true)
	assert_true(zoom.handle_wheel(1), "Wheel up should zoom in while aiming")
	assert_gt(zoom.get_zoom(), 1.0, "Wheel up should increase magnification")

	zoom.set_zoom(1.0)
	assert_true(zoom.update_stick(-1.0, 0.5), "Right stick up should zoom in")
	assert_gt(zoom.get_zoom(), 1.0, "Stick zoom should be continuous")


func test_sniper_data_configures_zoom_range_and_validates() -> void:
	assert_true(SNIPER_DATA.validate().is_empty(), ", ".join(SNIPER_DATA.validate()))
	assert_almost_eq(SNIPER_DATA.min_zoom, 1.0, 0.0001)
	assert_almost_eq(SNIPER_DATA.max_zoom, 8.0, 0.0001)

	var zoom: SniperZoom = SniperZoom.new()
	zoom.configure(SNIPER_DATA)
	zoom.set_zoom(SNIPER_DATA.max_zoom)
	assert_almost_eq(zoom.get_zoom(), 8.0, 0.0001)
	assert_lt(zoom.get_sensitivity_scale(), 1.0, "Data-driven 8x sensitivity must be reduced")
