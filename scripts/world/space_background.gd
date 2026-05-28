class_name SpaceBackground
extends ParallaxBackground

var _tex_size: int = 1024  # overwritten in _ready once viewport is known

func _ready() -> void:
	scroll_ignore_camera_zoom = true  # zoom relative to camera centre, not world origin
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var longest: int = int(max(vp.x, vp.y))
	_tex_size = 1
	while _tex_size < longest:
		_tex_size *= 2

	# Nebulae on their own deepest layer — scrolls even more slowly than stars
	_make_nebula_layer()
	# Three star layers — deepest to closest; star images are transparent so
	# the nebula layer underneath shows through.
	var area_scale: float = float(_tex_size * _tex_size) / float(1024 * 1024)
	_make_layer(0.03, int(500 * area_scale), 0.30)
	_make_layer(0.1,  int(220 * area_scale), 0.55)
	_make_layer(0.2,  int(70  * area_scale), 0.90)

func _make_nebula_layer() -> void:
	var p_layer := ParallaxLayer.new()
	p_layer.motion_scale = Vector2(0.015, 0.015)  # more distant than any star
	p_layer.motion_mirroring = Vector2(_tex_size, _tex_size)
	add_child(p_layer)

	# Opaque dark background behind the nebulae
	var img := Image.create(_tex_size, _tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.02, 0.02, 0.06, 1.0))
	var bg := Sprite2D.new()
	bg.texture = ImageTexture.create_from_image(img)
	bg.centered = false
	bg.position = Vector2.ZERO
	p_layer.add_child(bg)

	_add_nebulae(p_layer)

func _make_layer(motion: float, star_count: int, brightness: float) -> void:
	var p_layer := ParallaxLayer.new()
	p_layer.motion_scale = Vector2(motion, motion)
	p_layer.motion_mirroring = Vector2(_tex_size, _tex_size)
	add_child(p_layer)

	# Transparent image — stars only; nebulae beneath show through
	var img := Image.create(_tex_size, _tex_size, false, Image.FORMAT_RGBA8)
	_draw_stars(img, star_count, brightness)

	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.centered = false
	sprite.position = Vector2.ZERO
	p_layer.add_child(sprite)

func _draw_stars(img: Image, count: int, brightness: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for i in count:
		var x := randi() % w
		var y := randi() % h
		var b: float = randf_range(brightness * 0.45, brightness)
		# Randomise colour temperature slightly
		var t: float = randf()
		var color: Color
		if t > 0.88:
			color = Color(1.0, 0.88, 0.65, b)   # warm yellow
		elif t > 0.75:
			color = Color(0.65, 0.80, 1.00, b)  # blue-white
		else:
			color = Color(b, b, b * 0.96 + 0.04, b)  # cool white
		img.set_pixel(x, y, color)
		# Brighter stars bleed into neighbours slightly
		if b > brightness * 0.72:
			if x + 1 < w: img.set_pixel(x + 1, y,     Color(color.r, color.g, color.b, color.a * 0.35))
			if y + 1 < h: img.set_pixel(x,     y + 1, Color(color.r, color.g, color.b, color.a * 0.35))

func _add_nebulae(p_layer: ParallaxLayer) -> void:
	var s: float = float(_tex_size)
	# Centres and radii as fractions of _tex_size so they scale with resolution
	var nebulae: Array = [
		[Vector2(0.17, 0.14), 0.19, Color(0.35, 0.10, 0.55)],  # purple
		[Vector2(0.54, 0.24), 0.16, Color(0.10, 0.25, 0.55)],  # blue
		[Vector2(0.29, 0.58), 0.13, Color(0.50, 0.15, 0.30)],  # magenta
		[Vector2(0.76, 0.82), 0.12, Color(0.10, 0.40, 0.40)],  # teal
		[Vector2(0.88, 0.12), 0.15, Color(0.22, 0.30, 0.10)],  # dim green
		[Vector2(0.11, 0.86), 0.10, Color(0.40, 0.22, 0.08)],  # amber
	]
	# 8 concentric rings — outer nearly invisible, peak alpha mid-way, soft core
	var ring_defs: Array = [
		[1.00, 0.008], [0.82, 0.016], [0.65, 0.024], [0.50, 0.030],
		[0.36, 0.034], [0.24, 0.030], [0.13, 0.022], [0.05, 0.012],
	]
	for cfg in nebulae:
		var centre_frac: Vector2 = cfg[0]
		var radius_frac: float   = cfg[1]
		var col: Color           = cfg[2]
		for ring in ring_defs:
			var r_frac: float = ring[0]
			var a: float      = ring[1]
			var r: float      = radius_frac * r_frac * s
			# Slight random drift per ring for an organic, asymmetric shape
			var jitter := Vector2(randf_range(-r * 0.07, r * 0.07),
								  randf_range(-r * 0.07, r * 0.07))
			p_layer.add_child(_circle_poly(centre_frac * s + jitter, r,
							  Color(col.r, col.g, col.b, a)))

func _circle_poly(centre: Vector2, radius: float, color: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	var segments := 48
	for i in segments:
		var angle: float = (float(i) / segments) * TAU
		pts.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color   = color
	return poly
