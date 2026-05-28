class_name WorldNode
extends Node3D
# Base class for all locations in the world.
# Subclass this for MineNode, FactoryNode, MarketNode, DepotNode, etc.

enum NodeType { MINE, REFINERY, FACTORY, MARKET, DEPOT }

@export var node_type: NodeType = NodeType.DEPOT
@export var display_name: String = ""
@export var storage_capacity: int = 500  # total units across all resources

var inventory: Dictionary = {}  # resource_id -> quantity

func _ready() -> void:
	EconomyManager.register_node(self)

func _exit_tree() -> void:
	EconomyManager.unregister_node(self)

func tick() -> void:
	# Override in subclasses to implement per-tick behaviour
	pass

func get_inventory_total() -> int:
	var total: int = 0
	for qty in inventory.values():
		total += qty
	return total

func has_space(quantity: int = 1) -> bool:
	return get_inventory_total() + quantity <= storage_capacity

func add_resource(resource_id: String, quantity: int) -> int:
	var space: int = storage_capacity - get_inventory_total()
	var added: int = min(quantity, space)
	inventory[resource_id] = inventory.get(resource_id, 0) + added
	return added

func take_resource(resource_id: String, quantity: int) -> int:
	var available: int = inventory.get(resource_id, 0)
	var taken: int = min(quantity, available)
	inventory[resource_id] = available - taken
	if inventory[resource_id] == 0:
		inventory.erase(resource_id)
	return taken
