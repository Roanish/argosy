extends Node2D

const FIELD_COUNT          := 5
const FIELD_MIN_DIST       := 6000.0
const FIELD_MAX_DIST       := 12000.0
const FIELD_MIN_SEPARATION := 2500.0
const FIELD_SUFFIXES: Array[String] = ["Alpha", "Beta", "Gamma", "Delta", "Epsilon"]

@onready var station:     SpaceStation = $SpaceStation
@onready var player_ship: PlayerShip   = $PlayerShip

var _field_type_counts: Dictionary = {}
var _bux_label:    Label = null
var _speed_label:  Label = null
var _damper_label: Label = null
var _target_label: Label = null
var _action_label: Label = null
var _station_ui: StationUI = null

func _ready() -> void:
	_setup_background()
	station.position     = Vector2.ZERO
	player_ship.position = Vector2(0, -300)
	player_ship.rotation = 0.0
	player_ship.z_index  = 1

	_spawn_asteroid_fields()
	_setup_hud()

func _setup_background() -> void:
	var bg := SpaceBackground.new()
	add_child(bg)
	move_child(bg, 0)  # behind everything

func _spawn_asteroid_fields() -> void:
	# Pre-compute value range so we can normalise each resource's value to 0–1.
	var all_values: Array[float] = []
	for id: String in GameState.resource_registry:
		all_values.append((GameState.resource_registry[id] as ResourceType).base_value)
	var min_val: float = all_values.min()
	var max_val: float = all_values.max()
	var val_range: float = maxf(max_val - min_val, 0.001)

	var placed: Array[Vector2] = []
	for i in FIELD_COUNT:
		var res_id := GameState.pick_random_resource()
		var res    := GameState.resource_registry[res_id] as ResourceType
		var value_t: float = (res.base_value - min_val) / val_range

		var pos := _find_field_position(placed, value_t)
		if pos == Vector2.INF:
			continue
		placed.append(pos)

		var field := AsteroidField.new()
		field.position     = pos
		field.resource_ids = [res_id]
		add_child(field)
		field.field_name = _generate_field_name(res_id)

func _setup_hud() -> void:
	# Guidance arrow — child of the player ship so it moves with it
	var arrow := GuidanceArrow.new()
	arrow.visible = false
	player_ship.add_child(arrow)

	# HUD lives on a CanvasLayer so it stays fixed on screen
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var hud := NavigationHud.new()
	canvas.add_child(hud)

	var cargo_hud := CargoBayHud.new()
	canvas.add_child(cargo_hud)

	# Selecting a target in the HUD points the arrow at it
	hud.target_selected.connect(func(node: Node2D) -> void:
		arrow.target = node
	)

	# Station UI
	_station_ui = StationUI.new()
	canvas.add_child(_station_ui)
	station.player_docked.connect(func(_s: SpaceStation) -> void:
		player_ship.velocity = Vector2.ZERO
		player_ship.set_process_unhandled_input(false)
		_station_ui.open(station)
	)
	_station_ui.ui_closed.connect(func() -> void:
		player_ship.set_process_unhandled_input(true)
		station.try_interact()  # triggers undock signal on station side
	)

	# Bux indicator — top-left corner
	_bux_label = Label.new()
	_bux_label.add_theme_font_size_override("font_size", 13)
	_bux_label.add_theme_color_override("font_color", Color(0.30, 1.0, 0.45, 0.90))
	_bux_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_bux_label.position = Vector2(12, 12)
	_bux_label.text = "%.0f bux" % GameState.player_funds
	canvas.add_child(_bux_label)
	GameState.funds_changed.connect(func(amount: float) -> void:
		_bux_label.text = "%.0f bux" % amount
	)

	# Key-status indicators — stacked column, bottom-left corner
	var key_font_size := 10
	_speed_label = Label.new()
	_speed_label.add_theme_font_size_override("font_size", key_font_size)
	_speed_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_speed_label.position = Vector2(12, -72)
	canvas.add_child(_speed_label)

	_damper_label = Label.new()
	_damper_label.add_theme_font_size_override("font_size", key_font_size)
	_damper_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_damper_label.position = Vector2(12, -56)
	canvas.add_child(_damper_label)

	_target_label = Label.new()
	_target_label.add_theme_font_size_override("font_size", key_font_size)
	_target_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_target_label.position = Vector2(12, -40)
	canvas.add_child(_target_label)

	_action_label = Label.new()
	_action_label.add_theme_font_size_override("font_size", key_font_size)
	_action_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_action_label.position = Vector2(12, -24)
	canvas.add_child(_action_label)

func _process(_delta: float) -> void:
	if _damper_label == null:
		return

	var speed: float  = player_ship.velocity.length()
	var at_max: bool  = speed >= player_ship.max_speed * 0.98
	_speed_label.text = "SPEED  %4d m/s" % int(speed)
	_speed_label.add_theme_color_override("font_color",
		Color(1.0, 0.35, 0.25, 0.90) if at_max else Color(0.82, 0.90, 1.0, 0.75))

	if player_ship.dampers_enabled:
		_damper_label.text = "DAMPENERS  ON   [Z]"
		_damper_label.add_theme_color_override("font_color", Color(0.40, 0.85, 1.0, 0.75))
	else:
		_damper_label.text = "DAMPENERS  OFF  [Z]"
		_damper_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.30, 0.75))

	var green := Color(0.30, 1.0, 0.45, 0.80)
	var red   := Color(1.0, 0.35, 0.25, 0.80)

	_target_label.text = "TARGET          [R]"
	_target_label.add_theme_color_override("font_color",
		green if player_ship.can_target() else red)

	_action_label.text = "ACTION          [E]"
	_action_label.add_theme_color_override("font_color",
		green if player_ship.can_interact() else red)

func _find_field_position(existing: Array[Vector2], value_t: float = 0.5) -> Vector2:
	# Slide the distance band outward for higher-value resources.
	# value_t=0 → band covers inner 60% of range; value_t=1 → outer 60%.
	var full: float  = FIELD_MAX_DIST - FIELD_MIN_DIST
	var band: float  = full * 0.60
	var start: float = FIELD_MIN_DIST + value_t * (full - band)
	for _attempt in 40:
		var angle: float = randf() * TAU
		var dist: float  = randf_range(start, start + band)
		var candidate    := Vector2(cos(angle), sin(angle)) * dist
		var valid        := true
		for other in existing:
			if candidate.distance_to(other) < FIELD_MIN_SEPARATION:
				valid = false
				break
		if valid:
			return candidate
	return Vector2.INF

func _generate_field_name(resource_id: String) -> String:
	var count: int = _field_type_counts.get(resource_id, 0)
	_field_type_counts[resource_id] = count + 1
	var display: String = resource_id.replace("_", " ").capitalize()
	var suffix: String  = FIELD_SUFFIXES[count % FIELD_SUFFIXES.size()]
	return "%s Field %s" % [display, suffix]
