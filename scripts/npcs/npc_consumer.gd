class_name NpcConsumer
extends NpcAgent
# NPC that consumes resources from a node each tick.
# Represents cities, stations, factions — creates baseline demand.
# Without consumers, supply would accumulate forever and prices would collapse.

var consumed_resources: Dictionary = {}  # resource_id -> quantity per tick
var consumption_variance: float = 0.2

func tick(world_nodes: Dictionary) -> void:
	var node: WorldNode = world_nodes.get(current_node_id)
	if not node:
		return

	for resource_id in consumed_resources:
		var base_qty: int = consumed_resources[resource_id]
		var variance := base_qty * consumption_variance
		var qty := int(base_qty + randf_range(-variance, variance))
		node.take_resource(resource_id, max(qty, 0))
