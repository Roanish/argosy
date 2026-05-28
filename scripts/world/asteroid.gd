class_name Asteroid
extends StaticBody2D

@export var resource_id: String = "titanium_ore"
@export var size: float = 1.0        # 0.5 = small, 1.0 = medium, 2.5 = large
@export var base_yield: int = 100    # resources available at size 1.0

var resources_remaining: int = 0
var _polygon: Polygon2D
var _collision: CollisionShape2D
var _target_ring: Line2D
var _target_label: Label
var _targeted: bool = false
var _ring_time: float = 0.0

signal depleted(asteroid: Asteroid)

func _ready() -> void:
	resources_remaining = int(base_yield * size)
	_generate_shape()
	_add_target_ring()
	_add_target_label()
	add_to_group("asteroids")

func _process(delta: float) -> void:
	if not _targeted:
		return
	_ring_time += delta
	_target_ring.modulate.a = 0.55 + sin(_ring_time * 4.0) * 0.35
	_update_target_label()

func set_targeted(value: bool) -> void:
	_targeted = value
	_ring_time = 0.0
	_target_ring.visible = value
	_target_label.visible = value
	if value:
		_target_label.rotation = -rotation  # counter-rotate to stay upright
		_update_target_label()

func _generate_shape() -> void:
	var num_points: int = randi_range(8, 14)
	var base_radius: float = 20.0 + (size * 25.0)
	var points := PackedVector2Array()

	for i in num_points:
		var angle: float = (float(i) / num_points) * TAU
		var radius: float = base_radius * randf_range(0.65, 1.35)
		points.append(Vector2(cos(angle), sin(angle)) * radius)

	_polygon = Polygon2D.new()
	_polygon.polygon = points
	# Larger asteroids are darker/denser looking
	var brightness: float = randf_range(0.28, 0.42) - (size * 0.04)
	_polygon.color = Color(brightness + 0.05, brightness, brightness - 0.03)
	add_child(_polygon)

	var shape := ConvexPolygonShape2D.new()
	shape.points = points
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)

func _add_target_label() -> void:
	_target_label = Label.new()
	_target_label.add_theme_font_size_override("font_size", 9)
	_target_label.add_theme_color_override("font_color", Color(0.20, 0.90, 0.75, 0.90))
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.position = Vector2(-60.0, -12.0)
	_target_label.custom_minimum_size = Vector2(120.0, 0.0)
	_target_label.visible = false
	add_child(_target_label)

func _update_target_label() -> void:
	var res := GameState.resource_registry.get(resource_id) as ResourceType
	var display := res.display_name if res else resource_id.replace("_", " ").capitalize()
	_target_label.text = "%s\n%d units remaining" % [display, resources_remaining]

func _add_target_ring() -> void:
	var ring_radius: float = 20.0 + (size * 25.0) + 10.0
	var pts := PackedVector2Array()
	var segments := 32
	for i in segments + 1:
		var angle: float = (float(i) / segments) * TAU
		pts.append(Vector2(cos(angle), sin(angle)) * ring_radius)
	_target_ring = Line2D.new()
	_target_ring.points = pts
	_target_ring.width = 1.5
	_target_ring.default_color = Color(0.20, 0.90, 0.75)
	_target_ring.visible = false
	add_child(_target_ring)

func mine(amount: int) -> int:
	var harvested: int = min(amount, resources_remaining)
	resources_remaining -= harvested
	# Shrink visual and collision together as the asteroid depletes
	var remaining_fraction: float = float(resources_remaining) / float(int(base_yield * size))
	var s: float = max(remaining_fraction, 0.1)
	_polygon.scale = Vector2.ONE * s
	_collision.scale = Vector2.ONE * s
	if resources_remaining <= 0:
		depleted.emit(self)
		queue_free()
	return harvested

func get_label() -> String:
	return "%s — %d units remaining" % [resource_id.replace("_", " ").capitalize(), resources_remaining]
