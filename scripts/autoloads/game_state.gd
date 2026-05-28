extends Node
# Global game state - accessible anywhere as GameState.xxx

# ── Resource registry ──────────────────────────────────────────────────────────
var resource_registry: Dictionary = {}   # id -> ResourceType

# ── Module registry ────────────────────────────────────────────────────────────
var module_registry:   Dictionary = {}   # id -> ShipModule
var installed_modules: Array[String] = []

signal module_installed(module_id: String)

func _ready() -> void:
	_load_resource_definitions()
	_seed_module_catalogue()

# ── Resource definitions ───────────────────────────────────────────────────────

func _load_resource_definitions() -> void:
	var dir := DirAccess.open("res://data/resources/")
	if dir:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if fname.ends_with(".tres"):
				var res := load("res://data/resources/" + fname) as ResourceType
				if res:
					resource_registry[res.id] = res
			fname = dir.get_next()

	_ensure_fallback("titanium_ore", "Titanium Ore", Color(0.45, 0.75, 1.00), 4.0)
	_ensure_fallback("iridium_ore",  "Iridium Ore",  Color(0.70, 0.45, 1.00), 115.0)

func _ensure_fallback(id: String, display: String, color: Color, base_value: float = 1.0, spawn_weight: float = 1.0) -> void:
	if resource_registry.has(id):
		return
	var r := ResourceType.new()
	r.id           = id
	r.display_name = display
	r.color        = color
	r.base_value   = base_value
	r.spawn_weight = spawn_weight
	resource_registry[id] = r

func pick_random_resource() -> String:
	var total: float = 0.0
	for id: String in resource_registry:
		var r := resource_registry[id] as ResourceType
		total += r.spawn_weight / maxf(r.base_value, 0.001)
	var roll := randf() * total
	var cumulative: float = 0.0
	for id: String in resource_registry:
		var r := resource_registry[id] as ResourceType
		cumulative += r.spawn_weight / maxf(r.base_value, 0.001)
		if roll < cumulative:
			return id
	return resource_registry.keys().back()

func get_resource_color(resource_id: String) -> Color:
	var r := resource_registry.get(resource_id) as ResourceType
	return r.color if r else Color.WHITE

# ── Module catalogue ───────────────────────────────────────────────────────────

func _seed_module_catalogue() -> void:
	# Speed / Piloting
	_add_module("thruster_mk1",    "Thruster Mk.I",         "speed",  85.0,
		"+25 thrust — accelerates faster",
		25.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	_add_module("stabiliser_mk1",  "Stabiliser Mk.I",       "speed",  65.0,
		"+0.5 rotation speed — tighter turns",
		0.0, 0.0, 0.5, 0.0, 0.0, 0.0, 0.0)
	_add_module("overdrive_mk1",   "Overdrive Mk.I",        "speed", 180.0,
		"+80 max speed — raises velocity ceiling",
		0.0, 80.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	_add_module("dampener_mk1",    "Dampener Mk.I",         "speed",  70.0,
		"+60 brake force — stops faster",
		0.0, 0.0, 0.0, 60.0, 0.0, 0.0, 0.0)

	# Mining
	_add_module("beam_amp_mk1",    "Beam Amplifier Mk.I",   "mining", 130.0,
		"+5 mining rate — harvests 42% faster",
		0.0, 0.0, 0.0, 0.0, 5.0, 0.0, 0.0)
	_add_module("beam_ext_mk1",    "Beam Extender Mk.I",    "mining", 155.0,
		"+40 beam range — mine from further away",
		0.0, 0.0, 0.0, 0.0, 0.0, 40.0, 0.0)

	# Cargo
	_add_module("cargo_bay_mk1",   "Cargo Bay Mk.I",        "cargo", 200.0,
		"+500 kg hold capacity",
		0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 500.0)
	_add_module("cargo_bay_mk2",   "Cargo Bay Mk.II",       "cargo", 480.0,
		"+1200 kg hold capacity",
		0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1200.0)

func _add_module(id: String, display: String, category: String, cost: float,
		description: String,
		d_thrust: float, d_speed: float, d_rot: float, d_damp: float,
		d_rate: float, d_range: float, d_cargo: float) -> void:
	var m := ShipModule.new()
	m.id                   = id
	m.display_name         = display
	m.category             = category
	m.cost                 = cost
	m.description          = description
	m.delta_thrust         = d_thrust
	m.delta_max_speed      = d_speed
	m.delta_rotation_speed = d_rot
	m.delta_damper_force   = d_damp
	m.delta_mining_rate    = d_rate
	m.delta_beam_range     = d_range
	m.delta_cargo_capacity = d_cargo
	module_registry[id] = m

## Purchase and install a module. Returns false if already installed or can't afford.
func install_module(id: String) -> bool:
	if installed_modules.has(id):
		return false
	var m := module_registry.get(id) as ShipModule
	if m == null:
		return false
	if not spend_funds(m.cost):
		return false
	installed_modules.append(id)
	cargo_capacity += m.delta_cargo_capacity
	module_installed.emit(id)
	return true

func is_module_installed(id: String) -> bool:
	return installed_modules.has(id)

# ── Player state ───────────────────────────────────────────────────────────────

var player_funds:     float      = 1000.0
var player_inventory: Dictionary = {}
var owned_nodes:      Array      = []
var tick_count:       int        = 0
var game_time:        float      = 0.0
var cargo_capacity:   float      = 1000.0

const RESOURCE_WEIGHTS: Dictionary = {
	"titanium_ore": 1.0,
	"iridium_ore":  1.0,
}

signal funds_changed(new_amount: float)
signal inventory_changed(resource_id: String, new_quantity: int)

func get_cargo_used() -> float:
	var total: float = 0.0
	for res_id in player_inventory:
		total += player_inventory[res_id] * RESOURCE_WEIGHTS.get(res_id, 1.0)
	return total

func get_cargo_space() -> float:
	return cargo_capacity - get_cargo_used()

func add_funds(amount: float) -> void:
	player_funds += amount
	funds_changed.emit(player_funds)

func spend_funds(amount: float) -> bool:
	if player_funds < amount:
		return false
	player_funds -= amount
	funds_changed.emit(player_funds)
	return true

func add_to_inventory(resource_id: String, quantity: int) -> void:
	var weight_per: float = RESOURCE_WEIGHTS.get(resource_id, 1.0)
	var addable: int      = int(get_cargo_space() / weight_per)
	var actual: int       = mini(quantity, addable)
	if actual <= 0:
		return
	player_inventory[resource_id] = player_inventory.get(resource_id, 0) + actual
	inventory_changed.emit(resource_id, player_inventory[resource_id])

func take_from_inventory(resource_id: String, quantity: int) -> int:
	var available: int = player_inventory.get(resource_id, 0)
	var taken: int     = min(quantity, available)
	player_inventory[resource_id] = available - taken
	if player_inventory[resource_id] == 0:
		player_inventory.erase(resource_id)
	inventory_changed.emit(resource_id, player_inventory.get(resource_id, 0))
	return taken
