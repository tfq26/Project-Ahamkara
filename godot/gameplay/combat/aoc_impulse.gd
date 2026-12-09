class_name AocImpulse
extends RefCounted
## Pure horizontal impulse math for Doppler shield charge-and-pop knockback.
## All distances are measured on the XZ plane so vertical hit height does not
## change the shove. Coincident positions return zero to stay normalized-safe.

const FULL_IMPULSE_MPS: float = 7.0
const FULL_RADIUS_M: float = 4.0
const CUTOFF_RADIUS_M: float = 5.0
const CHARGE_NUDGE_MPS: float = 1.2
const CHARGE_RADIUS_M: float = 5.0
const MIN_DISTANCE_M: float = 0.0001


static func compute_impulse(
	player_position: Vector3,
	origin: Vector3,
	full_impulse_mps: float = FULL_IMPULSE_MPS,
	full_radius_m: float = FULL_RADIUS_M,
	cutoff_radius_m: float = CUTOFF_RADIUS_M,
) -> Vector3:
	var offset: Vector3 = _flat_offset(player_position, origin)
	var distance: float = offset.length()
	if distance <= MIN_DISTANCE_M:
		return Vector3.ZERO
	var cutoff: float = maxf(cutoff_radius_m, 0.0)
	if cutoff <= 0.0 or distance > cutoff or full_impulse_mps <= 0.0:
		return Vector3.ZERO
	var full_radius: float = clampf(full_radius_m, 0.0, cutoff)
	var strength: float = full_impulse_mps
	if distance > full_radius:
		var falloff_span: float = cutoff - full_radius
		if falloff_span <= MIN_DISTANCE_M:
			return Vector3.ZERO
		strength *= clampf((cutoff - distance) / falloff_span, 0.0, 1.0)
	return offset / distance * strength


static func compute_charge_nudge(
	player_position: Vector3,
	origin: Vector3,
	attack_type: int,
	shield_broken: bool,
) -> Vector3:
	if shield_broken:
		return compute_impulse(player_position, origin)
	if attack_type != DamageType.Type.DOPPLER:
		return Vector3.ZERO
	return compute_impulse(
		player_position,
		origin,
		CHARGE_NUDGE_MPS,
		CHARGE_RADIUS_M,
		CHARGE_RADIUS_M,
	)


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return _flat_offset(a, b).length()


static func flat_direction_away(from_position: Vector3, origin: Vector3) -> Vector3:
	var offset: Vector3 = _flat_offset(from_position, origin)
	var distance: float = offset.length()
	if distance <= MIN_DISTANCE_M:
		return Vector3.ZERO
	return offset / distance


static func _flat_offset(from_position: Vector3, origin: Vector3) -> Vector3:
	return Vector3(from_position.x - origin.x, 0.0, from_position.z - origin.z)
