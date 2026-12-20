class_name FreeAgentsScreen
extends HBoxContainer

## Free Agents: the Free Agents tab in season, and the offseason's free
## agency step. The unsigned heroes (League.free_agents), best first, on
## the left; the selected one on the right with a contract length to pick
## and Sign. Signing costs a one-time fee now (League.free_agent_fee, steep
## for high potential), then their salary (League.free_agent_salary) at the
## end of every season of the deal. In the offseason the deal starts next
## season.

## Emitted after a signing (the payroll and roster changed).
signal signed(hero: Hero)

const DETAIL_WIDTH := 500.0
const ROW_HEIGHT := 58.0
const STAT_WIDTH := 52.0
const COLUMNS := [["Lv", 56.0], ["Type", 128.0], ["Potential", 104.0]]
const ASKING_WIDTH := 110.0
const FEE_WIDTH := 110.0

var _player: Team
var _selected: Hero
var _length := 2
var _rows: VBoxContainer
var _detail: PanelContainer
var _summary: Label


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	_player = League.player_team()

	var table := UIStyle.vbox(8)
	var head := UIStyle.hbox(8)
	head.add_child(UIStyle.label("FREE AGENTS", 24, UIStyle.TEXT, 800))
	head.add_child(UIStyle.spacer())
	_summary = UIStyle.label("", 16, UIStyle.MUTED)
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_summary)
	table.add_child(head)
	table.add_child(_table_header())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows = UIStyle.vbox(4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	table.add_child(scroll)
	var table_panel := UIStyle.panel(table, 18)
	table_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(table_panel)

	_detail = PanelContainer.new()
	_detail.custom_minimum_size.x = DETAIL_WIDTH
	var s := UIStyle.box(UIStyle.PANEL, UIStyle.RADIUS, UIStyle.PLAYER.darkened(0.15), 2)
	s.set_content_margin_all(18)
	_detail.add_theme_stylebox_override("panel", s)
	add_child(_detail)

	var list := League.free_agents_by_rating()
	_selected = list[0] if not list.is_empty() else null
	_refresh()


func _refresh() -> void:
	_summary.text = "%d available    Roster %d / %d    Money %s" % [League.free_agents.size(),
		_player.roster_count(), Team.MAX_ROSTER, UIStyle.money(League.money)]
	_build_rows()
	_build_detail()


# ----- table -----

func _table_header() -> Control:
	var h := UIStyle.hbox(0)
	var name := _cell("Hero", 0.0, 14, UIStyle.MUTED)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name)
	for column in COLUMNS:
		h.add_child(_cell(column[0], column[1], 14, UIStyle.MUTED))
	for stat in Hero.Stat.values():
		var c := _cell(UIStyle.STAT_SHORT_NAMES[stat], STAT_WIDTH, 14, UIStyle.MUTED)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(c)
	var fee := _cell("Signing fee", FEE_WIDTH, 14, UIStyle.MUTED)
	fee.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(fee)
	var asking := _cell("Salary", ASKING_WIDTH, 14, UIStyle.MUTED)
	asking.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(asking)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_child(h)
	return margin


func _build_rows() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var list := League.free_agents_by_rating()
	if list.is_empty():
		_rows.add_child(UIStyle.label("No free agents right now. Heroes who are waived, released, let go or undrafted show up here.", 17, UIStyle.MUTED))
		return
	for hero in list:
		_rows.add_child(_row(hero))


