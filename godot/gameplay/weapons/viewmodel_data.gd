class_name ViewmodelData
extends Resource
## Tunable first-person weapon viewmodel motion, recoil, and reload feel.

@export var hip_position: Vector3 = Vector3(0.14, -0.125, -0.25)
@export var recoil_kick_back: float = 0.032
@export var recoil_kick_up_deg: float = 9.0
@export var recoil_recovery_speed: float = 16.0
@export var slide_blowback_distance: float = 0.035
@export var slide_return_speed: float = 22.0
@export var camera_kick_deg: float = 1.0
@export var camera_kick_recovery_speed: float = 14.0
@export var reload_offset: Vector3 = Vector3(-0.045, -0.085, 0.02)
@export var reload_tilt_deg: Vector3 = Vector3(-18.0, 12.0, 28.0)
@export var reload_blend_speed: float = 11.0
@export var muzzle_flash_seconds: float = 0.045
@export var tracer_seconds: float = 0.07
@export var sway_amount: float = 0.010
@export var sway_max: float = 0.022
@export var sway_smooth: float = 12.0
@export var bob_amplitude: Vector2 = Vector2(0.005, 0.004)
@export var bob_frequency: float = 10.5
@export var idle_breath_amplitude: float = 0.0018
@export var ads_position: Vector3 = Vector3(0.0, -0.07, -0.17)
@export var ads_blend_speed: float = 14.0
@export var ads_fov_zoom_factor: float = 1.35
@export var ads_recoil_scale: float = 0.6
@export var ads_sway_scale: float = 0.35
@export var ads_bob_scale: float = 0.3


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if recoil_recovery_speed <= 0.0:
		errors.append("recoil_recovery_speed must be > 0")
	if slide_return_speed <= 0.0:
		errors.append("slide_return_speed must be > 0")
	if camera_kick_recovery_speed <= 0.0:
		errors.append("camera_kick_recovery_speed must be > 0")
	if reload_blend_speed <= 0.0:
		errors.append("reload_blend_speed must be > 0")
	if muzzle_flash_seconds <= 0.0:
		errors.append("muzzle_flash_seconds must be > 0")
	if tracer_seconds <= 0.0:
		errors.append("tracer_seconds must be > 0")
	if sway_smooth <= 0.0:
		errors.append("sway_smooth must be > 0")
	if bob_frequency <= 0.0:
		errors.append("bob_frequency must be > 0")
	if recoil_kick_back < 0.0:
		errors.append("recoil_kick_back must be >= 0")
	if recoil_kick_up_deg < 0.0:
		errors.append("recoil_kick_up_deg must be >= 0")
	if slide_blowback_distance < 0.0:
		errors.append("slide_blowback_distance must be >= 0")
	if camera_kick_deg < 0.0:
		errors.append("camera_kick_deg must be >= 0")
	if sway_amount < 0.0:
		errors.append("sway_amount must be >= 0")
	if sway_max < 0.0:
		errors.append("sway_max must be >= 0")
	if bob_amplitude.x < 0.0 or bob_amplitude.y < 0.0:
		errors.append("bob_amplitude components must be >= 0")
	if idle_breath_amplitude < 0.0:
		errors.append("idle_breath_amplitude must be >= 0")
	if ads_blend_speed <= 0.0:
		errors.append("ads_blend_speed must be > 0")
	if ads_fov_zoom_factor < 1.0:
		errors.append("ads_fov_zoom_factor must be >= 1.0")
	if ads_recoil_scale < 0.0 or ads_recoil_scale > 1.0:
		errors.append("ads_recoil_scale must be within 0.0..1.0")
	if ads_sway_scale < 0.0 or ads_sway_scale > 1.0:
		errors.append("ads_sway_scale must be within 0.0..1.0")
	if ads_bob_scale < 0.0 or ads_bob_scale > 1.0:
		errors.append("ads_bob_scale must be within 0.0..1.0")
	return errors
