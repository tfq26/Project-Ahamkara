class_name ShotTracer
extends RefCounted
## Static hitscan and aim-assist queries for FpsController.
## Extracted so the controller stays under the gdlint file-length budget.


static func trace(controller: FpsController) -> Dictionary:
	var result: Dictionary = {
		"hit": false,
		"end_point": Vector3.INF,
		"target_hit": false,
		"hit_position": Vector3.ZERO,
		"damage": 0.0,
		"is_crit": false,
		"killed": false,
		"shield_broken": false,
		"shield_type": -1,
		"accepted": false,
		"attack_type": DamageType.Type.MECH,
	}
	var camera: Camera3D = controller.camera
	if camera == null or not camera.is_inside_tree() or not Engine.is_in_physics_frame():
		return result

	var world: World3D = camera.get_world_3d()
	if world == null:
		return result

	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var ray_end: Vector3 = origin + forward * FpsController.FIRE_RANGE_METERS
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, ray_end)
	query.exclude = [controller.get_rid()]
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var hit: Dictionary = space_state.intersect_ray(query)
	var resolved_position: Vector3 = ray_end
	if not hit.is_empty():
		result["hit"] = true
		var hit_position: Variant = hit.get("position", ray_end)
		if hit_position is Vector3:
			resolved_position = hit_position
		result["end_point"] = resolved_position
		result["normal"] = hit["normal"]
		result["collider"] = hit["collider"]

	var shot_damage: Dictionary = _shot_damage(controller)
	var attack_type: int = int(shot_damage["attack_type"])
	result["attack_type"] = attack_type

	var collider: Object = null
	if not hit.is_empty():
		collider = hit.get("collider") as Object
	if collider is HitboxZone and controller.weapon_state != null:
		var zone: HitboxZone = collider as HitboxZone
		var hit_result: Dictionary = zone.take_hit(
			float(shot_damage["damage"]), resolved_position, attack_type
		)
		_fill_hit_result(result, hit_result, resolved_position)
		return result

	if collider is DeployableBarrier:
		var barrier: DeployableBarrier = collider as DeployableBarrier
		if barrier.is_destroyed():
			return result
		var barrier_hit: Dictionary = barrier.take_hit(
			float(shot_damage["damage"]), resolved_position, attack_type, forward
		)
		result["hit"] = true
		result["is_barrier"] = true
		result["hit_position"] = resolved_position
		result["damage"] = float(barrier_hit.get("damage_dealt", 0.0))
		return result

	if controller.aim_assist_enabled and controller.weapon_state != null:
		if controller.is_inside_tree():
			_trace_magnetism(
				controller,
				space_state,
				origin,
				forward,
				hit,
				resolved_position,
				shot_damage,
				result
			)
		if bool(result["target_hit"]):
			return result

	if hit.is_empty():
		result["end_point"] = ray_end
	return result


static func is_reticle_over_target(controller: FpsController) -> bool:
	var camera: Camera3D = controller.camera
	if camera == null or not camera.is_inside_tree() or not controller.is_inside_tree():
		return false
	var world: World3D = camera.get_world_3d()
	if world == null:
		return false
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	if space_state == null:
		return false
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var zones: Array = controller.get_tree().get_nodes_in_group("combat_hitbox")
	var best: Dictionary = (
		AimAssist
		. find_target_zone_in_cone(
			space_state,
			origin,
			forward,
			zones,
			[controller.get_rid()],
			FpsController.FIRE_RANGE_METERS,
			AimAssist.FRICTION_CONE_DEG * 0.6,
		)
	)
	return not best.is_empty()


