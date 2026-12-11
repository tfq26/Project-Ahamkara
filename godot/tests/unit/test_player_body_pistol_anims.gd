extends GutTest

const PLAYER_SCENES: Array[String] = [
	"res://scenes/maps/caligo_surface.tscn",
	"res://scenes/qa/combat_yard.tscn",
	"res://scenes/qa/combat_gym.tscn",
]


func test_player_scenes_do_not_contain_capsule_visuals() -> void:
	for scene_path: String in PLAYER_SCENES:
		var packed_scene: PackedScene = load(scene_path) as PackedScene
		var scene_root: Node = packed_scene.instantiate()
		var player_mesh: MeshInstance3D = (
			scene_root.get_node_or_null("Player/MeshInstance3D") as MeshInstance3D
		)
		assert_false(
			player_mesh != null and player_mesh.mesh is CapsuleMesh,
			"%s should not show the player capsule" % scene_path
		)
		scene_root.free()


func test_player_rig_maps_pistol_states_to_animations() -> void:
	var rig: PlayerRig = PlayerRig.new()
	assert_eq(rig.call("animation_for_state", &"holding"), &"Pistol_Idle")
	assert_eq(rig.call("animation_for_state", &"aiming"), &"Pistol_Aim_Neutral")
	assert_eq(rig.call("animation_for_state", &"shot"), &"Pistol_Shoot")
	assert_eq(rig.call("animation_for_state", &"reload"), &"Pistol_Reload")
	rig.free()
