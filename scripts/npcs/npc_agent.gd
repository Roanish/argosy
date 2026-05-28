class_name NpcAgent
extends RefCounted
# Base class for all NPC economic participants.
# NPCs run on the economy tick, not the render loop.

var id: String = ""
var display_name: String = ""
var current_system_id: String = ""
var current_node_id: String = ""
var funds: float = 500.0
var inventory: Dictionary = {}   # resource_id -> quantity
var cargo_capacity: int = 100

func get_inventory_total() -> int:
	var total := 0
	for qty in inventory.values():
		total += qty
	return total

func tick(_world_nodes: Dictionary) -> void:
	# Override in subclasses. world_nodes: { node_id -> WorldNode }
	pass

func _add_to_inventory(resource_id: String, quantity: int) -> int:
	var space := cargo_capacity - get_inventory_total()
	var added := min(quantity, space)
	inventory[resource_id] = inventory.get(resource_id, 0) + added
	return added

func _take_from_inventory(resource_id: String, quantity: int) -> int:
	var available := inventory.get(resource_id, 0)
	var taken := min(quantity, available)
	inventory[resource_id] = available - taken
	if inventory[resource_id] == 0:
		inventory.erase(resource_id)
	return taken