## Per-frame reticle hover: reports the CombatTarget under the crosshair so
## its overhead bars can follow the target/damage-gated visibility rules.
static func update_reticle_target(controller: FpsController) -> void:
	var camera: Camera3D = controller.camera
	if camera == null or not camera.is_inside_tree() or not Engine.is_in_physics_frame():
		return
	var world: World3D = camera.get_world_3d()
	if world == null:
		return
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + forward * FpsController.FIRE_RANGE_METERS
	)
	query.exclude = [controller.get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	var new_target: CombatTarget = null
	if not hit.is_empty() and hit.get("collider") is HitboxZone:
		var zone: HitboxZone = hit.get("collider") as HitboxZone
		var target: CombatTarget = zone.get_target()
		if target != null and target.is_alive():
			new_target = target
	if new_target == controller._reticle_target:
		return
	if controller._reticle_target != null and is_instance_valid(controller._reticle_target):
		controller._reticle_target.set_targeted(false)
	if new_target != null:
		new_target.set_targeted(true)
	controller._reticle_target = new_target


static func update_aim_assist(controller: FpsController, delta: float) -> float:
	controller._soft_tracking_delta = Vector2.ZERO
	if not controller._last_look_was_stick:
		return 1.0
	var camera: Camera3D = controller.camera
	if camera == null or not camera.is_inside_tree() or not controller.is_inside_tree():
		return 1.0
	var world: World3D = camera.get_world_3d()
	if world == null:
		return 1.0
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var weapon_strength: float = _weapon_assist_strength(controller)
	var zones: Array = controller.get_tree().get_nodes_in_group("combat_hitbox")
	var best: Dictionary = (
		AimAssist
		. find_target_zone_in_cone(
			world.direct_space_state,
			origin,
			forward,
			zones,
			[controller.get_rid()],
			FpsController.FIRE_RANGE_METERS,
			AimAssist.FRICTION_CONE_DEG,
			weapon_strength,
			FpsController.FIRE_RANGE_METERS,
		)
	)
	if best.is_empty():
		return 1.0
	var zone: HitboxZone = best.get("zone", null) as HitboxZone
	if zone == null:
		return 1.0
	var aim_point: Vector3 = zone.get_aim_point()
	var assist_scale: float = (
		AimAssist
		. compute_assist_scale(
			weapon_strength,
			origin.distance_to(aim_point),
			FpsController.FIRE_RANGE_METERS,
		)
	)
	var angle_deg: float = AimAssist.compute_angle_deg(origin, forward, aim_point)
	controller._soft_tracking_delta = AimAssist.compute_soft_tracking_delta(
		origin,
		forward,
		aim_point,
		delta,
		AimAssist.SOFT_TRACKING_STRENGTH,
		AimAssist.FRICTION_CONE_DEG,
		assist_scale
	)
	return AimAssist.compute_reticle_friction(
		angle_deg, AimAssist.FRICTION_CONE_DEG, AimAssist.FRICTION_MIN_SCALE, assist_scale
	)


static func _trace_magnetism(
	controller: FpsController,
	space_state: PhysicsDirectSpaceState3D,
	origin: Vector3,
	forward: Vector3,
	hit: Dictionary,
	resolved_position: Vector3,
	shot_damage: Dictionary,
	result: Dictionary,
) -> void:
	var max_distance: float = FpsController.FIRE_RANGE_METERS
	if not hit.is_empty():
		max_distance = origin.distance_to(resolved_position)
	var cone_deg: float = (
		AimAssist.MAGNETISM_ADS_CONE_DEG
		if controller.is_aiming()
		else AimAssist.MAGNETISM_HIP_CONE_DEG
	)
	var weapon_strength: float = _weapon_assist_strength(controller)
	var zones: Array = controller.get_tree().get_nodes_in_group("combat_hitbox")
	var assist: Dictionary = (
		AimAssist
		. find_target_zone_in_cone(
			space_state,
			origin,
			forward,
			zones,
			[controller.get_rid()],
			max_distance,
			cone_deg,
			weapon_strength,
			FpsController.FIRE_RANGE_METERS,
		)
	)
	if assist.is_empty():
		return
	var assist_zone: HitboxZone = assist.get("zone", null) as HitboxZone
	if assist_zone == null:
		return
	var aim_point: Vector3 = assist_zone.get_aim_point()
	var assist_hit: Dictionary = assist_zone.take_hit(
		float(shot_damage["damage"]), aim_point, int(shot_damage["attack_type"])
	)
	result["hit"] = true
	result["end_point"] = aim_point
	_fill_hit_result(result, assist_hit, aim_point)


static func _weapon_assist_strength(controller: FpsController) -> float:
	if controller.weapon_state == null or controller.weapon_state.data == null:
		return 0.0
	return clampf(controller.weapon_state.data.aim_assist_strength, 0.0, 1.0)


static func _shot_damage(controller: FpsController) -> Dictionary:
	var attack_type: int = DamageType.Type.MECH
	var damage: float = 0.0
	if controller.weapon_state != null:
		attack_type = controller.weapon_state.get_active_damage_type()
		damage = controller.weapon_state.get_effective_damage()
	if attack_type == DamageType.Type.MECH:
		damage *= DamageType.MECH_FLESH_MULTIPLIER
	return {"damage": damage, "attack_type": attack_type}


static func _fill_hit_result(
	result: Dictionary, hit_result: Dictionary, hit_position: Vector3
) -> void:
	result["target_hit"] = true
	result["hit_position"] = hit_position
	result["damage"] = float(hit_result.get("damage", 0.0))
	result["is_crit"] = bool(hit_result.get("is_crit", false))
	result["killed"] = bool(hit_result.get("killed", false))
	result["shield_broken"] = bool(hit_result.get("shield_broken", false))
	result["shield_type"] = int(hit_result.get("shield_type", -1))
	result["accepted"] = bool(hit_result.get("accepted", false))
