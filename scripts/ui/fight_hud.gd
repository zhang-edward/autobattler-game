class_name FightHud
extends Control

## The fight HUD (mockups 02 and 03), built in code over a Skirmish:
##   Top     each team's hero on the field (portrait, name), team health,
##           pressure bar, super meter and benched heroes; in the middle the
##           rounds won, VS and the round number.
##   Bottom  the player's Tag In cards (with each hero's tag-in move and
##           their rest after tagging out) and the Super button.
## It only reads the Skirmish and calls request_tag / request_super.

const MARGIN := 36.0
const TOP := 26.0
const PORTRAIT_SIZE := 100.0
const SIDE_WIDTH := 740.0
const BOTTOM_HEIGHT := 132.0
const TAG_CARD_SIZE := Vector2(270, 76)
const SUPER_CARD_SIZE := Vector2(420, 76)
const PRESSURE_COLOR := Color("5aa8f5")
const PRESSURE_BROKEN := Color("4a5263")
const SUPER_READY_PULSE := 0.35


var skirmish: Skirmish

## Per side: {portrait, hero, name, health_text, health, pressure, meter, team_row}
var _views := {}
var _dots := {}
var _round_label: Label
var _timer_label: Label
var _tag_cards: Array[Dictionary] = []
var _super_name: Label
var _super_status: Label
var _super_fill: SuperFill
var _super_card: PanelContainer
## The Super heading, card and the divider before them; hidden until
## supers are in.
var _super_parts: Array[Control] = []
## The bottom bar; hidden once the round is decided.
var _bottom: PanelContainer


static func create(skirmish_: Skirmish) -> FightHud:
	var hud := FightHud.new()
	hud.skirmish = skirmish_
	return hud


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()
	_build_top()
	_build_bottom()


func _process(_delta: float) -> void:
	if skirmish == null or not is_instance_valid(skirmish):
		return
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		_update_side(side)
	_update_round()
	_bottom.visible = not skirmish.is_finished()
	if _bottom.visible:
		_update_tag_cards()
		_update_super()


# ----- top -----

func _build_top() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = MARGIN
	row.offset_right = -MARGIN
	row.offset_top = TOP
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(_side_view(Skirmish.Side.A))
	var middle := UIStyle.vbox(4)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vs_row := UIStyle.hbox(22)
	vs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots[Skirmish.Side.A] = RoundDots.create(UIStyle.PLAYER, false)
	_dots[Skirmish.Side.B] = RoundDots.create(UIStyle.OPPONENT, true)
	vs_row.add_child(_dots[Skirmish.Side.A])
	vs_row.add_child(_outlined(UIStyle.label("VS", 60, UIStyle.GOLD, 700, true)))
	vs_row.add_child(_dots[Skirmish.Side.B])
	middle.add_child(vs_row)
	_round_label = _outlined(UIStyle.label("", 18, UIStyle.TEXT))
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_round_label)
	_timer_label = _outlined(UIStyle.label("", 40, UIStyle.TEXT, 700))
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_timer_label)
	row.add_child(middle)
	row.add_child(_side_view(Skirmish.Side.B))
	UIStyle.ignore_mouse(row)


func _side_view(side: Skirmish.Side) -> Control:
	var is_a := side == Skirmish.Side.A
	var color := UIStyle.PLAYER if is_a else UIStyle.OPPONENT
	var h := UIStyle.hbox(16)
	h.custom_minimum_size.x = SIDE_WIDTH

	var frame := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, color, 2)
	s.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", s)
	frame.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var v := UIStyle.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(10)
	var name := _outlined(UIStyle.label("", 28, UIStyle.TEXT, 700))
	var health_text := _outlined(UIStyle.label("", 18, UIStyle.TEXT.darkened(0.1)))
	health_text.size_flags_vertical = Control.SIZE_SHRINK_END
	if is_a:
		name_row.add_child(name)
		name_row.add_child(UIStyle.spacer())
		name_row.add_child(health_text)
	else:
		name_row.add_child(health_text)
		name_row.add_child(UIStyle.spacer())
		name_row.add_child(name)
	v.add_child(name_row)
	var health := _bar(color, 28, not is_a)
	v.add_child(health)
	var pressure := _bar(PRESSURE_COLOR, 7, not is_a)
	var dividers := Control.new()
	dividers.set_anchors_preset(Control.PRESET_FULL_RECT)
	dividers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dividers.draw.connect(_draw_segment_dividers.bind(dividers, pressure))
	pressure.add_child(dividers)
	v.add_child(_labelled_bar("PRESSURE", PRESSURE_COLOR, pressure, is_a))
	var meter := _bar(UIStyle.GOLD, 7, not is_a)
	v.add_child(_labelled_bar("SUPER", UIStyle.GOLD, meter, is_a))
	var team_row := UIStyle.hbox(8)
	team_row.alignment = BoxContainer.ALIGNMENT_BEGIN if is_a else BoxContainer.ALIGNMENT_END
	v.add_child(team_row)

	if is_a:
		h.add_child(frame)
		h.add_child(v)
	else:
		h.add_child(v)
		h.add_child(frame)
	_views[side] = {
		"frame": frame, "hero": null, "name": name, "health_text": health_text,
		"health": health, "pressure": pressure, "pressure_dividers": dividers, "meter": meter, "team_row": team_row,
	}
	return h


