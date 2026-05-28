class_name MiningBeam
extends Node2D

@export var mining_rate: float = 12.0  # resource units per second
@export var beam_range: float = 150.0

var active: bool = false
var target: Asteroid = null

const RESOURCE_COLORS: Dictionary = {
	"titanium_ore": Color(0.75, 0.82, 0.90),
	"iridium_ore":  Color(0.65, 0.45, 0.95),
}

var _beam: Line2D
var _ore_label: Label
var _status_label: Label
var _status_alpha: float = 0.0
var _session_total: int = 0
var _pulse_time: float = 0.0
var _accumulator: float = 0.0
var _particle_timer: float = 0.0
const PARTICLE_INTERVAL := 0.18

func _ready() -> void:
	_beam = Line2D.new()
	_beam.width = 2.0
	_beam.default_color = Color(0.20, 0.90, 0.75, 0.9)
	_beam.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_beam.end_cap_mode = Line2D.LINE_CAP_ROUND
	_beam.visible = false
	add_child(_beam)

	_ore_label = Label.new()
	_ore_label.add_theme_font_size_override("font_size", 10)
	_ore_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ore_label.visible = false
	add_child(_ore_label)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.40, 0.20))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.visible = false
	add_child(_status_label)

func _process(delta: float) -> void:
	var ship: PlayerShip = get_parent() as PlayerShip

	# Tick and position the status label independently of beam state
	if _status_alpha > 0.0:
		_status_alpha = move_toward(_status_alpha, 0.0, delta * 0.5)
		_status_label.modulate.a = _status_alpha
		_status_label.visible = true
		var ship_rot: float = ship.rotation
		_status_label.position = Vector2(0.0, -88.0).rotated(-ship_rot)
		_status_label.rotation = -ship_rot
	else:
		_status_label.visible = false

	if not active or not is_instance_valid(target):
		_beam.visible = false
		_ore_label.visible = false
		active = false
		return

	if ship.global_position.distance_to(target.global_position) > beam_range:
		_beam.visible = false
		_ore_label.visible = false
		active = false
		return

	# Refuse to mine if the hold is already full
	if GameState.get_cargo_space() <= 0.0:
		active = false
		_beam.visible = false
		_ore_label.visible = false
		_show_status("HOLD FULL")
		return

	# Pulse the beam
	_pulse_time += delta
	var pulse: float = sin(_pulse_time * 10.0)
	_beam.width = 2.0 + pulse * 0.7
	_beam.modulate.a = 0.80 + pulse * 0.20
	_beam.visible = true
	_beam.points = PackedVector2Array([Vector2.ZERO, ship.to_local(target.global_position)])

	# Capture resource_id NOW — mine() may emit depleted and null target mid-call
	var res_id: String = target.resource_id

	_accumulator += mining_rate * delta
	var amount: int = int(_accumulator)
	if amount > 0:
		_accumulator -= float(amount)
		var harvested: int = target.mine(amount)
		if harvested > 0:
			_session_total += harvested
			GameState.add_to_inventory(res_id, harvested)

		# Hold may have filled up from this batch — stop beam if so
		if GameState.get_cargo_space() <= 0.0:
			active = false
			_beam.visible = false
			_ore_label.visible = false
			_show_status("HOLD FULL")
			return

	# Ore counter — floats above ship, always upright
	var ship_rot: float = ship.rotation
	_ore_label.visible = true
	_ore_label.position = Vector2(0.0, -62.0).rotated(-ship_rot)
	_ore_label.rotation = -ship_rot
	_ore_label.text = "+%d\n%s" % [_session_total, res_id.replace("_", " ")]
	_ore_label.add_theme_color_override("font_color",
		RESOURCE_COLORS.get(res_id, Color(0.85, 0.85, 0.85)))

	# Ore particle stream
	if is_instance_valid(target):
		_particle_timer += delta
		if _particle_timer >= PARTICLE_INTERVAL:
			_particle_timer = 0.0
			_spawn_ore_particle(ship, res_id)

func show_hold_full() -> void:
	_show_status("HOLD FULL")

func _show_status(text: String) -> void:
	_status_label.text = text
	_status_alpha = 1.0

func set_target(asteroid: Asteroid) -> void:
	if is_instance_valid(target) and target != asteroid:
		target.set_targeted(false)
		if target.depleted.is_connected(_on_target_depleted):
			target.depleted.disconnect(_on_target_depleted)
	active = false
	_accumulator = 0.0
	_session_total = 0
	_ore_label.visible = false
	target = asteroid
	if is_instance_valid(target):
		target.set_targeted(true)
		target.depleted.connect(_on_target_depleted)

func _on_target_depleted(_asteroid: Asteroid) -> void:
	active = false
	_beam.visible = false
	target = null

func _spawn_ore_particle(ship: PlayerShip, res_id: String) -> void:
	var color: Color = RESOURCE_COLORS.get(res_id, Color(0.80, 0.80, 0.80))

	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 8:
		var angle: float = (float(i) / 8.0) * TAU
		pts.append(Vector2(cos(angle), sin(angle)) * 3.5)
	poly.polygon = pts
	poly.color = color

	var world: Node = ship.get_parent()
	world.add_child(poly)
	poly.global_position = target.global_position + Vector2(randf_range(-8, 8), randf_range(-8, 8))

	var dest: Vector2 = ship.global_position

	var tween := poly.create_tween()
	tween.set_parallel(true)
	tween.tween_property(poly, "global_position", dest, 0.45)
	tween.tween_property(poly, "modulate:a", 0.0, 0.45)
	tween.tween_property(poly, "scale", Vector2(0.4, 0.4), 0.45)
	tween.chain().tween_callback(poly.queue_free)
