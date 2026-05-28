class_name StationUI
extends Control

## Station UI — the full-screen panel that slides in when the player docks.
##
## Slide mechanism: _slide_panel is sized in absolute pixels (never zero-width).
## Only position.x is animated. A clip container hides the panel outside the
## screen during the slide. This avoids the zero-width-during-layout bug that
## afflicts offset_left-based animation.

signal ui_opened
signal ui_closed

# ── Theme ─────────────────────────────────────────────────────────────────────
const ACCENT     := Color(0.40, 0.85, 1.00)
const TEXT       := Color(0.82, 0.90, 1.00, 0.90)
const TEXT_DIM   := Color(0.50, 0.60, 0.75, 0.70)
const PANEL_BG   := Color(0.05, 0.07, 0.13, 0.96)
const TAB_BG     := Color(0.03, 0.05, 0.09, 1.00)
const ROW_ALT    := Color(1.00, 1.00, 1.00, 0.03)
const SEP_COLOR  := Color(0.40, 0.85, 1.00, 0.12)
const GREEN      := Color(0.30, 1.00, 0.45, 0.90)
const RED        := Color(1.00, 0.35, 0.25, 0.90)
const LOCKED     := Color(0.40, 0.40, 0.45, 0.55)

const SLIDE_DURATION := 0.28
const TAB_W          := 148.0
const FONT_BODY      := 11
const FONT_SMALL     := 10

# ── Tabs ──────────────────────────────────────────────────────────────────────
const TAB_HANGAR  := 0
const TAB_MARKET  := 1
const TAB_SKILLS  := 2
const TAB_STARMAP := 3
const TAB_NAMES: Array[String] = ["HANGAR", "MARKET", "SKILLS", "STARMAP"]

# ── State ─────────────────────────────────────────────────────────────────────
var _station:     SpaceStation   = null
var _slide_panel: PanelContainer = null
var _panels:      Array[Control] = []
var _tab_btns:    Array[Button]  = []
var _active_tab:  int            = TAB_MARKET
var _tween:       Tween          = null

# Stored references for live refresh — avoids find_child searches
var _station_hdr: Label         = null
var _funds_lbl:   Label         = null
var _cargo_bar:      ProgressBar   = null
var _cargo_lbl:      Label         = null
var _cargo_rows:     VBoxContainer = null
var _installed_rows: VBoxContainer = null
var _shop_rows:      VBoxContainer = null
var _stat_labels:    Dictionary    = {}   # stat_key -> Label
var _market_rows:       VBoxContainer      = null
var _market_sparklines: Dictionary = {}   # resource_id -> PriceSparkline (inline row)
var _chart_sparklines:  Dictionary = {}   # resource_id -> PriceSparkline (48h section)

# ── Bootstrap ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_build()
	# Size the slide panel once layout is stable
	call_deferred("_init_panel_geometry")

func _build() -> void:
	# Semi-transparent overlay behind the panel
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)

	# Slide panel — pixel-sized, never anchor-stretched.
	# Slides in from the right; the viewport clips it naturally while off-screen.
	# Width = vp.x * 0.78 set in _init_panel_geometry.
	_slide_panel = PanelContainer.new()
	var sfb := StyleBoxFlat.new()
	sfb.bg_color              = PANEL_BG
	sfb.content_margin_left   = 0.0
	sfb.content_margin_right  = 0.0
	sfb.content_margin_top    = 0.0
	sfb.content_margin_bottom = 0.0
	_slide_panel.add_theme_stylebox_override("panel", sfb)
	add_child(_slide_panel)

	# Root split: [tab bar | content]
	var root_hbox := HBoxContainer.new()
	root_hbox.add_theme_constant_override("separation", 0)
	_slide_panel.add_child(root_hbox)

	_build_tab_bar(root_hbox)
	_build_content_area(root_hbox)
	GameState.funds_changed.connect(_on_funds_changed)

func _init_panel_geometry() -> void:
	var vp := get_viewport_rect().size
	_slide_panel.size     = Vector2(vp.x * 0.78, vp.y)
	_slide_panel.position = Vector2(vp.x, 0.0)  # start off-screen right