func _draw_segment_dividers(dividers: Control, bar: ProgressBar) -> void:
	var segments := roundi(bar.max_value / PressureBar.SEGMENT_SIZE)
	for i in range(1, segments):
		var x := dividers.size.x * i / segments
		dividers.draw_line(Vector2(x, 0), Vector2(x, dividers.size.y), Color(UIStyle.BG, 0.9), 2.0)


func _labelled_bar(title: String, color: Color, bar: ProgressBar, label_first: bool) -> Control:
	var row := UIStyle.hbox(10)
	var label := _outlined(UIStyle.label(title, 12, color, 700))
	label.custom_minimum_size.x = 72
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if label_first else HORIZONTAL_ALIGNMENT_RIGHT
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if label_first:
		row.add_child(label)
		row.add_child(bar)
	else:
		row.add_child(bar)
		row.add_child(label)
	return row


static func _bar(color: Color, height: float, from_right: bool) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if from_right else ProgressBar.FILL_BEGIN_TO_END
	var radius := int(minf(height * 0.5, 6.0))
	bar.add_theme_stylebox_override("background", UIStyle.box(Color(UIStyle.BG, 0.85), radius, UIStyle.BORDER, 1))
	bar.add_theme_stylebox_override("fill", UIStyle.box(color, radius, color, 0))
	return bar


