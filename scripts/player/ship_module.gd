class_name ShipModule
extends Resource
## Defines a purchaseable ship module.
## All delta_ fields are additive — install multiple modules to stack effects.
## Set a delta to 0.0 to leave that stat unchanged.

@export var id:           String = ""
@export var display_name: String = ""
@export var description:  String = ""
@export var category:     String = "speed"   # "speed" | "mining" | "cargo"
@export var cost:         float  = 100.0

# Stat deltas applied to PlayerShip / MiningBeam / GameState on install
@export var delta_thrust:          float = 0.0
@export var delta_max_speed:       float = 0.0
@export var delta_rotation_speed:  float = 0.0
@export var delta_damper_force:    float = 0.0
@export var delta_mining_rate:     float = 0.0
@export var delta_beam_range:      float = 0.0
@export var delta_cargo_capacity:  float = 0.0
