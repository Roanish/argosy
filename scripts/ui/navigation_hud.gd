class_name NavigationHud
extends Control

var _entries: Array[Dictionary] = []
var _player: Node2D = null
var _vbox: VBoxContainer

var _is_resizing: bool = false
var _resize_start_mouse_x: float = 0.0
var _resize_start_offset_left: float = 0.0

const MIN_WIDTH: float = 160.0
const MAX_WIDTH: float = 500.0
const FONT_SIZE_TITLE: int = 12
const FONT_SIZE_ENTRY: int = 10

signal target_selected(node: Node2D)

func _ready() -> void:
	anchor_left   = 1.0
	anchor_right  = 1.0
	anchor_top    = 0.0
	anchor_bottom = 0.0
	offset_left   = -240.0
	offset_right  = -10.0
	offset_top    = 10.0
	offset_bottom = 500.0

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 2)
	panel.add_child(_vbox)

	var title := Label.new()
	title.text = "NAVIGATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", FONT_SIZE_TITLE)
	_vbox.add_child(title)
	_vbox.add_child(HSeparator.new())

	_add_resize_handle()
	call_deferred("_populate")

func _add_resize_handle() -> void:
	var handle := Control.new()
	handle.anchor_left   = 0.0
	handle.anchor_right  = 0.0
	handle.anchor_top    = 0.0
	handle.anchor_bottom = 1.0
	handle.offset_left   = -4.0
	handle.offset_right  = 4.0
	handle.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	handle.gui_input.connect(_on_handle_input)
	add_child(handle)

func _on_handle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_is_resizing = true
			_resize_start_mouse_x = get_global_mouse_position().x
			_resize_start_offset_left = offset_left

func _input(event: InputEvent) -> void:
	if not _is_resizing:
		return
	if event is InputEventMouseMotion:
		var delta_x: float = get_global_mouse_position().x - _resize_start_mouse_x
		offset_left = clampf(
			_resize_start_offset_left + delta_x,
			offset_right - MAX_WIDTH,
			offset_right - MIN_WIDTH
		)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_is_resizing = false

func _populate() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		_player = players[0] as Node2D

	for node in get_tree().get_nodes_in_group("stations"):
		_add_entry(node as Node2D, (node as SpaceStation).station_name, Color.WHITE)

	for node in get_tree().get_nodes_in_group("asteroid_fields"):
		var field := node as AsteroidField
		_add_entry(field, field.field_name, field.glow_color)

func _add_entry(node: Node2D, base_name: String, label_color: Color) -> void:
	var btn := Button.new()
	btn.text = base_name
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", FONT_SIZE_ENTRY)
	btn.add_theme_color_override("font_color", label_color)
	btn.add_theme_color_override("font_hover_color", label_color.lightened(0.2))
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func(): target_selected.emit(node))
	_vbox.add_child(btn)
	_entries.append({"node": node, "base": base_name, "button": btn})

func _process(_delta: float) -> void:
	if _player == null:
		return

	# Remove stale entries and update distances
	var i := 0
	while i < _entries.size():
		var entry: Dictionary = _entries[i]
		var node: Node2D = entry["node"]
		if not is_instance_valid(node):
			(entry["button"] as Button).queue_free()
			_entries.remove_at(i)
			continue
		var dist: float = _player.global_position.distance_to(node.global_position)
		entry["dist"] = dist
		var dist_str: String
		if dist >= 1000.0:
			dist_str = "%.1f km" % (dist / 1000.0)
		else:
			dist_str = "%d m" % int(dist)
		(entry["button"] as Button).text = "%s  %s" % [entry["base"], dist_str]
		i += 1

	# Sort entries by distance and reorder buttons in the VBox
	# VBox children: 0=title, 1=separator, 2+ = buttons
	_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)
	for j in _entries.size():
		_vbox.move_child(_entries[j]["button"] as Button, j + 2)