# ── Tab bar ───────────────────────────────────────────────────────────────────

func _build_tab_bar(parent: HBoxContainer) -> void:
	# Plain Control so we can layer ColorRect + VBox without PanelContainer padding
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(TAB_W, 0.0)
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(bar)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = TAB_BG
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 0)
	bar.add_child(vbox)

	_station_hdr = Label.new()
	_station_hdr.text = "DOCKED"
	_station_hdr.add_theme_font_size_override("font_size", FONT_SMALL)
	_station_hdr.add_theme_color_override("font_color", ACCENT)
	_station_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_station_hdr.custom_minimum_size = Vector2(TAB_W, 32.0)
	vbox.add_child(_station_hdr)

	_funds_lbl = Label.new()
	_funds_lbl.add_theme_font_size_override("font_size", FONT_BODY)
	_funds_lbl.add_theme_color_override("font_color", GREEN)
	_funds_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_funds_lbl.custom_minimum_size = Vector2(TAB_W, 20.0)
	vbox.add_child(_funds_lbl)

	vbox.add_child(_make_hsep())

	for i in TAB_NAMES.size():
		var btn := _make_tab_button(TAB_NAMES[i], i)
		vbox.add_child(btn)
		_tab_btns.append(btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)
	vbox.add_child(_make_hsep())

	var undock := Button.new()
	undock.text = "UNDOCK"
	undock.focus_mode = Control.FOCUS_NONE
	undock.custom_minimum_size = Vector2(TAB_W, 48.0)
	undock.add_theme_font_size_override("font_size", FONT_BODY)
	undock.add_theme_color_override("font_color", RED)
	undock.pressed.connect(_on_undock_pressed)
	vbox.add_child(undock)

func _make_tab_button(label: String, index: int) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(TAB_W, 44.0)
	btn.add_theme_font_size_override("font_size", FONT_BODY)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.pressed.connect(func() -> void: _switch_tab(index))
	return btn

# ── Content area ──────────────────────────────────────────────────────────────

func _build_content_area(parent: HBoxContainer) -> void:
	# MarginContainer provides comfortable padding around all tab panels.
	# Multiple children are all fit_child_in_rect'd to fill the inner area;
	# we toggle visibility to show one at a time.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left",   28)
	margin.add_theme_constant_override("margin_right",  28)
	margin.add_theme_constant_override("margin_top",    24)
	margin.add_theme_constant_override("margin_bottom", 24)
	parent.add_child(margin)

	_panels = [
		_build_hangar_panel(),
		_build_market_panel(),
		_build_skills_panel(),
		_build_starmap_panel(),
	]

	for i in _panels.size():
		var p := _panels[i]
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical   = Control.SIZE_EXPAND_FILL
		p.visible = (i == _active_tab)
		margin.add_child(p)

# ── HANGAR tab ────────────────────────────────────────────────────────────────

func _build_hangar_panel() -> Control:
	var scroll := _make_scroll()
	var vbox   := scroll.get_child(0) as VBoxContainer

	_section(vbox, "SHIP STATUS")
	_stat_labels.clear()
	for kv: Array in [
		["Class",        "class",        "Starter Freighter"],
		["Max Speed",    "max_speed",    "—"],
		["Thrust",       "thrust",       "—"],
		["Rotation",     "rotation",     "—"],
		["Beam Rate",    "beam_rate",    "—"],
		["Beam Range",   "beam_range",   "—"],
		["Target Range", "target_range", "—"],
		["Cargo Cap.",   "cargo_cap",    "—"],
	]:
		var row := _make_row()
		var k   := Label.new()
		k.text = kv[0]
		k.add_theme_font_size_override("font_size", FONT_BODY)
		k.add_theme_color_override("font_color", TEXT_DIM)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(k)
		var v := Label.new()
		v.text = kv[2]
		v.add_theme_font_size_override("font_size", FONT_BODY)
		v.add_theme_color_override("font_color", TEXT)
		row.add_child(v)
		vbox.add_child(row)
		_stat_labels[kv[1]] = v

	_spacer(vbox, 12.0)
	_section(vbox, "INSTALLED MODULES")
	_installed_rows = VBoxContainer.new()
	_installed_rows.add_theme_constant_override("separation", 2)
	vbox.add_child(_installed_rows)

	_spacer(vbox, 12.0)
	_section(vbox, "CARGO MANIFEST")

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bar_row)

	_cargo_bar = ProgressBar.new()
	_cargo_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cargo_bar.custom_minimum_size   = Vector2(0.0, 14.0)
	_cargo_bar.show_percentage       = false
	bar_row.add_child(_cargo_bar)

	_cargo_lbl = Label.new()
	_cargo_lbl.add_theme_font_size_override("font_size", FONT_SMALL)
	_cargo_lbl.add_theme_color_override("font_color", TEXT_DIM)
	bar_row.add_child(_cargo_lbl)

	_cargo_rows = VBoxContainer.new()
	_cargo_rows.add_theme_constant_override("separation", 2)
	vbox.add_child(_cargo_rows)

	return scroll

