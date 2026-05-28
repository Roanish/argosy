class_name AsteroidField
extends Node2D

@export var min_asteroids: int = 6
@export var max_asteroids: int = 12
@export var field_radius: float = 900.0
@export var resource_ids: Array[String] = ["titanium_ore"]
@export var min_size: float = 0.4
@export var max_size: float = 2.8
@export var min_spacing: float = 60.0
@export var boundary_margin: float = 200.0
@export var glow_color: Color = Color(0.45, 0.75, 1.0)

var boundary_polygon: PackedVector2Array = PackedVector2Array()

var field_name: String = "":
	set(value):
		field_name = value
		if _label != null:
			_label.text = value

var _label: Label = null
var _asteroids: Array[Asteroid] = []

# Persistent boundary visual nodes — geometry updated in place during morphs
var _glow_polys: Array[Polygon2D] = []
var _border_line: Line2D = null

# Morph state
var _current_blob: PackedVector2Array = PackedVector2Array()
var _morph_tween: Tween = null

const MORPH_RESOLUTION: int = 96    # fixed vertex count for lerping
const MORPH_DURATION:   float = 0.45

func _ready() -> void:
	add_to_group("asteroid_fields")
	if not resource_ids.is_empty():
		glow_color = GameState.get_resource_color(resource_ids[0])
	var placed := _spawn_asteroids()
	_create_boundary_visuals()
	var blob := _compute_blob(placed)
	boundary_polygon = blob
	_current_blob = _resample_polygon(blob, MORPH_RESOLUTION)
	_apply_blob(_current_blob)
	_add_label()

func _add_label() -> void:
	_label = Label.new()
	_label.text = field_name
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size = Vector2(320, 0)
	_label.position = Vector2(-160, 20)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(glow_color.r, glow_color.g, glow_color.b, 0.75))
	add_child(_label)

func _spawn_asteroids() -> Array[Dictionary]:
	var placed: Array[Dictionary] = []

	for i in range(randi_range(min_asteroids, max_asteroids)):
		var size: float = randf_range(min_size, max_size)
		var visual_radius: float = (20.0 + (size * 25.0)) * 1.35
		var pos := _find_valid_position(placed, visual_radius)
		if pos == Vector2.INF:
			break

		placed.append({"pos": pos, "radius": visual_radius})

		var asteroid := Asteroid.new()
		asteroid.resource_id = resource_ids[randi() % resource_ids.size()]
		asteroid.size = size
		asteroid.position = pos
		asteroid.rotation = randf() * TAU
		add_child(asteroid)
		_asteroids.append(asteroid)
		asteroid.depleted.connect(_on_asteroid_depleted)

	return placed

func _find_valid_position(existing: Array[Dictionary], my_radius: float) -> Vector2:
	const GAP := 18.0  # minimum clear space between asteroid surfaces
	for _attempt in 60:
		var angle: float = randf() * TAU
		var distance: float = randf_range(0.0, field_radius * 0.75)
		var candidate := Vector2(cos(angle), sin(angle)) * distance
		var valid := true
		for entry in existing:
			var min_dist: float = my_radius + float(entry["radius"]) + GAP
			if candidate.distance_to(entry["pos"] as Vector2) < min_dist:
				valid = false
				break
		if valid:
			return candidate
	return Vector2.INF

# ---------------------------------------------------------------------------
# Boundary visuals — created once, geometry updated in place
# ---------------------------------------------------------------------------

func _create_boundary_visuals() -> void:
	for a in [0.025, 0.04, 0.055]:
		var poly := Polygon2D.new()
		poly.color = Color(glow_color.r, glow_color.g, glow_color.b, a)
		add_child(poly)
		_glow_polys.append(poly)

	_border_line = Line2D.new()
	_border_line.width = 2.5
	_border_line.default_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.55)
	add_child(_border_line)

func _apply_blob(blob: PackedVector2Array) -> void:
	if blob.is_empty() or not is_instance_valid(self):
		return
	var centroid := Vector2.ZERO
	for p in blob:
		centroid += p
	centroid /= blob.size()

	var scale_factors := [1.18, 1.08, 1.0]
	for i in _glow_polys.size():
		if not is_instance_valid(_glow_polys[i]):
			continue
		var sf: float = scale_factors[i]
		var scaled := PackedVector2Array()
		for p in blob:
			scaled.append(centroid + (p - centroid) * sf)
		_glow_polys[i].polygon = scaled

	if is_instance_valid(_border_line):
		var border_pts := PackedVector2Array(blob)
		border_pts.append(blob[0])
		_border_line.points = border_pts

# ---------------------------------------------------------------------------
# Depletion & morph
# ---------------------------------------------------------------------------

