class_name GameEvent
extends Resource
# Defines an economic event that disrupts the market.
# Events change supply/demand modifiers for a duration, and the cascade
# through the economy is automatic — no scripting required per event.

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""  # shown to the player in the news feed

# What gets affected
@export var affected_resource_ids: Array[String] = []
@export var affected_system_id: String = ""  # empty = all systems

# Modifiers applied while event is active (multiplicative)
@export var supply_modifier: float = 1.0   # < 1.0 = shortage, > 1.0 = surplus
@export var demand_modifier: float = 1.0   # > 1.0 = demand spike

# Duration and probability
@export var min_duration_ticks: int = 50
@export var max_duration_ticks: int = 150
@export var trigger_probability: float = 0.0005  # chance per tick of occurring naturally

# Runtime state (not exported — set when event fires)
var ticks_remaining: int = 0
var is_active: bool = false

func activate() -> void:
	ticks_remaining = randi_range(min_duration_ticks, max_duration_ticks)
	is_active = true

func tick() -> bool:
	# Returns false when the event has expired
	if not is_active:
		return false
	ticks_remaining -= 1
	if ticks_remaining <= 0:
		is_active = false
		return false
	return true
