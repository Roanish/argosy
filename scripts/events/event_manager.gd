extends Node
# Autoload: EventManager
# Manages the event pool and fires events probabilistically each tick.
# Active events apply their modifiers to the economy engine automatically.

var all_events: Array[GameEvent] = []    # all possible events (loaded from data)
var active_events: Array[GameEvent] = [] # currently active events

signal event_started(event: GameEvent)
signal event_ended(event: GameEvent)

func _ready() -> void:
	_load_events()
	EconomyManager.tick_processed.connect(_on_tick)

func _load_events() -> void:
	var dir := DirAccess.open("res://data/events/")
	if dir:
		dir.list_dir_begin()
		var file := dir.get_next()
		while file != "":
			if file.ends_with(".tres"):
				var evt := load("res://data/events/" + file) as GameEvent
				if evt:
					all_events.append(evt)
			file = dir.get_next()

func _on_tick(_tick_number: int) -> void:
	_tick_active_events()
	_roll_for_new_events()

func _tick_active_events() -> void:
	var still_active: Array[GameEvent] = []
	for event in active_events:
		if event.tick():
			still_active.append(event)
		else:
			event_ended.emit(event)
	active_events = still_active

func _roll_for_new_events() -> void:
	for event in all_events:
		if not event.is_active and randf() < event.trigger_probability:
			var instance := event.duplicate() as GameEvent
			instance.activate()
			active_events.append(instance)
			event_started.emit(instance)

func get_supply_modifier(resource_id: String, system_id: String) -> float:
	var modifier := 1.0
	for event in active_events:
		if resource_id in event.affected_resource_ids:
			if event.affected_system_id == "" or event.affected_system_id == system_id:
				modifier *= event.supply_modifier
	return modifier

func get_demand_modifier(resource_id: String, system_id: String) -> float:
	var modifier := 1.0
	for event in active_events:
		if resource_id in event.affected_resource_ids:
			if event.affected_system_id == "" or event.affected_system_id == system_id:
				modifier *= event.demand_modifier
	return modifier