func _on_asteroid_depleted(asteroid: Asteroid) -> void:
	_asteroids.erase(asteroid)
	call_deferred("_rebuild_boundary")

func _rebuild_boundary() -> void:
	if _morph_tween != null:
		_morph_tween.kill()
		_morph_tween = null

	if _asteroids.is_empty():
		call_deferred("queue_free")
		return

	var placed: Array[Dictionary] = []
	for asteroid in _asteroids:
		if is_instance_valid(asteroid):
			var visual_radius: float = (20.0 + (asteroid.size * 25.0)) * 1.4
			placed.append({"pos": asteroid.position, "radius": visual_radius})

	if placed.is_empty():
		return

	var new_blob := _compute_blob(placed)
	if new_blob.is_empty():
		return

	boundary_polygon = new_blob

	var old_r: PackedVector2Array = _current_blob
	var new_r: PackedVector2Array = _resample_polygon(new_blob, MORPH_RESOLUTION)

	_morph_tween = create_tween()
	_morph_tween.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(self):
				return
			var interp := PackedVector2Array()
			for i in MORPH_RESOLUTION:
				interp.append(old_r[i].lerp(new_r[i], t))
			_current_blob = interp
			_apply_blob(interp),
		0.0, 1.0, MORPH_DURATION
	)

# ---------------------------------------------------------------------------
# Blob computation
# ---------------------------------------------------------------------------

func _compute_blob(placed: Array[Dictionary]) -> PackedVector2Array:
	if placed.is_empty():
		return PackedVector2Array()

	var centroid := Vector2.ZERO
	for entry in placed:
		centroid += entry["pos"] as Vector2
	centroid /= placed.size()

	# Sample a ring around each asteroid so convex_hull gets a proper cloud
	# (works correctly for any count, including 1 or 2 asteroids)
	var hull_input := PackedVector2Array()
	for entry in placed:
		var pos: Vector2 = entry["pos"]
		var radius: float = entry["radius"]
		for i in 8:
			var angle: float = (float(i) / 8.0) * TAU
			hull_input.append(pos + Vector2(cos(angle), sin(angle)) * radius)

	var hull := Geometry2D.convex_hull(hull_input)

	var blob := PackedVector2Array()
	for p in hull:
		var dir := (p - centroid).normalized()
		var expansion: float = randf_range(boundary_margin * 0.7, boundary_margin * 1.3)
		blob.append(p + dir * expansion)

	blob = _subdivide_polygon(blob, 80.0)
	blob = _smooth_polygon(blob, 5)
	return blob

# ---------------------------------------------------------------------------
# Polygon utilities
# ---------------------------------------------------------------------------

# Resample a closed polygon to exactly `count` evenly-spaced points by arc length.
# Both old and new blobs are resampled to MORPH_RESOLUTION before lerping so
# corresponding indices always represent the same fractional position around
# the perimeter.
func _resample_polygon(points: PackedVector2Array, count: int) -> PackedVector2Array:
	var n := points.size()
	if n < 2:
		return points

	# Build cumulative arc-length table
	var cum: Array = [0.0]
	for i in n:
		cum.append(cum[i] + points[i].distance_to(points[(i + 1) % n]))
	var total: float = cum[n]
	if total < 0.001:
		return points

	var result := PackedVector2Array()
	for i in count:
		var target: float = total * (float(i) / float(count))
		# Binary search for the segment that contains `target`
		var lo: int = 0
		var hi: int = n - 1
		while lo < hi:
			var mid: int = (lo + hi) >> 1
			if cum[mid + 1] < target:
				lo = mid + 1
			else:
				hi = mid
		var seg_len: float = cum[lo + 1] - cum[lo]
		var t: float = 0.0
		if seg_len > 0.0:
			t = (target - cum[lo]) / seg_len
		result.append(points[lo].lerp(points[(lo + 1) % n], t))
	return result

func _subdivide_polygon(points: PackedVector2Array, max_edge_length: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := points.size()
	for i in count:
		var p0 := points[i]
		var p1 := points[(i + 1) % count]
		result.append(p0)
		var steps: int = int(p0.distance_to(p1) / max_edge_length)
		for s in range(1, steps):
			result.append(p0.lerp(p1, float(s) / float(steps)))
	return result

func _smooth_polygon(points: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var result := points
	for _i in iterations:
		var smoothed := PackedVector2Array()
		var count := result.size()
		for j in count:
			var p0 := result[j]
			var p1 := result[(j + 1) % count]
			smoothed.append(p0.lerp(p1, 0.25))
			smoothed.append(p0.lerp(p1, 0.75))
		result = smoothed
	return result