## Text over the arena needs an outline to read against the background.
static func _outlined(label: Label) -> Label:
	label.add_theme_color_override("font_outline_color", Color(UIStyle.BG, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _update_side(side: Skirmish.Side) -> void:
	var view: Dictionary = _views[side]
	var active := skirmish.active_for(side)
	if not is_instance_valid(active):
		active = null
	if active != view["hero"]:
		view["hero"] = active
		_set_active_hero(side, active)
	var health := skirmish.health_for(side)
	if health != null:
		var bar: ProgressBar = view["health"]
		bar.max_value = health.max_value
		bar.value = health.value
		(view["health_text"] as Label).text = "%s / %s" % [UIStyle.thousands(roundi(health.value)), UIStyle.thousands(roundi(health.max_value))]
	var pressure := skirmish.pressure_bar_for(side)
	(view["pressure"] as Control).get_parent().visible = pressure != null
	if pressure != null:
		var bar: ProgressBar = view["pressure"]
		if bar.max_value != pressure.max_value:
			(view["pressure_dividers"] as Control).queue_redraw()
		bar.max_value = pressure.max_value
		bar.value = pressure.value
		(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = PRESSURE_BROKEN if pressure.is_broken else PRESSURE_COLOR
	var meter := skirmish.meter_for(side)
	(view["meter"] as Control).get_parent().visible = meter != null
	if meter != null:
		var bar: ProgressBar = view["meter"]
		bar.max_value = SuperMeter.MAX_VALUE
		bar.value = meter.value
		bar.modulate = Color(1, 1, 1).lightened(_pulse()) if meter.is_full() else Color.WHITE


## The fighter on the field changed (a tag): new portrait, name and bench
## chips. Fighters from the Skirmish Runner have no league hero, so no
## portrait.
func _set_active_hero(side: Skirmish.Side, active: SkirmishEntity) -> void:
	var hero: Hero = active.entity_config.hero if active != null else null
	var view: Dictionary = _views[side]
	var frame: PanelContainer = view["frame"]
	for child in frame.get_children():
		child.queue_free()
	if hero != null:
		frame.add_child(UIStyle.portrait(hero, PORTRAIT_SIZE - 4))
	(view["name"] as Label).text = active.entity_config.entity_name if active != null else ""
	var team_row: HBoxContainer = view["team_row"]
	for child in team_row.get_children():
		child.queue_free()
	var benched: Array[Control] = []
	for entity in skirmish.team_for(side):
		if entity != active:
			benched.append(_bench_chip(entity.entity_config))
	for chip in benched:
		team_row.add_child(chip)


static func _bench_chip(config: EntityConfig) -> Control:
	var h := UIStyle.hbox(8)
	h.add_child(UIStyle.portrait(config.hero, 32))
	var name := UIStyle.label(config.entity_name, 17, UIStyle.TEXT, 600)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name)
	var p := PanelContainer.new()
	var s := UIStyle.box(Color(UIStyle.PANEL_RAISED, 0.9), 8, UIStyle.BORDER, 1)
	s.content_margin_left = 5
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	p.add_child(h)
	UIStyle.ignore_mouse(p)
	return p


func _update_round() -> void:
	_timer_label.text = "OVERTIME" if skirmish.is_overtime() else str(ceili(skirmish.time_left()))
	var info := skirmish.round_info
	if info.is_empty():
		_round_label.text = ""
		_dots[Skirmish.Side.A].visible = false
		_dots[Skirmish.Side.B].visible = false
		return
	var to_win: int = info.get("to_win", LeagueMatch.ROUNDS_TO_WIN)
	_round_label.text = "Round %d" % info["round"]
	(_dots[Skirmish.Side.A] as RoundDots).set_won(info["wins_a"], to_win)
	(_dots[Skirmish.Side.B] as RoundDots).set_won(info["wins_b"], to_win)


## One dot per round needed to win (2, or 3 in the post-season): filled for
## each round that side has won.
class RoundDots extends Control:
	const SPACING := 24.0
	var color := Color.WHITE
	var mirrored := false
	var won := 0
	var to_win := LeagueMatch.ROUNDS_TO_WIN

	static func create(color_: Color, mirrored_: bool) -> RoundDots:
		var d := RoundDots.new()
		d.color = color_
		d.mirrored = mirrored_
		d.custom_minimum_size = Vector2(18 + (d.to_win - 1) * SPACING, 20)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return d

	func set_won(count: int, to_win_: int) -> void:
		if count != won or to_win_ != to_win:
			won = count
			to_win = to_win_
			custom_minimum_size.x = 18 + (to_win - 1) * SPACING
			queue_redraw()

	func _draw() -> void:
		for i in to_win:
			# Fill from the VS outwards
			var slot := i if mirrored else to_win - 1 - i
			var center := Vector2(9 + slot * 24, size.y * 0.5)
			if i < won:
				draw_circle(center, 8, color)
			else:
				draw_circle(center, 8, Color(UIStyle.BG, 0.7))
				draw_arc(center, 7.5, 0, TAU, 24, UIStyle.MUTED, 1.5, true)


# ----- bottom -----

func _build_bottom() -> void:
	var panel := PanelContainer.new()
	var s := UIStyle.box(Color(UIStyle.PANEL, 0.96))
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", s)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = MARGIN
	panel.offset_right = -MARGIN
	panel.offset_bottom = -24
	panel.offset_top = -24 - BOTTOM_HEIGHT
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	_bottom = panel

	var row := UIStyle.hbox(20)
	panel.add_child(row)
	var tags := UIStyle.vbox(8)
	tags.add_child(UIStyle.heading("Tag in", UIStyle.PLAYER))
	var cards := UIStyle.hbox(12)
	for entity in skirmish.team_for(Skirmish.Side.A):
		cards.add_child(_tag_card(entity))
	tags.add_child(cards)
	row.add_child(tags)
	row.add_child(UIStyle.spacer())
	var line := ColorRect.new()
	line.color = UIStyle.BORDER
	line.custom_minimum_size.x = 1
	row.add_child(line)
	var super_box := UIStyle.vbox(8)
	super_box.add_child(UIStyle.heading("Super", UIStyle.GOLD))
	super_box.add_child(_build_super_card())
	row.add_child(super_box)
	_super_parts = [line, super_box]


func _tag_card(entity: SkirmishEntity) -> Control:
	var hero := entity.entity_config.hero
	var fighter_name := entity.entity_config.entity_name
	var card := PanelContainer.new()
	card.custom_minimum_size = TAG_CARD_SIZE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var tag_in := entity.entity_config.tag_in_ability
	var move_name := tag_in.ability_name if tag_in != null else ""
	card.tooltip_text = "Tag in %s" % fighter_name
	if tag_in != null:
		var info := MoveInfo.for_tag_in(tag_in, entity.entity_config)
		card.tooltip_text += "\nLeaps in with %s (%s)" % [info.move_name, info.power]
	var h := UIStyle.hbox(12)
	h.add_child(UIStyle.portrait(hero, 52))
	var v := UIStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIStyle.label(fighter_name, 18, UIStyle.TEXT, 700))
	var sub := UIStyle.label(move_name, 14, UIStyle.MUTED)
	v.add_child(sub)
	h.add_child(v)
	var icon_holder := Control.new()
	icon_holder.custom_minimum_size = Vector2(40, 40)
	icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := BoostIcon.new()
	icon.boost_name = "strike_boost"
	icon.position = Vector2(20, 20)
	icon_holder.add_child(icon)
	h.add_child(icon_holder)
	card.add_child(h)
	UIStyle.ignore_mouse(h)
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			skirmish.request_tag(Skirmish.Side.A, entity))
	_tag_cards.append({"entity": entity, "card": card, "icon": icon, "sub": sub, "move": move_name, "state": ""})
	return card


