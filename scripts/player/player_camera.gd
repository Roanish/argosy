class_name PlayerCamera
extends Camera2D

@export var zoom_near: float = 2.2   # zoom when stationary
@export var zoom_far: float  = 1  # zoom at full speed
@export var zoom_speed: float = 2.0  # how quickly zoom transitions

var _ship: PlayerShip

func _ready() -> void:
	_ship = get_parent() as PlayerShip
	zoom = Vector2(zoom_near, zoom_near)

func _process(delta: float) -> void:
	if _ship == null:
		return
	var speed_fraction: float = clampf(_ship.velocity.length() / _ship.max_speed, 0.0, 1.0)
	var target_zoom: float = lerpf(zoom_near, zoom_far, speed_fraction)
	zoom = zoom.lerp(Vector2(target_zoom, target_zoom), zoom_speed * delta)
