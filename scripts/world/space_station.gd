class_name SpaceStation
extends Node2D

@export var station_name: String = "Argosy Station"
@export var dock_trigger_range: float = 45.0

const RADIUS: float = 200.0

# Centre of the docking bay depression in local space
var dock_bay_local: Vector2 = Vector2(65.0, -75.0)

var market: Market = null

var _docked: bool = false
var _near_dock: bool = false
var _player: PlayerShip = null
var _dock_prompt: Label = null

signal player_docked(station: SpaceStation)
signal player_undocked(station: SpaceStation)

const BODY_GREY:   Color = Color(0.50, 0.50, 0.52)
const PANEL_LINE:  Color = Color(0.36, 0.36, 0.38)
const TRENCH_COL:  Color = Color(0.16, 0.16, 0.17)
const SHADOW_COL:  Color = Color(0.12, 0.12, 0.13, 0.55)
const HIGHLIGHT:   Color = Color(0.68, 0.68, 0.70, 0.30)
const DOCK_LIGHT:  Color = Color(0.40, 0.85, 1.00)
const LIGHT_WARM:  Color = Color(0.90, 0.65, 0.20)

func _ready() -> void:
	add_to_group("stations")
	market = Market.new()
	add_child(market)
	EconomyManager.register_market(market)
	market.seed_history(GameState.resource_registry)
	_build()

func _build() -> void:
	_draw_base_sphere()
	_draw_shadow()
	_draw_highlight()
	_draw_panel_grid()
	_draw_equatorial_trench()
	_draw_docking_bay()
	_add_running_lights()
	_add_dock_prompt()

func _add_dock_prompt() -> void:
	_dock_prompt = Label.new()
	_dock_prompt.text = "DOCK  [E]"
	_dock_prompt.add_theme_font_size_override("font_size", 11)
	_dock_prompt.add_theme_color_override("font_color", DOCK_LIGHT)
	_dock_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dock_prompt.custom_minimum_size = Vector2(100.0, 0.0)
	_dock_prompt.position = dock_bay_local + Vector2(-50.0, -80.0)
	_dock_prompt.visible = false
	add_child(_dock_prompt)

# ---------------------------------------------------------------------------
# Visual layers
# ---------------------------------------------------------------------------

func _draw_base_sphere() -> void:
	add_child(_make_disc(Vector2.ZERO, RADIUS, BODY_GREY, 80))

func _draw_shadow() -> void:
	# Large dark disc offset toward bottom-right to simulate top-left lighting
	add_child(_make_disc(Vector2(55.0, 35.0), RADIUS * 0.92, SHADOW_COL, 64))

func _draw_highlight() -> void:
	# Soft bright disc offset upper-left for the lit face
	add_child(_make_disc(Vector2(-45.0, -30.0), RADIUS * 0.78, HIGHLIGHT, 64))

func _draw_panel_grid() -> void:
	var R := RADIUS - 2.0
	var band_half := 10.0   # skip the trench region

	# Horizontal panel lines — chord-clipped to the sphere
	var ys: Array[float] = []
	var y := -RADIUS + 28.0
	while y < RADIUS - 18.0:
		ys.append(y)
		y += 32.0
	for ly in ys:
		if abs(ly) < band_half:
			continue
		var half_w := sqrt(max(R * R - ly * ly, 0.0)) - 1.0
		if half_w < 8.0:
			continue
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(-half_w, ly), Vector2(half_w, ly)])
		line.width = 1.0
		line.default_color = PANEL_LINE
		add_child(line)

	# Vertical panel lines — chord-clipped, split above/below trench
	var xs: Array[float] = [-100.0, -50.0, 0.0, 50.0, 100.0]
	for lx in xs:
		if abs(lx) >= R:
			continue
		var half_h := sqrt(max(R * R - lx * lx, 0.0)) - 1.0
		# Upper segment
		_add_vline(lx, -half_h, -band_half)
		# Lower segment
		_add_vline(lx, band_half, half_h)

func _add_vline(x: float, y0: float, y1: float) -> void:
	if y1 - y0 < 6.0:
		return
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(x, y0), Vector2(x, y1)])
	line.width = 1.0
	line.default_color = PANEL_LINE
	add_child(line)

