class_name PlayerShip
extends CharacterBody2D

@export var thrust_force: float = 180.0   # acceleration in px/s²
@export var damper_force: float = 270.0   # braking acceleration when dampers are on
@export var max_speed: float = 500.0      # hard cap so the universe stays playable
@export var rotation_speed: float = 2.5
@export var target_range: float = 260.0   # radius within which asteroids can be targeted

var dampers_enabled: bool = true
var _mining_beam: MiningBeam

# Base stats — never modified. Effective stats = base + sum of installed module deltas.
var _base_thrust:         float
var _base_max_speed:      float
var _base_rotation_speed: float
var _base_damper_force:   float

func _ready() -> void:
	add_to_group("player")
	# Snapshot base stats from export defaults
	_base_thrust         = thrust_force
	_base_max_speed      = max_speed
	_base_rotation_speed = rotation_speed
	_base_damper_force   = damper_force

	var shape := CircleShape2D.new()
	shape.radius = 15.0
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	_mining_beam = MiningBeam.new()
	add_child(_mining_beam)

	GameState.module_installed.connect(_on_module_installed)
	# Apply any modules already installed (e.g. on scene reload)
	_recompute_stats()

func _on_module_installed(_id: String) -> void:
	_recompute_stats()

func _recompute_stats() -> void:
	thrust_force   = _base_thrust
	max_speed      = _base_max_speed
	rotation_speed = _base_rotation_speed
	damper_force   = _base_damper_force
	_mining_beam.mining_rate = 12.0
	_mining_beam.beam_range  = 150.0

	for id: String in GameState.installed_modules:
		var m := GameState.module_registry.get(id) as ShipModule
		if m == null:
			continue
		thrust_force             += m.delta_thrust
		max_speed                += m.delta_max_speed
		rotation_speed           += m.delta_rotation_speed
		damper_force             += m.delta_damper_force
		_mining_beam.mining_rate += m.delta_mining_rate
		_mining_beam.beam_range  += m.delta_beam_range

func _physics_process(delta: float) -> void:
	var turn := Input.get_axis("ui_left", "ui_right")
	var thrust := Input.get_axis("ui_down", "ui_up")

	rotation += turn * rotation_speed * delta

	if thrust != 0.0:
		velocity += Vector2(0.0, -thrust).rotated(rotation) * thrust_force * delta
	elif dampers_enabled:
		# No thrust input — bleed off velocity toward zero
		velocity = velocity.move_toward(Vector2.ZERO, damper_force * delta)

	# Hard speed cap — preserves direction, just limits magnitude
	var speed := velocity.length()
	if speed > max_speed:
		velocity = velocity * (max_speed / speed)

	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mine"):
		if not _try_station_interact():
			_toggle_beam()
	elif event.is_action_pressed("target_next"):
		_cycle_asteroid_target()
	elif event.is_action_pressed("dampers"):
		dampers_enabled = !dampers_enabled

func _try_station_interact() -> bool:
	for node in get_tree().get_nodes_in_group("stations"):
		var station := node as SpaceStation
		if is_instance_valid(station) and station.try_interact():
			return true
	return false

func can_target() -> bool:
	for node in get_tree().get_nodes_in_group("asteroids"):
		var asteroid := node as Asteroid
		if is_instance_valid(asteroid) and \
				global_position.distance_to(asteroid.global_position) <= target_range:
			return true
	return false

func can_interact() -> bool:
	for node in get_tree().get_nodes_in_group("stations"):
		var station := node as SpaceStation
		if is_instance_valid(station) and station.is_near_dock():
			return true
	if is_instance_valid(_mining_beam.target):
		return global_position.distance_to(_mining_beam.target.global_position) <= _mining_beam.beam_range
	return false

func _toggle_beam() -> void:
	if not is_instance_valid(_mining_beam.target):
		return
	if not _mining_beam.active and GameState.get_cargo_space() <= 0.0:
		_mining_beam.show_hold_full()
		return
	_mining_beam.active = !_mining_beam.active

func _cycle_asteroid_target() -> void:
	var nearby: Array[Asteroid] = []
	for node in get_tree().get_nodes_in_group("asteroids"):
		var asteroid: Asteroid = node as Asteroid
		if not is_instance_valid(asteroid):
			continue
		if global_position.distance_to(asteroid.global_position) <= target_range:
			nearby.append(asteroid)

	if nearby.is_empty():
		return

	nearby.sort_custom(func(a: Asteroid, b: Asteroid) -> bool:
		return global_position.distance_to(a.global_position) \
			 < global_position.distance_to(b.global_position)
	)

	var current_idx: int = nearby.find(_mining_beam.target)
	var next_idx: int = (current_idx + 1) % nearby.size()
	_mining_beam.set_target(nearby[next_idx])
