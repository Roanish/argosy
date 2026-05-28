extends Node
# Drives the economy simulation - the heartbeat of the game

const TICK_INTERVAL: float = 1.0  # real seconds per game tick

var _tick_timer:  float = 0.0
var _world_nodes: Array = []
var _markets:     Array = []  # Array[Market]

signal tick_processed(tick_number: int)

func _process(delta: float) -> void:
	_tick_timer += delta
	if _tick_timer >= TICK_INTERVAL:
		_tick_timer -= TICK_INTERVAL
		_run_tick()

func _run_tick() -> void:
	GameState.tick_count += 1
	GameState.game_time += TICK_INTERVAL

	for node in _world_nodes:
		node.tick()

	var resources := GameState.resource_registry
	for market: Market in _markets:
		market.tick(resources)

	tick_processed.emit(GameState.tick_count)

func register_node(world_node: Node) -> void:
	if world_node not in _world_nodes:
		_world_nodes.append(world_node)

func unregister_node(world_node: Node) -> void:
	_world_nodes.erase(world_node)

func register_market(market: Market) -> void:
	if market not in _markets:
		_markets.append(market)

func unregister_market(market: Market) -> void:
	_markets.erase(market)
