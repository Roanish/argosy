class_name NpcProducer
extends NpcAgent
# NPC that generates resources at a node each tick (mine, gas field, etc.)
# Provides the baseline supply that keeps the economy alive.

var resource_id: String = ""
var base_output: int = 5       # units produced per tick
var output_variance: float = 0.3  # +/- random variance as fraction of base

func tick(world_nodes: Dictionary) -> void:
	var node: WorldNode = world_nodes.get(current_node_id)
	if not node:
		return

	var variance := base_output * output_variance
	var output := int(base_output + randf_range(-variance, variance))
	output = max(output, 0)

	node.add_resource(resource_id, output)
