class_name FallCatchZone
extends Area3D
## Out-of-bounds catch volume. Call Down: the zone invokes respawn_to_spawn on
## the entering FpsController. Signal Up: player_fell notifies the world.

signal player_fell(player: FpsController)


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	var player: FpsController = body as FpsController
	if player == null:
		return
	player_fell.emit(player)
	player.respawn_to_spawn()