func _row(hero: Hero) -> Control:
	var row := PanelContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_selected = hero
			_refresh())
	var selected := hero == _selected
	var s := UIStyle.box(UIStyle.PLAYER_ROW if selected else UIStyle.PANEL_RAISED, 8,
		UIStyle.PLAYER if selected else UIStyle.PANEL_RAISED, 2 if selected else 0)
	s.content_margin_left = 10
	s.content_margin_right = 12
	row.add_theme_stylebox_override("panel", s)

	var h := UIStyle.hbox(0)
	var who := UIStyle.hbox(10)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(UIStyle.portrait(hero, 40))
	var name := UIStyle.label(hero.hero_name, 18, UIStyle.TEXT, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(name)
	if League.is_injured(hero):
		who.add_child(UIStyle.pill("INJURED", UIStyle.LOSS, true, 11))
	h.add_child(who)
	h.add_child(_cell(str(hero.level), COLUMNS[0][1], 17, UIStyle.TEXT))
	h.add_child(_cell(Ability.archetype_name(hero.archetype), COLUMNS[1][1], 16, UIStyle.TEXT.darkened(0.08)))
	var stars := UIStyle.stars(roundi(hero.overall_potential()), 15)
	stars.custom_minimum_size.x = COLUMNS[2][1]
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(stars)
	for stat in Hero.Stat.values():
		var c := _cell(str(hero.get_stat(stat)), STAT_WIDTH, 18, UIStyle.TEXT, 700)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(c)
	var fee_amount := League.free_agent_fee(hero)
	var fee := _cell(UIStyle.money(fee_amount), FEE_WIDTH, 17, UIStyle.LOSS if fee_amount > League.money else UIStyle.GOLD, 700)
	fee.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(fee)
	var asking := _cell(UIStyle.money(League.free_agent_salary(hero, _length)), ASKING_WIDTH, 17, UIStyle.TEXT)
	asking.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(asking)
	UIStyle.ignore_mouse(h)
	row.add_child(h)
	return row


static func _cell(text: String, width: float, size: int, color: Color, weight := 400) -> Label:
	var l := UIStyle.label(text, size, color, weight)
	l.custom_minimum_size.x = width
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.clip_text = true
	return l


# ----- selected hero -----

func _build_detail() -> void:
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	if _selected == null or not League.free_agents.has(_selected):
		var empty := UIStyle.label("Pick a free agent to see their details.", 17, UIStyle.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(empty)
		return
	var hero := _selected
	var v := UIStyle.vbox(8)
	var top := UIStyle.hbox(18)
	top.add_child(UIStyle.portrait(hero, 80))
	var title := UIStyle.vbox(4)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label(hero.hero_name, 30, UIStyle.TEXT, 700))
	var sub := UIStyle.hbox(8)
	sub.add_child(UIStyle.archetype_pill(hero.archetype, 14))
	sub.add_child(UIStyle.label("Lv %d" % hero.level, 16, UIStyle.TEXT.darkened(0.1)))
	if League.is_injured(hero):
		sub.add_child(UIStyle.pill("INJURED · " + League.injury_text(hero).to_upper(), UIStyle.LOSS, true, 12))
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)

	v.add_child(UIStyle.section_header("Stats", "Now · Potential"))
	for stat in Hero.Stat.values():
		var row := UIStyle.hbox(8)
		var label := UIStyle.label(Hero.stat_name(stat), 17, UIStyle.TEXT.darkened(0.05))
		label.custom_minimum_size.x = 110
		row.add_child(label)
		var value := UIStyle.label(str(hero.get_stat(stat)), 18, UIStyle.TEXT, 700)
		value.custom_minimum_size.x = 40
		row.add_child(value)
		row.add_child(UIStyle.stars(hero.get_potential(stat), 16))
		v.add_child(StatTip.wrap(row, stat, hero.get_stat(stat)))

	v.add_child(UIStyle.heading("Moves"))
	for info in MoveInfo.moveset(hero):
		v.add_child(MoveRow.create(info, true))

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	v.add_child(_contract_box(hero))

	var reason := League.sign_blocked_reason(hero, _length)
	var sign := UIStyle.primary_button("SIGN %s" % hero.hero_name.to_upper(), 20)
	sign.custom_minimum_size.y = 56
	sign.disabled = reason != ""
	sign.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sign.pressed.connect(func() -> void:
		if League.sign_free_agent(hero, _length):
			var list := League.free_agents_by_rating()
			_selected = list[0] if not list.is_empty() else null
			signed.emit(hero)
			if is_inside_tree():
				_refresh())
	v.add_child(sign)
	_detail.add_child(v)


## Contract length buttons, the salary, the signing fee, and the money
## left after paying it.
func _contract_box(hero: Hero) -> Control:
	var v := UIStyle.vbox(8)
	var lengths := UIStyle.hbox(6)
	for length in ContractRules.EXTENSION_LENGTHS:
		var on := length == _length
		var b := UIStyle.secondary_button("%d yr" % length, 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_color_override("font_color", UIStyle.PLAYER if on else UIStyle.MUTED)
		# Same padding in every state, so hovering doesn't resize the button.
		var bg := UIStyle.PLAYER_ROW if on else UIStyle.PANEL
		var border := UIStyle.PLAYER if on else UIStyle.BORDER
		b.add_theme_stylebox_override("normal", UIStyle._padded(UIStyle.box(bg, 10, border, 1), 10))
		b.add_theme_stylebox_override("hover", UIStyle._padded(UIStyle.box(bg if on else UIStyle.PANEL_RAISED, 10, border if on else UIStyle.MUTED, 1), 10))
		b.add_theme_stylebox_override("pressed", UIStyle._padded(UIStyle.box(UIStyle.BG, 10, border if on else UIStyle.MUTED, 1), 10))
		b.pressed.connect(func() -> void:
			_length = length
			_refresh())
		lengths.add_child(b)
	v.add_child(lengths)
	var salary := League.free_agent_salary(hero, _length)
	var top := UIStyle.hbox(8)
	var start := League.signing_start()
	top.add_child(UIStyle.label("Contract" if start == League.season else "Contract from %s" % League.season_text(start), 17, UIStyle.TEXT.darkened(0.05)))
	top.add_child(UIStyle.spacer())
	top.add_child(UIStyle.label("%s a season · %s" % [UIStyle.money(salary), RosterScreen._seasons(_length)], 18, UIStyle.TEXT, 700))
	v.add_child(top)
	var fee := League.free_agent_fee(hero)
	var fee_row := UIStyle.hbox(8)
	fee_row.add_child(UIStyle.label("Signing fee, paid now", 17, UIStyle.TEXT.darkened(0.05)))
	fee_row.add_child(UIStyle.spacer())
	fee_row.add_child(UIStyle.label(UIStyle.money(fee), 18, UIStyle.GOLD, 800))
	v.add_child(fee_row)
	var bottom := UIStyle.hbox(8)
	bottom.add_child(UIStyle.label("Money after signing", 15, UIStyle.MUTED))
	bottom.add_child(UIStyle.spacer())
	var after := League.money - fee
	bottom.add_child(UIStyle.label("%s of %s" % [UIStyle.money(after) if after >= 0 else "−" + UIStyle.money(-after), UIStyle.money(League.money)], 15,
		UIStyle.LOSS if after < 0 else UIStyle.TEXT.darkened(0.08)))
	v.add_child(bottom)
	return UIStyle.panel(v, 14, UIStyle.PANEL_RAISED)
