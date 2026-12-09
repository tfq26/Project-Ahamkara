class_name HazardLink
extends RefCounted
## Connects HazardPad signals to a controller receiver without parent chains.
## Connections target the receiver object directly so Godot auto-disconnects
## them when the receiver is freed (no stale-callable errors in tests).

const GROUP: StringName = &"hazards"


static func bind_tree(
	tree: SceneTree,
	receiver: Object,
	node_added_method: StringName,
	tick_method: StringName,
) -> void:
	if tree == null or receiver == null:
		return
	for node: Node in tree.get_nodes_in_group(GROUP):
		bind_node(node, receiver, tick_method)
	var node_added_callback: Callable = Callable(receiver, node_added_method)
	if not tree.node_added.is_connected(node_added_callback):
		tree.node_added.connect(node_added_callback)


static func bind_node(node: Node, receiver: Object, tick_method: StringName) -> void:
	var hazard: HazardPad = node as HazardPad
	if hazard == null or receiver == null:
		return
	var tick_callback: Callable = Callable(receiver, tick_method)
	if not hazard.hazard_tick.is_connected(tick_callback):
		hazard.hazard_tick.connect(tick_callback)