# ── MARKET tab ────────────────────────────────────────────────────────────────

func _build_market_panel() -> Control:
	var scroll := _make_scroll()
	var vbox   := scroll.get_child(0) as VBoxContainer

	_section(vbox, "STATION MARKET")

	# Header row — SPARK col matches sparkline width in data rows
	var hdr := _make_row()
	_row_label(hdr, "RESOURCE", true, Control.SIZE_EXPAND_FILL)
	_row_label(hdr, "BUY",      true, 72)
	_row_label(hdr, "SELL",     true, 72)
	_row_label(hdr, "",         true, 24)    # trend arrow
	_row_label(hdr, "CARGO",    true, 52)
	_row_label(hdr, "24H",      true, 80)    # sparkline header
	_row_label(hdr, "",         false, 88)   # button space
	vbox.add_child(hdr)
	vbox.add_child(_make_hsep())

	_market_rows = VBoxContainer.new()
	_market_rows.add_theme_constant_override("separation", 0)
	vbox.add_child(_market_rows)

	# Module shop
	_spacer(vbox, 16.0)
	_section(vbox, "MODULE SHOP")
	_shop_rows = VBoxContainer.new()
	_shop_rows.add_theme_constant_override("separation", 2)
	vbox.add_child(_shop_rows)

	# 48h price chart section — one larger sparkline per resource
	_spacer(vbox, 16.0)
	_section(vbox, "PRICE HISTORY  (48 game hours)")
	var chart_vbox := VBoxContainer.new()
	chart_vbox.add_theme_constant_override("separation", 8)
	vbox.add_child(chart_vbox)
	_chart_sparklines.clear()
	for res_id: String in GameState.resource_registry:
		var res := GameState.resource_registry[res_id] as ResourceType
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.custom_minimum_size = Vector2(0.0, 56.0)
		chart_vbox.add_child(row)
		var name_lbl := Label.new()
		name_lbl.text = res.display_name
		name_lbl.add_theme_font_size_override("font_size", FONT_SMALL)
		name_lbl.add_theme_color_override("font_color", res.color)
		name_lbl.custom_minimum_size = Vector2(100.0, 0.0)
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_lbl)
		var spark := PriceSparkline.new()
		spark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spark.size_flags_vertical   = Control.SIZE_EXPAND_FILL
		spark.set_data([], res.color)
		row.add_child(spark)
		_chart_sparklines[res_id] = spark

	return scroll

# ── SKILLS tab ────────────────────────────────────────────────────────────────

