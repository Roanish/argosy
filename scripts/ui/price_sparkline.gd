class_name PriceSparkline
extends Control
## Tiny inline price-history graph drawn with _draw().
## Call set_data() to update; it triggers a redraw automatically.

const BG_COLOR   := Color(0.0, 0.0, 0.0, 0.25)
const GRID_COLOR := Color(1.0, 1.0, 1.0, 0.05)

var _history:    Array  = []
var _line_color: Color  = Color.WHITE

func set_data(history: Array, line_color: Color) -> void:
	_history    = history
	_line_color = line_color
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y

	draw_rect(Rect2(Vector2.ZERO, size), BG_COLOR)

	if _history.size() < 2:
		# Not enough data yet — draw a dim centre line as placeholder
		draw_line(Vector2(0.0, h * 0.5), Vector2(w, h * 0.5),
				Color(_line_color.r, _line_color.g, _line_color.b, 0.15), 1.0)
		return

	# Auto-scale Y to the visible range, with a minimum band so a flat line
	# doesn't fill the widget edge-to-edge.
	var min_p: float = _history.min()
	var max_p: float = _history.max()
	var band:  float = maxf(max_p - min_p, max_p * 0.05)
	min_p -= band * 0.1
	max_p += band * 0.1

	# Horizontal mid-line (base value reference)
	draw_line(Vector2(0.0, h * 0.5), Vector2(w, h * 0.5), GRID_COLOR, 1.0)

	# Price polyline
	var pts := PackedVector2Array()
	var n   := _history.size()
	for i in n:
		var x := w * float(i) / float(n - 1)
		var y := h - h * (float(_history[i]) - min_p) / (max_p - min_p)
		pts.append(Vector2(x, clampf(y, 0.0, h)))

	draw_polyline(pts, _line_color, 1.5, true)

	# Highlight the last (most recent) point
	draw_circle(pts[n - 1], 2.5, _line_color)
