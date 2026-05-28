class_name StarSystem
extends Resource
# Defines a star system on the inter-system map (Mode B).
# Each system contains multiple WorldNodes accessible in Mode A.

@export var id: String = ""
@export var display_name: String = ""
@export var map_position: Vector2 = Vector2.ZERO  # position on the star map UI
@export var connected_system_ids: Array[String] = []  # systems reachable from here
@export var security_level: float = 1.0  # 0.0 (lawless) to 1.0 (high security)
@export var description: String = ""

# Node scene paths within this system - instantiated when system is loaded
@export var node_scene_paths: Array[String] = []

func travel_time_to(other: StarSystem, navigation_skill_level: int) -> float:
	# Returns seconds of real time to travel between systems
	var base_distance := map_position.distance_to(other.map_position)
	var speed_multiplier := 1.0 + (navigation_skill_level * 0.2)  # 20% faster per skill level
	return (base_distance * 10.0) / speed_multiplier
