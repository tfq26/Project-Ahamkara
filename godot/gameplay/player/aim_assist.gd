class_name AimAssist
extends RefCounted
## Destiny-style aim assist: bullet magnetism, reticle friction, and soft
## tracking toward crit zones. All methods are static and pure math — no
## scene-tree dependencies beyond a PhysicsDirectSpaceState3D argument.

## Maximum off-angle (degrees) for bullet magnetism while hip-firing.
const MAGNETISM_HIP_CONE_DEG: float = 1.8
## Maximum off-angle (degrees) for bullet magnetism while ADS.
const MAGNETISM_ADS_CONE_DEG: float = 2.4
## Reticle friction cone half-angle in degrees (full speed reduction inside).
const FRICTION_CONE_DEG: float = 5.5
## Minimum scale of reticle friction at 0° (lower = stickier).
const FRICTION_MIN_SCALE: float = 0.45
## Bonus degrees added to a crit zone's angle for candidate selection,
## making crit zones slightly preferred.
const CRIT_PREFER_BONUS_DEG: float = 0.45


static func compute_angle_deg(origin: Vector3, forward: Vector3, target_point: Vector3) -> float:
	## Returns the angle in degrees between forward (must be unit-length) and
	## the direction from origin to target_point.
	var to_target: Vector3 = (target_point - origin).normalized()
	var dot: float = clampf(forward.dot(to_target), -1.0, 1.0)
	return rad_to_deg(acos(dot))


static func compute_reticle_friction(
	angle_deg: float,
	cone_deg: float = FRICTION_CONE_DEG,
	min_scale: float = FRICTION_MIN_SCALE,
) -> float:
	## Returns a multiplier in [min_scale, 1.0] based on angle_deg.
	## 0° -> min_scale (maximum stickiness), >= cone_deg -> 1.0 (no friction).
	if angle_deg <= 0.0:
		return min_scale
	if angle_deg >= cone_deg:
		return 1.0
	var t: float = angle_deg / cone_deg  # 0..1
	return lerpf(min_scale, 1.0, t)


static func select_best_magnetism_candidate(
	origin: Vector3,
	forward: Vector3,
	candidates: Array[Dictionary],
	max_cone_deg: float,
) -> Dictionary:
	## Picks the best candidate within max_cone_deg. Each candidate must have:
	##   point: Vector3
	##   is_crit: bool
	##   zone: Object
	## Crit zones get CRIT_PREFER_BONUS_DEG effectively shrinking their angle.
	## Returns an empty Dictionary if no candidate is within the cone.
	var best_angle: float = INF
	var best_candidate: Dictionary = {}

	for candidate: Dictionary in candidates:
		var point: Vector3 = candidate.get("point", Vector3.INF)
		if point == Vector3.INF:
			continue
		var raw_angle: float = compute_angle_deg(origin, forward, point)
		var effective_angle: float = raw_angle
		if bool(candidate.get("is_crit", false)):
			effective_angle = maxf(raw_angle - CRIT_PREFER_BONUS_DEG, 0.0)

		if effective_angle > max_cone_deg:
			continue
		if effective_angle < best_angle:
			best_angle = effective_angle
			best_candidate = candidate

	return best_candidate


static func compute_soft_tracking_delta(
	origin: Vector3,
	forward: Vector3,
	target_point: Vector3,
	delta: float,
	strength: float = 2.2,
	max_cone_deg: float = FRICTION_CONE_DEG,
) -> Vector2:
	## Returns a small Vector2(yaw_rad, pitch_rad) that gently pulls the
	## aim toward target_point when inside max_cone_deg. Returns Vector2.ZERO
	## when the target is outside the cone.
	var angle_deg: float = compute_angle_deg(origin, forward, target_point)
	if angle_deg > max_cone_deg:
		return Vector2.ZERO

	var to_target: Vector3 = (target_point - origin).normalized()

	# Decompose forward into pitch/yaw basis for a gentle pull
	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	var up: Vector3 = right.cross(forward).normalized()

	var lateral_dot: float = to_target.dot(right)
	var vertical_dot: float = to_target.dot(up)

	# The pull strength is scaled by how far off-center we are (quadratic ease-in)
	var t: float = clampf(angle_deg / max_cone_deg, 0.0, 1.0)
	var pull: float = t * strength * delta

	# yaw is rotation around Y (Vector3.UP), pitch is around right axis
	# lateral_dot positive = target is to the right -> negative yaw rotation
	var yaw_delta: float = -lateral_dot * pull
	# vertical_dot positive = target is above -> negative pitch rotation
	var pitch_delta: float = -vertical_dot * pull

	return Vector2(yaw_delta, pitch_delta)


static func find_target_zone_in_cone(
	space_state: PhysicsDirectSpaceState3D,
	origin: Vector3,
	forward: Vector3,
	zones: Array,
	exclude_rids: Array[RID],
	max_range: float,
	max_cone_deg: float,
) -> Dictionary:
	## Queries alive HitboxZone nodes. For each zone within max_range and
	## max_cone_deg we raycast to verify line-of-sight (excluding exclude_rids).
	## Returns the best zone as {"zone": HitboxZone, "hit_position": Vector3,
	## "angle_deg": float} or an empty Dictionary.
	var candidates: Array[Dictionary] = []

	for zone_variant: Node in zones:
		if not is_instance_valid(zone_variant):
			continue
		var zone: HitboxZone = zone_variant as HitboxZone
		if zone == null or not zone.is_active():
			continue
		var zone_pos: Vector3 = zone.get_aim_point()
		var angle_deg: float = compute_angle_deg(origin, forward, zone_pos)
		if angle_deg > max_cone_deg:
			continue
		var dist: float = origin.distance_to(zone_pos)
		if dist > max_range:
			continue

		# Raycast for line-of-sight
		var ray_query: PhysicsRayQueryParameters3D = (
			PhysicsRayQueryParameters3D
			. create(
				origin,
				zone_pos,
			)
		)
		ray_query.exclude = exclude_rids
		var result: Dictionary = space_state.intersect_ray(ray_query)
		if not result.is_empty():
			var collider: Object = result.get("collider", null)
			var collider_node: Node = collider as Node
			# We hit something — check if it's the zone or one of its children.
			if (
				collider_node != null
				and (collider_node == zone or zone.is_ancestor_of(collider_node))
			):
				(
					candidates
					. append(
						{
							"zone": zone,
							"hit_position": result.get("position", zone_pos) as Vector3,
							"point": zone_pos,
							"is_crit": zone.is_crit,
							"angle_deg": angle_deg,
						}
					)
				)
		elif dist <= 0.5:
			# No obstacle — only trust a clear ray at point-blank range. Beyond
			# that, an empty ray usually means the aim point missed the collider.
			(
				candidates
				. append(
					{
						"zone": zone,
						"hit_position": zone_pos,
						"point": zone_pos,
						"is_crit": zone.is_crit,
						"angle_deg": angle_deg,
					}
				)
			)

	if candidates.is_empty():
		return {}

	var best: Dictionary = select_best_magnetism_candidate(
		origin,
		forward,
		candidates,
		max_cone_deg,
	)
	if best.is_empty():
		return {}
	return {
		"zone": best.get("zone", null),
		"hit_position": best.get("hit_position", Vector3.ZERO),
		"angle_deg": best.get("angle_deg", 0.0),
	}
