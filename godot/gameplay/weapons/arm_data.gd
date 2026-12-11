class_name ArmData
extends Resource
## First-person arm configuration: skin, GLB path, and per-weapon grip offsets.

enum GripProfile { DEFAULT, MAGNUM, AUTO_RIFLE }

@export var skin_texture: String = "res://assets/viewmodel/arms/arm_albedo_pale.png"
@export var arms_glb_path: String = "res://assets/viewmodel/arms/arms.glb"
@export var magnum_grip_offset: Vector3 = Vector3(0.02, -0.12, 0.035)
@export var auto_rifle_grip_offset: Vector3 = Vector3(0.0, -0.14, 0.01)
@export var auto_rifle_foregrip_offset: Vector3 = Vector3(0.0, -0.09, -0.19)


func get_grip_offset(profile: GripProfile) -> Vector3:
	match profile:
		GripProfile.MAGNUM:
			return magnum_grip_offset
		GripProfile.AUTO_RIFLE:
			return auto_rifle_grip_offset
		_:
			return Vector3.ZERO


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if skin_texture.is_empty():
		errors.append("skin_texture must not be empty")
	if arms_glb_path.is_empty():
		errors.append("arms_glb_path must not be empty")
	if not _is_finite(magnum_grip_offset):
		errors.append("magnum_grip_offset must be finite")
	if not _is_finite(auto_rifle_grip_offset):
		errors.append("auto_rifle_grip_offset must be finite")
	if not _is_finite(auto_rifle_foregrip_offset):
		errors.append("auto_rifle_foregrip_offset must be finite")
	return errors


static func _is_finite(v: Vector3) -> bool:
	return v.is_finite()
