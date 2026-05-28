class_name NpcTrader
extends NpcAgent
# NPC that hauls goods between nodes, responding to price differentials.
# Creates the appearance of a living market by moving supply to where demand is.

var home_node_id: String = ""
var target_node_id: String = ""
var preferred_resource_id: String = ""
var travel_ticks_remaining: int = 0
var min_profit_margin: float = 0.15  # won't haul unless profit > 15% of cargo value

enum State { IDLE, LOADING, TRAVELING, UNLOADING }
var state: State = State.IDLE

func tick(world_nodes: Dictionary) -> void:
	match state:
		State.IDLE:
			_find_trade_opportunity(world_nodes)
		State.LOADING:
			_load_cargo(world_nodes)
		State.TRAVELING:
			_travel()
		State.UNLOADING:
			_unload_cargo(world_nodes)

func _find_trade_opportunity(world_nodes: Dictionary) -> void:
	# Simple: go pick up preferred resource if there's enough at home node
	var home: WorldNode = world_nodes.get(home_node_id)
	if not home:
		return
	var available := home.inventory.get(preferred_resource_id, 0)
	if available >= 10:
		state = State.LOADING

func _load_cargo(world_nodes: Dictionary) -> void:
	var home: WorldNode = world_nodes.get(home_node_id)
	if not home:
		state = State.IDLE
		return
	var to_load := min(cargo_capacity - get_inventory_total(),
					   home.inventory.get(preferred_resource_id, 0))
	var loaded := home.take_resource(preferred_resource_id, to_load)
	_add_to_inventory(preferred_resource_id, loaded)
	travel_ticks_remaining = randi_range(3, 8)
	state = State.TRAVELING

func _travel() -> void:
	travel_ticks_remaining -= 1
	if travel_ticks_remaining <= 0:
		state = State.UNLOADING

func _unload_cargo(world_nodes: Dictionary) -> void:
	var dest: WorldNode = world_nodes.get(target_node_id)
	if not dest:
		state = State.IDLE
		return
	for resource_id in inventory.keys():
		var qty := inventory[resource_id]
		dest.add_resource(resource_id, qty)
	inventory.clear()
	state = State.IDLE
