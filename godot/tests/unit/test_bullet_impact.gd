extends GutTest

const EFFECT: PackedScene = preload("res://scenes/effects/bullet_impact.tscn")

var impacts: BulletImpact
var shot: Dictionary


func before_each() -> void:
	impacts = EFFECT.instantiate() as BulletImpact
	add_child_autofree(impacts)
	shot = {
		"hit": true,
		"collider": autofree(StaticBody3D.new()),
		"end_point": Vector3.ONE,
		"normal": Vector3.UP
	}


func test_world_marks_face_outward() -> void:
	impacts.spawn(shot, DamageType.Type.MECH)
	assert_eq(impacts.marks.size(), 1)
	assert_almost_eq(impacts.marks[0].basis.z, Vector3.UP, Vector3.ONE * 0.001)
	assert_lt(impacts.marks[0].position.distance_to(Vector3.ONE), 0.005)
	shot.collider = autofree(CSGBox3D.new())
	shot.normal = Vector3.LEFT
	impacts.spawn(shot, DamageType.Type.MECH)
	assert_almost_eq(impacts.marks[1].basis.z, Vector3.LEFT, Vector3.ONE * 0.001)


func test_miss_and_redirected_hit_leave_no_marks() -> void:
	shot.hit = false
	impacts.spawn(shot, DamageType.Type.MECH)
	shot.hit = true
	shot.target_hit = true
	impacts.spawn(shot, DamageType.Type.MECH)
	assert_eq(impacts.marks.size(), 0)


func test_combat_bodies_leave_no_marks() -> void:
	for body: Node in [HitboxZone.new(), CombatTarget.new(), DeployableBarrier.new()]:
		shot.collider = autofree(body)
		impacts.spawn(shot, DamageType.Type.MECH)
	assert_eq(impacts.marks.size(), 0)


func test_fades_during_final_two_seconds() -> void:
	impacts.spawn(shot, DamageType.Type.MECH)
	var mark: BulletImpact.Mark = impacts.marks[0]
	impacts._process(10.0)
	assert_eq(mark.material.albedo_color.a, 1.0)
	impacts._process(1.0)
	assert_eq(mark.material.albedo_color.a, 0.5)
	impacts._process(1.0)
	assert_true(mark.is_queued_for_deletion())
	assert_eq(impacts.marks.size(), 0)


func test_overflow_fades_oldest_before_reusing_slot() -> void:
	for i: int in range(50):
		impacts.spawn(shot, DamageType.Type.MECH)
	var oldest: BulletImpact.Mark = impacts.marks[0]
	shot.end_point = Vector3.RIGHT * 3
	var second: BulletImpact = EFFECT.instantiate() as BulletImpact
	add_child_autofree(second)
	second.spawn(shot, DamageType.Type.MECH)
	assert_eq(second.marks.size(), 0)
	assert_eq(impacts.marks.size(), 50)
	impacts._process(impacts.data.eviction * 0.5)
	assert_almost_eq(oldest.material.albedo_color.a, 0.5, 0.001)
	assert_eq(impacts.marks[1].material.albedo_color.a, 1.0)
	impacts._process(impacts.data.eviction)
	assert_eq(impacts.marks.size(), 50)
	assert_eq(impacts.marks.back(), oldest)
	assert_eq(oldest.position.x, 3.0)


func test_sparks_use_shield_tints() -> void:
	impacts.spawn(shot, DamageType.Type.MECH)
	impacts.spawn(shot, DamageType.Type.PHOTON)
	impacts.spawn(shot, DamageType.Type.DOPPLER)
	assert_eq(impacts._sparks[0].color, ShieldShellVisual.MECH_COLOR)
	assert_eq(impacts._sparks[1].color, ShieldShellVisual.PHOTON_COLOR)
	assert_eq(impacts._sparks[2].color, ShieldShellVisual.DOPPLER_COLOR)
	assert_eq(impacts._dust[0].color, impacts._dust[2].color)
