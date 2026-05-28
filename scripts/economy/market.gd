class_name Market
extends Node
## Supply/demand market for a single station.
##
## Time model:
##   1 economy tick  = 1 real second  (EconomyManager.TICK_INTERVAL)
##   1 "game hour"   = 30 ticks       (SAMPLE_INTERVAL)
##   History depth   = 48 game hours  (HISTORY_SAMPLES)
##
## NPC background activity keeps prices alive without player action.
## Player selling adds extra supply → prices dip, then recover as NPCs consume.

# ── Constants ─────────────────────────────────────────────────────────────────
const ELASTICITY:      float = 0.45  # price sensitivity to supply/demand ratio
const DECAY_RATE:      float = 0.92  # how quickly old supply/demand figures fade
const SPREAD:          float = 0.12  # station margin — buy 12% above, sell 12% below midpoint

const SAMPLE_INTERVAL: int   = 30    # ticks between price history samples
const HISTORY_SAMPLES: int   = 48    # samples stored (= 48 game hours)

# NPC background activity injected each tick.
# Demand slightly exceeds supply so prices trend up when the player isn't selling,
# creating a natural incentive to mine and bring prices back down.
const NPC_SUPPLY:      float = 6.0
const NPC_DEMAND:      float = 7.5
const NPC_NOISE:       float = 0.45  # ±fraction randomised each tick

# ── State ─────────────────────────────────────────────────────────────────────
var _supply:         Dictionary = {}  # resource_id -> float (decaying accumulator)
var _demand:         Dictionary = {}  # resource_id -> float (decaying accumulator)
var _price_history:  Dictionary = {}  # resource_id -> Array[float] (capped at HISTORY_SAMPLES)
var _tick_count:     int        = 0

signal price_updated(resource_id: String, new_price: float)

# ── Public API ────────────────────────────────────────────────────────────────

func get_price(resource_id: String, base_value: float) -> float:
	var supply: float = maxf(_supply.get(resource_id, 1.0), 0.01)
	var demand: float = maxf(_demand.get(resource_id, 1.0), 0.01)
	return base_value * pow(demand / supply, ELASTICITY)

func get_sell_price(resource_id: String, base_value: float) -> float:
	return get_price(resource_id, base_value) * (1.0 - SPREAD)

func get_buy_price(resource_id: String, base_value: float) -> float:
	return get_price(resource_id, base_value) * (1.0 + SPREAD)

func record_supply(resource_id: String, quantity: float) -> void:
	_supply[resource_id] = _supply.get(resource_id, 0.0) + quantity

func record_demand(resource_id: String, quantity: float) -> void:
	_demand[resource_id] = _demand.get(resource_id, 0.0) + quantity

func get_price_history(resource_id: String) -> Array:
	return _price_history.get(resource_id, [])

## Simulate HISTORY_SAMPLES worth of ticks so graphs are full from the first frame.
## Called once after the market is created, before the first real tick.
func seed_history(resources: Dictionary) -> void:
	var sim_supply: Dictionary = {}
	var sim_demand: Dictionary = {}

	for _tick in HISTORY_SAMPLES * SAMPLE_INTERVAL:
		# Decay
		for id: String in sim_supply:
			sim_supply[id] *= DECAY_RATE
		for id: String in sim_demand:
			sim_demand[id] *= DECAY_RATE

		# NPC activity
		for id: String in resources:
			sim_supply[id] = sim_supply.get(id, 0.0) + \
					NPC_SUPPLY * randf_range(1.0 - NPC_NOISE, 1.0 + NPC_NOISE)
			sim_demand[id] = sim_demand.get(id, 0.0) + \
					NPC_DEMAND * randf_range(1.0 - NPC_NOISE, 1.0 + NPC_NOISE)

		# Sample every SAMPLE_INTERVAL ticks
		if _tick % SAMPLE_INTERVAL == SAMPLE_INTERVAL - 1:
			for id: String in resources:
				var res    := resources[id] as ResourceType
				var supply := maxf(sim_supply.get(id, 1.0), 0.01)
				var demand := maxf(sim_demand.get(id, 1.0), 0.01)
				var price  := res.base_value * pow(demand / supply, ELASTICITY)
				if id not in _price_history:
					_price_history[id] = []
				_price_history[id].append(price)

	# Seed live supply/demand from the final simulated state so prices don't
	# jump on the first real tick
	for id: String in resources:
		_supply[id] = sim_supply.get(id, 1.0)
		_demand[id] = sim_demand.get(id, 1.0)

# ── Tick (called by EconomyManager every real second) ─────────────────────────

func tick(resources: Dictionary) -> void:
	_tick_count += 1

	# Decay existing supply/demand so stale figures fade out
	for id: String in _supply:
		_supply[id] *= DECAY_RATE
	for id: String in _demand:
		_demand[id] *= DECAY_RATE

	# Inject NPC background activity with per-tick noise
	for id: String in resources:
		record_supply(id, NPC_SUPPLY * randf_range(1.0 - NPC_NOISE, 1.0 + NPC_NOISE))
		record_demand(id, NPC_DEMAND * randf_range(1.0 - NPC_NOISE, 1.0 + NPC_NOISE))

	# Sample price history once per game hour; emit on every tick for live display
	var do_sample: bool = (_tick_count % SAMPLE_INTERVAL == 0)
	for id: String in resources:
		var res  := resources[id] as ResourceType
		var price: float = get_price(id, res.base_value)
		if do_sample:
			if id not in _price_history:
				_price_history[id] = []
			_price_history[id].append(price)
			if _price_history[id].size() > HISTORY_SAMPLES:
				_price_history[id].pop_front()
		price_updated.emit(id, price)