func _build_skills_panel() -> Control:
	var scroll := _make_scroll()
	var vbox   := scroll.get_child(0) as VBoxContainer

	_section(vbox, "ACTIVE TRAINING")
	var no_skill := _dim_label("No skill in training queue")
	no_skill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_skill.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	no_skill.custom_minimum_size  = Vector2(0.0, 48.0)
	vbox.add_child(no_skill)

	_spacer(vbox, 12.0)
	_section(vbox, "SKILL TREE")

	for branch in ["Piloting", "Mining", "Refining", "Navigation", "Trade", "Engineering"]:
		var row := _make_row()
		var lbl := Label.new()
		lbl.text = branch
		lbl.add_theme_font_size_override("font_size", FONT_BODY)
		lbl.add_theme_color_override("font_color", TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var lvl := Label.new()
		lvl.text = "Level 0"
		lvl.add_theme_font_size_override("font_size", FONT_SMALL)
		lvl.add_theme_color_override("font_color", TEXT_DIM)
		row.add_child(lvl)
		var view_btn := Button.new()
		view_btn.text = "VIEW"
		view_btn.focus_mode = Control.FOCUS_NONE
		view_btn.custom_minimum_size = Vector2(64.0, 0.0)
		view_btn.add_theme_font_size_override("font_size", FONT_SMALL)
		row.add_child(view_btn)
		vbox.add_child(row)

	return scroll

# ── STARMAP tab ───────────────────────────────────────────────────────────────

func _build_starmap_panel() -> Control:
	# VBox with expand spacers to centre content — anchors don't centre inside
	# a Container because fit_child_in_rect overrides anchor-based positioning.
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)

	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(top_sp)

	var centre := VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.add_theme_constant_override("separation", 12)
	outer.add_child(centre)

	var icon := Label.new()
	icon.text = "[ STARMAP ]"
	icon.add_theme_font_size_override("font_size", 28)
	icon.add_theme_color_override("font_color", LOCKED)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	centre.add_child(icon)

	var msg := Label.new()
	msg.text = "Navigation systems offline.\nTrain Navigation skills to unlock inter-system travel."
	msg.add_theme_font_size_override("font_size", FONT_BODY)
	msg.add_theme_color_override("font_color", LOCKED)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg.custom_minimum_size = Vector2(320.0, 0.0)
	centre.add_child(msg)

	var bot_sp := Control.new()
	bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(bot_sp)

	return outer

# ── Open / close ──────────────────────────────────────────────────────────────

func open(station: SpaceStation) -> void:
	_station = station
	visible = true
	mouse_filter = MOUSE_FILTER_STOP

	var vp := get_viewport_rect().size
	_slide_panel.size     = Vector2(vp.x * 0.78, vp.y)
	_slide_panel.position = Vector2(vp.x, 0.0)

	# Connect live price updates — disconnect first to avoid double-connecting
	if not station.market.price_updated.is_connected(_on_price_updated):
		station.market.price_updated.connect(_on_price_updated)

	_refresh_all()
	_switch_tab(TAB_MARKET)
	_do_slide(vp.x, vp.x * 0.22, Tween.EASE_OUT)
	ui_opened.emit()

func _on_undock_pressed() -> void:
	var vp_w := get_viewport_rect().size.x
	_do_slide(_slide_panel.position.x, vp_w, Tween.EASE_IN)
	_tween.tween_callback(func() -> void:
		visible = false
		mouse_filter = MOUSE_FILTER_IGNORE
		if _station and _station.market.price_updated.is_connected(_on_price_updated):
			_station.market.price_updated.disconnect(_on_price_updated)
		ui_closed.emit()
	)

func _do_slide(from_x: float, to_x: float, ease_type: int) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_ease(ease_type)
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_slide_panel, "position:x", to_x, SLIDE_DURATION).from(from_x)

# ── Tab switching ─────────────────────────────────────────────────────────────

func _switch_tab(index: int) -> void:
	_active_tab = index
	for i in _panels.size():
		_panels[i].visible = (i == index)
	_update_tab_styles()
	match index:
		TAB_HANGAR: _refresh_hangar()
		TAB_MARKET: _refresh_market()

func _update_tab_styles() -> void:
	for i in _tab_btns.size():
		_tab_btns[i].add_theme_color_override("font_color",
			ACCENT if i == _active_tab else (LOCKED if i == TAB_STARMAP else TEXT_DIM))

# ── Data refresh ──────────────────────────────────────────────────────────────

func _refresh_all() -> void:
	if _station and _station_hdr:
		_station_hdr.text = _station.station_name.to_upper()
	_refresh_funds()
	_refresh_hangar()
	_refresh_market()