func _draw_equatorial_trench() -> void:
	var R := RADIUS - 1.0
	var band_h := 20.0
	var pts := PackedVector2Array()
	var steps := 64
	# Top edge — left to right at y = -band_h/2
	for i in steps + 1:
		var lx: float = -R + 2.0 * R * float(i) / float(steps)
		pts.append(Vector2(lx, -band_h * 0.5))
	# Bottom edge — right to left at y = +band_h/2
	for i in steps + 1:
		var lx: float = R - 2.0 * R * float(i) / float(steps)
		pts.append(Vector2(lx, band_h * 0.5))
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = TRENCH_COL
	add_child(poly)

func _draw_docking_bay() -> void:
	var center: Vector2 = dock_bay_local
	var bay_r := 58.0

	# Outer rim — slightly darker than body to show the recess edge
	add_child(_make_disc(center, bay_r, Color(0.38, 0.38, 0.40), 48))

	# Concentric rings getting darker toward centre (depth illusion)
	var depths: Array = [
		[bay_r * 0.82, Color(0.28, 0.28, 0.30)],
		[bay_r * 0.64, Color(0.18, 0.18, 0.20)],
		[bay_r * 0.44, Color(0.10, 0.10, 0.11)],
		[bay_r * 0.24, Color(0.04, 0.04, 0.05)],
	]
	for d in depths:
		add_child(_make_disc(center, float(d[0]), d[1] as Color, 40))

	# Docking indicator lights flanking the bay entrance
	var light_dist := bay_r * 0.60
	for side in [-1, 1]:
		add_child(_make_disc(center + Vector2(side * light_dist, 0.0), 4.5, DOCK_LIGHT, 8))

func _add_running_lights() -> void:
	# Warm accent lights distributed around the equatorial trench
	for i in 8:
		var angle := (float(i) / 8.0) * TAU
		var lx := cos(angle) * (RADIUS - 3.0)
		# Only place where the sphere covers this x at y=0
		add_child(_make_disc(Vector2(lx, 0.0), 3.0, LIGHT_WARM, 8))

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _make_disc(pos: Vector2, radius: float, color: Color, segments: int) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in segments:
		var a := (float(i) / segments) * TAU
		pts.append(pos + Vector2(cos(a), sin(a)) * radius)
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = color
	return poly

# ---------------------------------------------------------------------------
# Docking logic
# ---------------------------------------------------------------------------

# Sell all of a resource from player inventory to this station.
# Returns credits earned.
func sell_to_station(resource_id: String) -> float:
	var qty: int = GameState.player_inventory.get(resource_id, 0)
	if qty <= 0:
		return 0.0
	var res := GameState.resource_registry.get(resource_id) as ResourceType
	var base_value: float = res.base_value if res else 1.0
	var price: float = market.get_sell_price(resource_id, base_value)
	var sold := GameState.take_from_inventory(resource_id, qty)
	var earned := sold * price
	GameState.add_funds(earned)
	market.record_supply(resource_id, float(sold))
	return earned

func is_near_dock() -> bool:
	return _near_dock

# Called by PlayerShip when E is pressed near the bay.
# Returns true if the action was consumed (docked or undocked).
func try_interact() -> bool:
	if not _near_dock:
		return false
	if _docked:
		_docked = false
		player_undocked.emit(self)
	else:
		_docked = true
		player_docked.emit(self)
	return true

func _process(_delta: float) -> void:
	if _player == null:
		var nodes := get_tree().get_nodes_in_group("player")
		if not nodes.is_empty():
			_player = nodes[0] as PlayerShip

	if _player == null:
		return

	var bay_global := to_global(dock_bay_local)
	var dist := _player.global_position.distance_to(bay_global)

	_near_dock = dist < dock_trigger_range

	# Prompt visible only when in range and not yet docked
	if _dock_prompt != null:
		_dock_prompt.visible = _near_dock and not _docked

	# Auto-undock when player leaves the bay area
	if _docked and not _near_dock:
		_docked = false
		player_undocked.emit(self)
