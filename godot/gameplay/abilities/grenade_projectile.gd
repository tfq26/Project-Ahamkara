class_name GrenadeProjectile
extends Node3D
## Physics-driven grenade projectile with arc, bounce, fuse, and area-of-effect
## blast damage. Accepts typed primitives in launch() — does NOT reference
## AbilityData so Wave 1a can run in parallel.

signal detonated(impact_position: Vector3, hits: Array[Dictionary])
signal self_damage_triggered(damage: float, damage_type: int)

const GRAVITY_MPS2: float = 18.0
const FLASH_DURATION_SECONDS: float = 0.22
const MIN_FALLOFF_RATIO: float = 0.35
const DIRECT_HIT_MULTIPLIER: float = 1.0
const HITBOX_GROUP: StringName = &"combat_hitbox"

var _body_mesh: MeshInstance3D = null
var _core_ring: MeshInstance3D = null
var _glow_light: OmniLight3D = null
var _explosion_flash_mesh: MeshInstance3D = null
var _explosion_light: OmniLight3D = null

var _velocity: Vector3 = Vector3.ZERO
var _max_damage: float = 120.0
var _blast_radius: float = 5.5
var _fuse_remaining: float = 1.25
var _bounce_damping: float = 0.45
var _max_bounces: int = 1
var _detonate_on_target_hit: bool = true
var _exclude_rids: Array[RID] = []
var _bounces_used: int = 0
var _detonated: bool = false
var _flash_remaining: float = 0.0
var _allows_self_damage: bool = false
var _self_damage_scale: float = 0.0
var _damage_type: int = 0
var _self_position_provider: Callable = Callable()


func _init() -> void:
	_body_mesh = _make_sphere_mesh(0.11, _dark_metal_material())
	_body_mesh.name = "BodyMesh"
	add_child(_body_mesh)

	_core_ring = _make_sphere_mesh(0.075, _cyan_amber_glow_material())
	_core_ring.name = "CoreRing"
	add_child(_core_ring)

	_glow_light = OmniLight3D.new()
	_glow_light.name = "GlowLight"
	_glow_light.light_energy = 1.8
	_glow_light.omni_range = 2.5
	_glow_light.light_color = Color(0.4, 0.9, 1.0, 1.0)
	add_child(_glow_light)

	_explosion_flash_mesh = _make_sphere_mesh(1.0, _orange_white_flash_material())
	_explosion_flash_mesh.name = "ExplosionFlashMesh"
	_explosion_flash_mesh.visible = false
	add_child(_explosion_flash_mesh)

	_explosion_light = OmniLight3D.new()
	_explosion_light.name = "ExplosionLight"
	_explosion_light.light_energy = 6.0
	_explosion_light.omni_range = 8.0
	_explosion_light.light_color = Color(1.0, 0.55, 0.15, 1.0)
	_explosion_light.visible = false
	add_child(_explosion_light)


func launch(
	origin: Vector3,
	initial_velocity: Vector3,
	max_damage: float = 120.0,
	blast_radius: float = 5.5,
	fuse_seconds: float = 1.25,
	bounce_damping: float = 0.45,
	max_bounces: int = 1,
	detonate_on_target_hit: bool = true,
	exclude_rids: Array[RID] = [],
	self_damage_config: Dictionary = {},
) -> void:
	global_position = origin
	_velocity = initial_velocity
	_max_damage = maxf(max_damage, 0.0)
	_blast_radius = maxf(blast_radius, 0.0)
	_fuse_remaining = maxf(fuse_seconds, 0.0)
	_bounce_damping = clampf(bounce_damping, 0.0, 1.0)
	_max_bounces = maxi(max_bounces, 0)
	_detonate_on_target_hit = detonate_on_target_hit
	_exclude_rids = exclude_rids.duplicate() as Array[RID]
	_allows_self_damage = bool(self_damage_config.get("allows_self_damage", false))
	_self_damage_scale = maxf(float(self_damage_config.get("self_damage_scale", 0.0)), 0.0)
	_damage_type = clampi(int(self_damage_config.get("damage_type", 0)), 0, 2)
	var provider: Variant = self_damage_config.get("self_position_provider", Callable())
	_self_position_provider = provider if provider is Callable else Callable()
	_bounces_used = 0
	_detonated = false
	_flash_remaining = 0.0
	_body_mesh.visible = true
	_core_ring.visible = true
	_glow_light.visible = true
	_explosion_flash_mesh.visible = false
	_explosion_light.visible = false
	_explosion_flash_mesh.scale = Vector3.ONE


func step_projectile(delta: float) -> void:
	if _detonated:
		_advance_flash(delta)
		return

	_fuse_remaining -= delta
	if _fuse_remaining <= 0.0:
		_detonate(global_position)
		return

	_velocity.y -= GRAVITY_MPS2 * delta
	var next_pos: Vector3 = global_position + _velocity * delta

	if is_inside_tree():
		var world: World3D = get_world_3d()
		if world != null:
			var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
			if space_state != null:
				var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					global_position, next_pos
				)
				query.exclude = _exclude_rids
				var hit: Dictionary = space_state.intersect_ray(query)
				if not hit.is_empty():
					var collider: Object = hit.get("collider") as Object
					var hit_pos: Vector3 = hit.get("position", next_pos) as Vector3
					var normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3

					if _detonate_on_target_hit and collider is HitboxZone:
						_detonate(hit_pos)
						return

					if _bounces_used < _max_bounces:
						_bounces_used += 1
						_velocity = _velocity.bounce(normal) * _bounce_damping
						global_position = hit_pos + normal * 0.12
					else:
						global_position = hit_pos + normal * 0.12
						_velocity = Vector3.ZERO
					return

	global_position = next_pos