func _refresh_funds() -> void:
	if _funds_lbl:
		_funds_lbl.text = "%.0f bux" % GameState.player_funds

func _on_funds_changed(_amount: float) -> void:
	_refresh_funds()

func _refresh_hangar() -> void:
	if _cargo_rows == null:
		return

	# ── Live stat readouts ────────────────────────────────────────────────────
	if not _stat_labels.is_empty():
		var ship: PlayerShip = null
		for node in get_tree().get_nodes_in_group("player"):
			ship = node as PlayerShip
			break
		if ship:
			_stat_labels["max_speed"].text    = "%d m/s"    % int(ship.max_speed)
			_stat_labels["thrust"].text       = "%d px/s²"  % int(ship.thrust_force)
			_stat_labels["rotation"].text     = "%.1f rad/s" % ship.rotation_speed
			_stat_labels["beam_rate"].text    = "%.0f u/s"  % ship._mining_beam.mining_rate
			_stat_labels["beam_range"].text   = "%d m"      % int(ship._mining_beam.beam_range)
			_stat_labels["target_range"].text = "%d m"      % int(ship.target_range)
		_stat_labels["cargo_cap"].text = "%d kg" % int(GameState.cargo_capacity)

	# ── Installed modules ─────────────────────────────────────────────────────
	for child in _installed_rows.get_children():
		child.queue_free()

	if GameState.installed_modules.is_empty():
		_installed_rows.add_child(_dim_label("  No modules installed"))
	else:
		for id: String in GameState.installed_modules:
			var m := GameState.module_registry.get(id) as ShipModule
			if m == null:
				continue
			var row := _make_row()
			_row_label(row, m.display_name,  false, Control.SIZE_EXPAND_FILL)
			_row_label(row, m.description,   false, Control.SIZE_EXPAND_FILL)
			_installed_rows.add_child(row)

	# ── Cargo manifest ────────────────────────────────────────────────────────
	var used := GameState.get_cargo_used()
	var cap  := GameState.cargo_capacity

	if _cargo_bar:
		_cargo_bar.max_value = cap
		_cargo_bar.value     = used
		var fill := StyleBoxFlat.new()
		fill.bg_color = GREEN if (used / maxf(cap, 1.0)) < 0.85 else RED
		_cargo_bar.add_theme_stylebox_override("fill", fill)
	if _cargo_lbl:
		_cargo_lbl.text = "%d / %d kg" % [int(used), int(cap)]

	for child in _cargo_rows.get_children():
		child.queue_free()

	if GameState.player_inventory.is_empty():
		_cargo_rows.add_child(_dim_label("  Cargo hold is empty"))
		return

	for res_id: String in GameState.player_inventory:
		var qty: int  = GameState.player_inventory[res_id]
		var w: float  = qty * GameState.RESOURCE_WEIGHTS.get(res_id, 1.0)
		var res       := GameState.resource_registry.get(res_id) as ResourceType
		var name_str  := res.display_name if res else res_id.replace("_", " ").capitalize()
		var row       := _make_row()
		_row_label(row, name_str,            false, Control.SIZE_EXPAND_FILL)
		_row_label(row, "%d units" % qty,    false, 90)
		_row_label(row, "%d kg"    % int(w), false, 70)
		_cargo_rows.add_child(row)

func _on_buy_module(id: String) -> void:
	if GameState.install_module(id):
		_refresh_shop()
		_refresh_hangar()

