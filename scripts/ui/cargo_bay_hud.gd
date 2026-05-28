class_name CargoBayHud
extends Control

const MIN_WIDTH: float = 160.0
const MAX_WIDTH: float = 500.0
const FONT_SIZE_TITLE: int = 12
const FONT_SIZE_ENTRY: int = 10

var _is_resizing: bool = false
var _resize_start_mouse_x: float = 0.0
var _resize_start_offset_left: float = 0.0

var _capacity_label: Label
var _capacity_bar: ProgressBar
var _items_vbox: VBoxContainer

func _ready() -> void:
	anchor_left   = 1.0
	anchor_right  = 1.0
	anchor_top    = 1.0
	anchor_bottom = 1.0
	offset_left   = -240.0
	offset_right  = -10.0
	offset_top    = -230.0
	offset_bottom = -10.0

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "CARGO BAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", FONT_SIZE_TITLE)
	vbox.add_child(title)
	vbox.add_child(HSeparator.new())

	# Capacity bar + label
	_capacity_label = Label.new()
	_capacity_label.add_theme_font_size_override("font_size", FONT_SIZE_ENTRY)
	_capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_capacity_label)

	_capacity_bar = ProgressBar.new()
	_capacity_bar.min_value = 0.0
	_capacity_bar.max_value = GameState.cargo_capacity
	_capacity_bar.value = 0.0
	_capacity_bar.show_percentage = false
	_capacity_bar.custom_minimum_size = Vector2(0.0, 8.0)
	vbox.add_child(_capacity_bar)

	vbox.add_child(HSeparator.new())

	_items_vbox = VBoxContainer.new()
	_items_vbox.add_theme_constant_override("separation", 2)
	vbox.add_child(_items_vbox)

	_add_resize_handle()
	GameState.inventory_changed.connect(_on_inventory_changed)
	_refresh()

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

func _on_inventory_changed(_resource_id: String, _quantity: int) -> void:
	_refresh()

func _refresh() -> void:
	var used: float = GameState.get_cargo_used()
	var cap: float  = GameState.cargo_capacity
	_capacity_label.text = "%.0f / %.0f kg" % [used, cap]
	_capacity_bar.value = used

	# Colour bar: green → yellow → red as it fills
	var fill_ratio: float = used / cap
	var bar_color: Color
	if fill_ratio < 0.6:
		bar_color = Color(0.25, 0.75, 0.35)
	elif fill_ratio < 0.85:
		bar_color = Color(0.85, 0.70, 0.15)
	else:
		bar_color = Color(0.90, 0.25, 0.20)
	_capacity_bar.add_theme_color_override("fill_color", bar_color)

	# Rebuild item rows
	for child in _items_vbox.get_children():
		child.queue_free()

	if GameState.player_inventory.is_empty():
		var lbl := Label.new()
		lbl.text = "Empty"
		lbl.add_theme_font_size_override("font_size", FONT_SIZE_ENTRY)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
		_items_vbox.add_child(lbl)
		return

	for res_id in GameState.player_inventory:
		var qty: int = GameState.player_inventory[res_id]
		var weight: float = qty * GameState.RESOURCE_WEIGHTS.get(res_id, 1.0)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_items_vbox.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = res_id.replace("_", " ").capitalize()
		name_lbl.add_theme_font_size_override("font_size", FONT_SIZE_ENTRY)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var qty_lbl := Label.new()
		qty_lbl.text = "%d kg" % int(weight)
		qty_lbl.add_theme_font_size_override("font_size", FONT_SIZE_ENTRY)
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(qty_lbl)