func _physics_process(delta: float) -> void:
	step_projectile(delta)


func is_detonated() -> bool:
	return _detonated


func get_bounces_used() -> int:
	return _bounces_used


func get_velocity() -> Vector3:
	return _velocity


func get_blast_radius() -> float:
	return _blast_radius


func get_max_damage() -> float:
	return _max_damage


func get_self_damage_scale() -> float:
	return _self_damage_scale


func allows_self_damage() -> bool:
	return _allows_self_damage


func get_damage_type() -> int:
	return _damage_type


static func compute_falloff_damage(
	max_damage: float, distance: float, blast_radius: float
) -> float:
	if distance > blast_radius or blast_radius <= 0.0:
		return 0.0
	var ratio: float = clampf(distance / blast_radius, 0.0, 1.0)
	return max_damage * lerpf(1.0, MIN_FALLOFF_RATIO, ratio)


static func compute_radial_damage(
	distance_meters: float, blast_radius: float, max_damage: float, scale: float = 1.0
) -> float:
	if distance_meters > blast_radius or blast_radius <= 0.0 or scale <= 0.0:
		return 0.0
	var ratio: float = clampf(distance_meters / blast_radius, 0.0, 1.0)
	var raw: float = max_damage * lerpf(1.0, MIN_FALLOFF_RATIO, ratio)
	return raw * scale


func compute_self_damage(player_position: Vector3) -> float:
	if not _allows_self_damage or _self_damage_scale <= 0.0:
		return 0.0
	return compute_radial_damage(
		global_position.distance_to(player_position),
		_blast_radius,
		_max_damage,
		_self_damage_scale,
	)


func _detonate(center: Vector3) -> void:
	if _detonated:
		return
	_detonated = true

	_body_mesh.visible = false
	_core_ring.visible = false
	_glow_light.visible = false
	_explosion_flash_mesh.visible = true
	_explosion_light.visible = true
	_flash_remaining = FLASH_DURATION_SECONDS

	var hits: Array[Dictionary] = []
	if is_inside_tree():
		_collect_splash_hits(center, hits)

	if _allows_self_damage and _self_damage_scale > 0.0 and _self_position_provider.is_valid():
		var player_pos: Vector3 = _self_position_provider.call()
		var self_damage: float = compute_self_damage(player_pos)
		if self_damage > 0.0:
			self_damage_triggered.emit(self_damage, _damage_type)

	detonated.emit(center, hits)


func _collect_splash_hits(center: Vector3, out_hits: Array[Dictionary]) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var hitbox_nodes: Array[Node] = tree.get_nodes_in_group(HITBOX_GROUP)
	if hitbox_nodes.is_empty():
		return

	# Track hit targets by their body hitbox to avoid double-dipping.
	var hit_target_ids: Array[int] = []

	for node: Node in hitbox_nodes:
		var zone: HitboxZone = node as HitboxZone
		if zone == null:
			continue
		# Only body hitboxes (is_crit == false) for splash damage.
		if zone.is_crit:
			continue
		if not zone.is_active():
			continue

		var target_id: int = zone.get_instance_id()
		if target_id in hit_target_ids:
			continue

		var aim_point: Vector3 = zone.get_aim_point()
		var distance: float = center.distance_to(aim_point)
		var damage: float = compute_falloff_damage(_max_damage, distance, _blast_radius)
		if damage <= 0.0:
			continue

		var result: Dictionary = zone.take_hit(damage, center, _damage_type)
		if not bool(result.get("accepted", false)):
			continue

		hit_target_ids.append(target_id)
		(
			out_hits
			. append(
				{
					"hit_position": aim_point,
					"damage": damage,
					"is_crit": false,
					"killed": bool(result.get("killed", false)),
					"shield_broken": bool(result.get("shield_broken", false)),
					"shield_type": int(result.get("shield_type", -1)),
					"damage_type": _damage_type,
				}
			)
		)


func _advance_flash(delta: float) -> void:
	if not _detonated:
		return
	_flash_remaining = maxf(_flash_remaining - delta, 0.0)
	var progress: float = (
		1.0 - (_flash_remaining / FLASH_DURATION_SECONDS if FLASH_DURATION_SECONDS > 0.0 else 1.0)
	)
	var scale: float = 1.0 + progress * 4.0
	_explosion_flash_mesh.scale = Vector3(scale, scale, scale)

	var flash_material: StandardMaterial3D = (
		_explosion_flash_mesh.material_override as StandardMaterial3D
	)
	if flash_material != null:
		var alpha: float = clampf(1.0 - progress, 0.0, 1.0)
		var c: Color = flash_material.albedo_color
		c.a = alpha
		flash_material.albedo_color = c

	if _flash_remaining <= 0.0:
		if is_inside_tree():
			queue_free()


func _make_sphere_mesh(radius: float, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 16
	sphere.rings = 12
	mesh_instance.mesh = sphere
	mesh_instance.material_override = material
	return mesh_instance


func _dark_metal_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.18, 0.2, 1.0)
	metallic(mat, 0.9)
	mat.roughness = 0.35
	return mat


func _cyan_amber_glow_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.9, 0.6, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.85, 0.55, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _orange_white_flash_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.7, 0.25, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.4, 1.0)
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


static func metallic(mat: StandardMaterial3D, amount: float) -> void:
	mat.metallic = amount
	mat.metallic_specular = 0.5