func _refresh_market() -> void:
	if _market_rows == null or _station == null or _station.market == null:
		return

	for child in _market_rows.get_children():
		child.queue_free()
	_market_sparklines.clear()

	var resources := GameState.resource_registry
	var i := 0
	for res_id: String in resources:
		var res       := resources[res_id] as ResourceType
		var mid_price:  float = _station.market.get_price(res_id, res.base_value)
		var buy_price:  float = _station.market.get_buy_price(res_id, res.base_value)
		var sell_price: float = _station.market.get_sell_price(res_id, res.base_value)
		var in_cargo:   int   = GameState.player_inventory.get(res_id, 0)
		var trend:      String = _price_trend(_station.market, res_id, mid_price)
		var trend_color: Color = GREEN if trend == "▲" else (RED if trend == "▼" else TEXT_DIM)

		var row := _make_row()
		if i % 2 == 1:
			var row_bg := ColorRect.new()
			row_bg.color = ROW_ALT
			row_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			row_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(row_bg)
			row.move_child(row_bg, 0)

		_row_label(row, res.display_name,        false, Control.SIZE_EXPAND_FILL)
		_row_label(row, "%.0f bux" % buy_price,  false, 72)
		_row_label(row, "%.0f bux" % sell_price, false, 72)
		row.add_child(_row_label_node(trend, FONT_SMALL, trend_color, 24))
		_row_label(row, "%d u" % in_cargo,        false, 52)

		# Inline sparkline — 24h view (last half of the 48h history)
		var spark := PriceSparkline.new()
		spark.custom_minimum_size = Vector2(80.0, 0.0)
		spark.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var history := _station.market.get_price_history(res_id)
		spark.set_data(history.slice(history.size() >> 1), res.color)
		row.add_child(spark)
		_market_sparklines[res_id] = spark

		var sell_btn := Button.new()
		sell_btn.text = "SELL ALL"
		sell_btn.focus_mode = Control.FOCUS_NONE
		sell_btn.custom_minimum_size = Vector2(88.0, 0.0)
		sell_btn.add_theme_font_size_override("font_size", FONT_SMALL)
		sell_btn.disabled = (in_cargo == 0)
		sell_btn.pressed.connect(_on_sell_all.bind(res_id))
		row.add_child(sell_btn)

		_market_rows.add_child(row)
		i += 1

	_refresh_shop()
	_refresh_charts()

func _refresh_shop() -> void:
	if _shop_rows == null:
		return
	for child in _shop_rows.get_children():
		child.queue_free()

	# Group modules by category for display
	var categories: Array[String] = ["speed", "mining", "cargo"]
	var cat_labels: Dictionary = { "speed": "PILOTING & SPEED", "mining": "MINING", "cargo": "CARGO" }

	for cat: String in categories:
		var has_any := false
		for id: String in GameState.module_registry:
			var m := GameState.module_registry[id] as ShipModule
			if m and m.category == cat:
				has_any = true
				break
		if not has_any:
			continue

		var cat_lbl := Label.new()
		cat_lbl.text = cat_labels.get(cat, cat.to_upper())
		cat_lbl.add_theme_font_size_override("font_size", FONT_SMALL)
		cat_lbl.add_theme_color_override("font_color", TEXT_DIM)
		cat_lbl.custom_minimum_size = Vector2(0.0, 20.0)
		_shop_rows.add_child(cat_lbl)

		for id: String in GameState.module_registry:
			var m := GameState.module_registry[id] as ShipModule
			if m == null or m.category != cat:
				continue
			var installed := GameState.is_module_installed(id)
			var can_afford := GameState.player_funds >= m.cost

			var row := _make_row()
			row.custom_minimum_size = Vector2(0.0, 32.0)

			var name_lbl := Label.new()
			name_lbl.text = m.display_name
			name_lbl.add_theme_font_size_override("font_size", FONT_BODY)
			name_lbl.add_theme_color_override("font_color", LOCKED if installed else TEXT)
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_lbl)

			var desc_lbl := Label.new()
			desc_lbl.text = m.description
			desc_lbl.add_theme_font_size_override("font_size", FONT_SMALL)
			desc_lbl.add_theme_color_override("font_color", TEXT_DIM)
			desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(desc_lbl)

			var cost_lbl := Label.new()
			cost_lbl.text = "%.0f bux" % m.cost
			cost_lbl.add_theme_font_size_override("font_size", FONT_SMALL)
			cost_lbl.add_theme_color_override("font_color", GREEN if can_afford else RED)
			cost_lbl.custom_minimum_size = Vector2(72.0, 0.0)
			row.add_child(cost_lbl)

			var btn := Button.new()
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(88.0, 0.0)
			btn.add_theme_font_size_override("font_size", FONT_SMALL)
			if installed:
				btn.text = "INSTALLED"
				btn.disabled = true
			elif not can_afford:
				btn.text = "BUY"
				btn.disabled = true
			else:
				btn.text = "BUY"
				btn.pressed.connect(_on_buy_module.bind(id))
			row.add_child(btn)

			_shop_rows.add_child(row)

