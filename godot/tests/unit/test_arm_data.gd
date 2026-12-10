extends GutTest


func test_validate_rejects_infinite_grip_offsets() -> void:
	var arm_data: ArmData = ArmData.new()
	arm_data.magnum_grip_offset = Vector3.INF

	var errors: PackedStringArray = arm_data.validate()
	assert_true(errors.has("magnum_grip_offset must be finite"))
