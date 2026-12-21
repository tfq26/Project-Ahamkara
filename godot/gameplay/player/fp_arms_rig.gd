class_name FpArmsRig
extends Node3D
## Standalone first-person arms anchored to the camera. Holds the GLB bind pose
## unless the asset ships an idle animation, and renders on the viewmodel layer.
## Call Down only: the controller sets visibility; the rig reads no weapon state.

const CAMERA_ANCHOR: Vector3 = Vector3(0.02, -0.12, 0.035)
const IDLE_ANIMATION_TOKEN: String = "idle"


func _ready() -> void:
	position = CAMERA_ANCHOR
	_apply_viewmodel_layer()
	_play_idle_if_shipped()


func set_arms_visible(should_show: bool) -> void:
	visible = should_show


func _apply_viewmodel_layer() -> void:
	var meshes: Array[Node] = find_children("*", "MeshInstance3D", true, false)
	for mesh_node: Node in meshes:
		var mesh: MeshInstance3D = mesh_node as MeshInstance3D
		if mesh == null:
			continue
		mesh.layers = 1 << (PlayerRig.VIEWMODEL_RENDER_LAYER - 1)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _play_idle_if_shipped() -> void:
	var players: Array[Node] = find_children("*", "AnimationPlayer", true, false)
	for player_node: Node in players:
		var player: AnimationPlayer = player_node as AnimationPlayer
		if player == null:
			continue
		var idle_name: StringName = _find_idle_animation(player)
		if idle_name == &"":
			continue
		var animation: Animation = player.get_animation(idle_name)
		if animation != null:
			animation.loop_mode = Animation.LOOP_LINEAR
		player.play(idle_name)
		return


func _find_idle_animation(player: AnimationPlayer) -> StringName:
	for animation_name: String in player.get_animation_list():
		if animation_name.to_lower().contains(IDLE_ANIMATION_TOKEN):
			return StringName(animation_name)
	return &""
