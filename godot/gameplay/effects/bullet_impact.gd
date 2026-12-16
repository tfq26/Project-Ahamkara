class_name BulletImpact
extends Node3D
## World-space marks and short particle bursts shared by both weapon slots.

const TINTS: Array[Color] = [
	ShieldShellVisual.MECH_COLOR, ShieldShellVisual.PHOTON_COLOR, ShieldShellVisual.DOPPLER_COLOR
]

@export var data: BulletImpactData
@export var ink: StandardMaterial3D

var marks: Array[Mark] = []
var _pending: Array[Transform3D] = []
var _dust: Array[CPUParticles3D] = []
var _sparks: Array[CPUParticles3D] = []
var _slot: int = 0
var _world_group: StringName
var _quad: QuadMesh = QuadMesh.new()


class Mark:
	extends MeshInstance3D
	var remaining: float
	var speed: float = 1.0
	var material: StandardMaterial3D


func _ready() -> void:
	_world_group = StringName("bullet_impacts_%d" % get_world_3d().get_instance_id())
	add_to_group(_world_group)
	_quad.size = Vector2.ONE * data.diameter
	for sparks: bool in [false, true]:
		var mesh: QuadMesh = _particle_mesh(sparks)
		var pool: Array[CPUParticles3D] = _sparks if sparks else _dust
		for i: int in range(8):
			var particles: CPUParticles3D = _emitter(sparks, mesh)
			add_child(particles)
			pool.append(particles)
	set_process(false)


func spawn(shot: Dictionary, element: int) -> void:
	if not shot.get("hit", false) or shot.get("target_hit", false):
		return
	var body: Object = shot.get("collider") as Object
	if body is HitboxZone or body is DeployableBarrier or body is CombatTarget:
		return
	if not (body is PhysicsBody3D or body is CSGShape3D):
		return
	var normal: Vector3 = shot.get("normal", Vector3.ZERO)
	if normal.is_zero_approx():
		return
	var point: Vector3 = shot["end_point"]
	var pose: Transform3D = Transform3D(
		Basis(Quaternion(Vector3.BACK, normal)), point + normal * data.offset
	)
	_sparks[_slot].color = TINTS[element]
	for burst: CPUParticles3D in [_dust[_slot], _sparks[_slot]]:
		burst.transform = pose
		burst.restart()
	_slot = (_slot + 1) % _sparks.size()
	# All rigs in the same world use one chronological queue.
	var owner_pool: BulletImpact = get_tree().get_first_node_in_group(_world_group) as BulletImpact
	owner_pool._queue_mark(pose)


func _queue_mark(pose: Transform3D) -> void:
	if marks.size() < data.capacity:
		var mark: Mark = Mark.new()
		mark.mesh = _quad
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.material = ink.duplicate() as StandardMaterial3D
		mark.material_override = mark.material
		add_child(mark)
		_place(mark, pose)
	elif _pending.size() < data.capacity:
		# Reserve the oldest slot while it fades, preserving its current opacity.
		var oldest: Mark = marks[_pending.size()]
		oldest.remaining = minf(oldest.remaining, data.fade)
		oldest.speed = data.fade / data.eviction
		_pending.append(pose)
	set_process(true)


func _place(mark: Mark, pose: Transform3D) -> void:
	mark.transform = pose
	mark.remaining = data.lifetime
	mark.speed = 1.0
	mark.material.albedo_color = Color.WHITE
	marks.append(mark)


func _process(delta: float) -> void:
	for mark: Mark in marks:
		mark.remaining -= delta * mark.speed
		if mark.remaining < data.fade:
			mark.material.albedo_color.a = maxf(mark.remaining / data.fade, 0.0)
	while not marks.is_empty() and marks.front().remaining <= 0.0:
		var expired: Mark = marks.pop_front()
		if _pending.is_empty():
			expired.queue_free()
		else:
			_place(expired, _pending.pop_front())
	set_process(not marks.is_empty())


func _emitter(sparks: bool, mesh: QuadMesh) -> CPUParticles3D:
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.color = Color(0.58, 0.55, 0.51, 0.32)
	particles.emitting = false
	particles.one_shot = true
	particles.amount = 6 if sparks else 3
	particles.lifetime = data.spark_time if sparks else data.dust_time
	particles.explosiveness = 1.0
	particles.initial_velocity_max = 2.6 if sparks else 0.55
	particles.initial_velocity_min = particles.initial_velocity_max * 0.4
	particles.direction = Vector3.BACK
	particles.spread = 65.0
	particles.gravity = Vector3.DOWN * 5.0 if sparks else Vector3.UP * 0.4
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.mesh = mesh
	particles.color_ramp = Gradient.new()
	particles.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	return particles


func _particle_mesh(sparks: bool) -> QuadMesh:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2.ONE * (data.spark_size if sparks else data.dust_size)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var texture: GradientTexture2D = ink.albedo_texture.duplicate() as GradientTexture2D
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	material.albedo_texture = texture
	mesh.material = material
	return mesh
