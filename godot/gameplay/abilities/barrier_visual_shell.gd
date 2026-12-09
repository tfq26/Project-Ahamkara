class_name BarrierVisualShell
extends Node3D
## Steel frame + translucent element-tinted glass panel with staged damage
## cracks for the deployable barrier. Purely presentational: DeployableBarrier
## drives it via configure_shell(), set_deploy_progress(), update_health_ratio(),
## and hide_shell(). The barrier has no health bar of its own — damage is read
## from the cracks and glass dimming alone.

const GLASS_ALPHA_FULL: float = 0.45
const GLASS_ALPHA_BROKEN: float = 0.18
const GLASS_DEPTH_RATIO: float = 0.7
const FRAME_THICKNESS: float = 0.08
const STEEL_COLOR: Color = Color(0.55, 0.58, 0.63)
const CRACK_COLOR: Color = Color(0.04, 0.05, 0.07)
const CRACK_THICKNESS: float = 0.025
const CRACK_THRESHOLDS: Array[float] = [0.75, 0.5, 0.25]
const CRACK_ANGLES_DEG: Array[float] = [28.0, -21.0, 12.0]

var _glass_mesh: MeshInstance3D
var _frame_meshes: Array[MeshInstance3D] = []
var _crack_meshes: Array[MeshInstance3D] = []


func configure_shell(barrier_size: Vector3, element_type: int) -> void:
	_clear_children()
	var glass_color: Color = DamageType.color_for(element_type)
	_build_glass(barrier_size, glass_color)
	_build_frame(barrier_size)
	_build_cracks(barrier_size)


func set_deploy_progress(progress: float) -> void:
	# Mirrors DeployableBarrier's collision-shape rise so the wall visibly
	# grows out of the ground during deploy.
	var clamped: float = clampf(progress, 0.0, 1.0)
	scale.y = lerpf(DeployableBarrier.DEPLOY_START_SCALE_Y, 1.0, clamped)


func update_health_ratio(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	for index: int in CRACK_THRESHOLDS.size():
		if index < _crack_meshes.size():
			_crack_meshes[index].visible = clamped < CRACK_THRESHOLDS[index]
	if _glass_mesh != null:
		var mat: StandardMaterial3D = _glass_mesh.material_override as StandardMaterial3D
		if mat != null:
			var color: Color = mat.albedo_color
			var alpha: float = lerpf(GLASS_ALPHA_BROKEN, GLASS_ALPHA_FULL, clamped)
			mat.albedo_color = Color(color.r, color.g, color.b, alpha)


func hide_shell() -> void:
	visible = false


func is_shell_visible() -> bool:
	return visible


func get_glass_color() -> Color:
	if _glass_mesh == null:
		return Color.BLACK
	var mat: StandardMaterial3D = _glass_mesh.material_override as StandardMaterial3D
	if mat == null:
		return Color.BLACK
	return mat.albedo_color


func get_glass_material_alpha() -> float:
	if _glass_mesh == null:
		return 0.0
	var mat: StandardMaterial3D = _glass_mesh.material_override as StandardMaterial3D
	if mat == null:
		return 0.0
	return mat.albedo_color.a


func get_visible_crack_count() -> int:
	var count: int = 0
	for crack: MeshInstance3D in _crack_meshes:
		if crack.visible:
			count += 1
	return count


func _clear_children() -> void:
	for child: Node in get_children():
		child.queue_free()
		remove_child(child)
	_glass_mesh = null
	_frame_meshes.clear()
	_crack_meshes.clear()


func _build_glass(barrier_size: Vector3, glass_color: Color) -> void:
	_glass_mesh = MeshInstance3D.new()
	_glass_mesh.name = "GlassPanel"
	_glass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(
		barrier_size.x, barrier_size.y, maxf(barrier_size.z * GLASS_DEPTH_RATIO, 0.05)
	)
	_glass_mesh.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(glass_color.r, glass_color.g, glass_color.b, GLASS_ALPHA_FULL)
	mat.emission_enabled = true
	mat.emission = Color(glass_color.r, glass_color.g, glass_color.b, 0.35)
	mat.emission_energy_multiplier = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_mesh.material_override = mat
	add_child(_glass_mesh)


func _build_frame(barrier_size: Vector3) -> void:
	var depth: float = barrier_size.z
	var vertical: Vector3 = Vector3(FRAME_THICKNESS, barrier_size.y, depth)
	var horizontal: Vector3 = Vector3(barrier_size.x, FRAME_THICKNESS, depth)
	var half_w: float = barrier_size.x / 2.0 - FRAME_THICKNESS / 2.0
	var half_h: float = barrier_size.y / 2.0 - FRAME_THICKNESS / 2.0
	var placements: Array[Vector3] = [
		Vector3(-half_w, 0.0, 0.0),
		Vector3(half_w, 0.0, 0.0),
		Vector3(0.0, half_h, 0.0),
		Vector3(0.0, -half_h, 0.0),
	]
	var sizes: Array[Vector3] = [vertical, vertical, horizontal, horizontal]
	for index: int in placements.size():
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.name = "Frame%d" % index
		var box: BoxMesh = BoxMesh.new()
		box.size = sizes[index]
		beam.mesh = box
		beam.position = placements[index]
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = STEEL_COLOR
		mat.metallic = 0.75
		mat.roughness = 0.4
		beam.material_override = mat
		add_child(beam)
		_frame_meshes.append(beam)


func _build_cracks(barrier_size: Vector3) -> void:
	var face_z: float = barrier_size.z / 2.0 + 0.005
	for index: int in CRACK_THRESHOLDS.size():
		var crack: MeshInstance3D = MeshInstance3D.new()
		crack.name = "Crack%d" % index
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(barrier_size.x * 0.9, CRACK_THICKNESS, 0.01)
		crack.mesh = box
		crack.position = Vector3(
			(barrier_size.x * 0.1) * (1 if index % 2 == 0 else -1),
			(barrier_size.y * 0.18) * (1 if index % 2 == 0 else -1),
			face_z,
		)
		crack.rotation.z = deg_to_rad(CRACK_ANGLES_DEG[index])
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = CRACK_COLOR
		mat.emission_enabled = true
		mat.emission = Color(CRACK_COLOR.r, CRACK_COLOR.g, CRACK_COLOR.b, 1.0)
		mat.emission_energy_multiplier = 0.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		crack.material_override = mat
		crack.visible = false
		add_child(crack)
		_crack_meshes.append(crack)
