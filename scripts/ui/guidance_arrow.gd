class_name GuidanceArrow
extends Node2D

var target: Node2D = null

const COLOR      := Color(0.40, 0.85, 1.0, 0.85)
const RED        := Color(1.00, 0.35, 0.25, 0.90)
const INNER_DIST := 48.0
const OUTER_DIST := 72.0
const FADE_SPEED := 6.0

var _label: Label

func _ready() -> void:
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_color_override("font_color", COLOR)
	add_child(_label)

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		visible = false
		return

	visible = true
	var ship: PlayerShip = get_parent() as PlayerShip
	var ship_pos: Vector2 = get_parent().global_position
	var to_target: Vector2 = target.global_position - ship_pos
	var dir: Vector2 = to_target.normalized()
	global_rotation = dir.angle()
	queue_redraw()

	# Fade out when inside the targeted asteroid field's boundary
	var target_alpha := _target_alpha(ship_pos)
	modulate.a = lerpf(modulate.a, target_alpha, FADE_SPEED * delta)

	# Label — counter-rotated so it's always readable regardless of arrow direction
	_label.position = Vector2(OUTER_DIST + 16.0, -10.0)
	_label.rotation = -global_rotation
	_label.text = get_target_label() + "\n" + _calc_ttd(to_target, ship)

func _target_alpha(ship_pos: Vector2) -> float:
	if target is AsteroidField:
		var field := target as AsteroidField
		if field.boundary_polygon.is_empty():
			return 1.0
		var local_pos: Vector2 = field.to_local(ship_pos)
		if Geometry2D.is_point_in_polygon(local_pos, field.boundary_polygon):
			return 0.0
		return 1.0
	if target is SpaceStation:
		var station := target as SpaceStation
		var dist := ship_pos.distance_to(station.to_global(station.dock_bay_local))
		if dist < station.dock_trigger_range * 2.5:
			return 0.0
		return 1.0
	return 1.0

func get_target_label() -> String:
	if target is AsteroidField:
		return (target as AsteroidField).field_name
	if target is SpaceStation:
		return (target as SpaceStation).station_name
	return target.name

func _calc_ttd(to_target: Vector2, ship: PlayerShip) -> String:
	if ship == null:
		return "TTD: ---"
	var distance: float = to_target.length()
	var closing: float = ship.velocity.dot(to_target.normalized())
	if closing < 1.0:
		return "TTD: ---"
	return "TTD: " + _fmt(distance / closing)

func _fmt(seconds: float) -> String:
	var s := int(seconds)
	if seconds < 60.0:
		return "%ds" % s
	elif seconds < 3600.0:
		return "%dm %ds" % [s / 60, s % 60]
	else:
		return "%dh %dm" % [s / 3600, (s % 3600) / 60]

func _draw() -> void:
	draw_line(Vector2(INNER_DIST, 0.0), Vector2(OUTER_DIST, 0.0), COLOR, 2.0)
	draw_line(Vector2(OUTER_DIST, 0.0), Vector2(OUTER_DIST - 11.0, -6.0), COLOR, 2.0)
	draw_line(Vector2(OUTER_DIST, 0.0), Vector2(OUTER_DIST - 11.0,  6.0), COLOR, 2.0)