func _refresh_charts() -> void:
	for res_id: String in _chart_sparklines:
		var spark := _chart_sparklines[res_id] as PriceSparkline
		if not is_instance_valid(spark):
			continue
		var res   := GameState.resource_registry.get(res_id) as ResourceType
		var color := res.color if res else Color.WHITE
		spark.set_data(_station.market.get_price_history(res_id), color)

func _on_price_updated(res_id: String, _new_price: float) -> void:
	# Live-update inline sparkline without rebuilding rows
	if _market_sparklines.has(res_id):
		var spark := _market_sparklines[res_id] as PriceSparkline
		if is_instance_valid(spark):
			var history := _station.market.get_price_history(res_id)
			var res     := GameState.resource_registry.get(res_id) as ResourceType
			spark.set_data(history.slice(history.size() >> 1), res.color if res else Color.WHITE)
	# Update 48h chart if it has an entry
	if _chart_sparklines.has(res_id):
		var spark := _chart_sparklines[res_id] as PriceSparkline
		if is_instance_valid(spark):
			var res := GameState.resource_registry.get(res_id) as ResourceType
			spark.set_data(_station.market.get_price_history(res_id), res.color if res else Color.WHITE)

func _price_trend(market: Market, res_id: String, current_price: float) -> String:
	var history: Array = market.get_price_history(res_id)
	if history.size() < 3:
		return "—"
	# Compare current to the mean of the last few recorded prices
	var sample := history.slice(maxi(history.size() - 5, 0))
	var avg: float = 0.0
	for p in sample:
		avg += float(p)
	avg /= sample.size()
	if current_price > avg * 1.02:
		return "▲"
	elif current_price < avg * 0.98:
		return "▼"
	return "—"

func _on_sell_all(res_id: String) -> void:
	_station.sell_to_station(res_id)
	_refresh_market()
	_refresh_hangar()

# ── Widget helpers ────────────────────────────────────────────────────────────

## Returns a ScrollContainer (child 0 = VBoxContainer) sized to fill its parent.
func _make_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal  = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical    = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)
	return scroll

func _section(parent: VBoxContainer, title: String) -> void:
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", FONT_SMALL)
	lbl.add_theme_color_override("font_color", ACCENT)
	parent.add_child(lbl)
	parent.add_child(_make_hsep())

func _kv_row(parent: VBoxContainer, key: String, value: String) -> void:
	var row := _make_row()
	var k   := Label.new()
	k.text = key
	k.add_theme_font_size_override("font_size", FONT_BODY)
	k.add_theme_color_override("font_color", TEXT_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(k)
	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", FONT_BODY)
	v.add_theme_color_override("font_color", TEXT)
	row.add_child(v)
	parent.add_child(row)

func _make_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0.0, 28.0)
	return row

func _row_label(parent: HBoxContainer, label_text: String, is_header: bool, width) -> void:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", FONT_SMALL)
	lbl.add_theme_color_override("font_color", ACCENT if is_header else TEXT_DIM)
	lbl.clip_text = false
	if width == Control.SIZE_EXPAND_FILL:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		lbl.custom_minimum_size = Vector2(float(width), 0.0)
	parent.add_child(lbl)

## Like _row_label but returns the Label for further customisation (e.g. color).
func _row_label_node(label_text: String, font_size: int, color: Color, width: int) -> Label:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.custom_minimum_size = Vector2(float(width), 0.0)
	return lbl

func _dim_label(label_text: String) -> Label:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", FONT_BODY)
	lbl.add_theme_color_override("font_color", TEXT_DIM)
	return lbl

func _spacer(parent: VBoxContainer, height: float) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0.0, height)
	parent.add_child(s)

func _make_hsep() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_color_override("color", SEP_COLOR)
	return sep