func _update_tag_cards() -> void:
	for entry in _tag_cards:
		var entity: SkirmishEntity = entry["entity"]
		var card: PanelContainer = entry["card"]
		var valid := is_instance_valid(entity)
		card.visible = valid and not skirmish.is_finished() and not entity.is_active and not entity.is_dead
		if not card.visible:
			continue
		var can_tag := skirmish.can_request_tag(Skirmish.Side.A, entity) and not skirmish.director.is_busy()
		var charge := skirmish.tag_charge(entity)
		var icon: BoostIcon = entry["icon"]
		if not is_equal_approx(icon.fraction, charge):
			icon.fraction = charge
		icon.modulate.a = 1.0 if charge >= 1.0 else 0.4
		var state := "%s-%s" % [can_tag, charge >= 1.0]
		if state == entry["state"]:
			continue
		entry["state"] = state
		var s := UIStyle.box(UIStyle.PANEL_RAISED if can_tag else UIStyle.PANEL, 10,
			UIStyle.PLAYER.darkened(0.25) if can_tag else UIStyle.BORDER, 1)
		s.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", s)
		card.modulate.a = 1.0 if can_tag else 0.55
		var sub: Label = entry["sub"]
		sub.text = entry["move"] if charge >= 1.0 else "Recharging"


func _build_super_card() -> Control:
	_super_card = PanelContainer.new()
	_super_card.custom_minimum_size = SUPER_CARD_SIZE
	_super_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.GOLD.darkened(0.55), 1)
	s.set_content_margin_all(0)
	_super_card.add_theme_stylebox_override("panel", s)
	_super_fill = SuperFill.new()
	_super_card.add_child(_super_fill)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	var h := UIStyle.hbox(14)
	var bolt := UIStyle.label("⚡", 26, UIStyle.GOLD)
	bolt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bolt)
	_super_name = UIStyle.label("", 21, UIStyle.TEXT, 700)
	_super_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_super_name)
	h.add_child(UIStyle.spacer())
	_super_status = UIStyle.label("", 16, UIStyle.TEXT.darkened(0.1))
	_super_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_super_status)
	margin.add_child(h)
	_super_card.add_child(margin)
	UIStyle.ignore_mouse(margin)
	_super_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_super_card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			skirmish.request_super(Skirmish.Side.A))
	return _super_card


func _update_super() -> void:
	var hero := skirmish.active_for(Skirmish.Side.A)
	_super_name.text = hero.entity_config.super_name() if hero != null and is_instance_valid(hero) else ""
	var meter := skirmish.meter_for(Skirmish.Side.A)
	for part in _super_parts:
		part.visible = meter != null
	if meter == null:
		return
	var fraction := meter.value / SuperMeter.MAX_VALUE
	_super_fill.fraction = fraction
	_super_card.visible = not skirmish.is_finished()
	if skirmish.is_super_requested(Skirmish.Side.A):
		_super_status.text = "Ready next"
		_super_status.add_theme_color_override("font_color", UIStyle.GOLD)
	elif meter.is_full():
		_super_status.text = "READY!"
		_super_status.add_theme_color_override("font_color", UIStyle.GOLD.lightened(_pulse()))
	else:
		_super_status.text = "%d%%" % floori(fraction * 100.0)
		_super_status.add_theme_color_override("font_color", UIStyle.TEXT.darkened(0.1))
	# Dimmed while the hero is knocked down: no supers until they're up.
	if skirmish.is_side_down(Skirmish.Side.A):
		_super_card.modulate = Color(1, 1, 1, 0.55)
	elif meter.is_full():
		_super_card.modulate = Color(1, 1, 1).lightened(_pulse() * 0.5)
	else:
		_super_card.modulate = Color.WHITE


## The super card's charge: a gold wash filling from the left and a bright
## line along the bottom.
class SuperFill extends Control:
	var fraction := 0.0:
		set(value):
			if not is_equal_approx(value, fraction):
				fraction = value
				queue_redraw()

	func _draw() -> void:
		var w := size.x * clampf(fraction, 0.0, 1.0)
		if w <= 0.0:
			return
		draw_rect(Rect2(1, 1, maxf(w - 2, 0), size.y - 2), Color(UIStyle.GOLD, 0.2))
		draw_rect(Rect2(1, size.y - 5, maxf(w - 2, 0), 4), UIStyle.GOLD)


## 0 to SUPER_READY_PULSE and back, about once a second.
static func _pulse() -> float:
	return (sin(Time.get_ticks_msec() / 160.0) * 0.5 + 0.5) * SUPER_READY_PULSE
