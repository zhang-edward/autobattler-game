class_name DraftScreen
extends VBoxContainer

## The draft (mockup 09), the offseason's Draft step. Draft order down the
## left, the prospects board in the middle, the selected prospect on the
## right with Scout and Draft. AI teams pick one after another (a short beat
## each) until the player is on the clock.
##
## Unscouted prospects show only a couple of stats and no potential ("?").
## The board isn't ranked: a buzz icon next to a prospect's name (🔥 the
## scouts like them, ❄ they're cooling on them; the stories on hover) says
## what the news has said, and the scouts are mostly right.
##
## Before the draft starts it's the Draft tab: just the prospects, to look
## over and scout.

signal changed
## The draft's own Continue button (top right), enabled once the player has
## picked or passed. The offseason screen moves on when it's pressed.
signal continue_pressed

## Set by the offseason screen: what Continue says ("START SEASON 2").
var continue_text := "CONTINUE"

const ORDER_WIDTH := 330.0
const DETAIL_WIDTH := 480.0
const ROW_HEIGHT := 58.0
const AI_PICK_SECONDS := 0.35
const STAT_WIDTH := 44.0
## Prospects table columns after the name: header and width.
const COLUMNS := [["Lv", 32.0], ["Type", 112.0], ["Potential", 88.0]]
const STATUS_WIDTH := 150.0

## Stays selected between visits.
static var selected: Hero

var draft: Draft
var _player: Team
var _banner: HBoxContainer
var _order_list: VBoxContainer
var _rows: VBoxContainer
## Prospect -> their row in the table.
var _row_panels := {}
var _scroll: ScrollContainer
var _detail: PanelContainer
var _timer: Timer


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	draft = League.draft
	_player = League.player_team()
	_banner = UIStyle.hbox(16)
	add_child(_banner)
	var body := UIStyle.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)

	if draft.has_started():
		_order_list = UIStyle.vbox(4)
		var order_panel := UIStyle.panel(_order_list, 14)
		order_panel.custom_minimum_size.x = ORDER_WIDTH
		body.add_child(order_panel)

	var table := UIStyle.vbox(6)
	table.add_child(_table_header())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows = UIStyle.vbox(4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	table.add_child(_scroll)
	var table_panel := UIStyle.panel(table, 16)
	table_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(table_panel)

	_detail = PanelContainer.new()
	_detail.custom_minimum_size.x = DETAIL_WIDTH
	var s := UIStyle.box(UIStyle.PANEL, UIStyle.RADIUS, UIStyle.PLAYER.darkened(0.15), 2)
	s.set_content_margin_all(18)
	_detail.add_theme_stylebox_override("panel", s)
	body.add_child(_detail)

	_timer = Timer.new()
	_timer.wait_time = AI_PICK_SECONDS
	_timer.timeout.connect(_on_timer)
	add_child(_timer)
	if not draft.is_available(selected):
		selected = draft.available()[0] if not draft.available().is_empty() else null
	_refresh()
	if draft.has_started():
		_timer.start()
	# The rows have no size until they've been laid out.
	await get_tree().process_frame
	await get_tree().process_frame
	if _row_panels.has(selected):
		_scroll.ensure_control_visible(_row_panels[selected])


## AI teams pick one at a time; the timer stops when it's the player's turn.
func _on_timer() -> void:
	var team := draft.team_on_clock()
	if team == null or team == _player:
		return
	draft.ai_pick()
	if selected != null and not draft.is_available(selected):
		selected = draft.available()[0] if not draft.available().is_empty() else null
	_refresh()
	changed.emit()


## Whether the player has made (or passed) their pick.
func player_done() -> bool:
	# With several picks, done after the last one.
	var number := draft.last_pick_number_of(_player)
	return number == 0 or draft.picks.size() >= number


# ----- refresh -----

func _refresh() -> void:
	_build_banner()
	if draft.has_started():
		_build_order()
	_build_rows()
	_build_detail()


func _build_banner() -> void:
	_clear(_banner)
	if not draft.has_started():
		_banner.add_child(UIStyle.label("SEASON %d DRAFT" % draft.season, 24, UIStyle.TEXT, 800))
		if League.is_generational_draft(draft.season):
			var tag := UIStyle.pill("GENERATIONAL CLASS", UIStyle.GOLD, true, 13)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_banner.add_child(tag)
		return
	var on_clock := draft.team_on_clock()
	var pill := PanelContainer.new()
	var text := UIStyle.hbox(12)
	if on_clock == _player:
		text.add_child(UIStyle.label("●", 16, UIStyle.PLAYER))
		text.add_child(UIStyle.label("You're on the clock", 20, UIStyle.PLAYER, 700))
		text.add_child(UIStyle.label("Pick %d of %d" % [draft.current_pick_number(), draft.order.size()], 20, UIStyle.TEXT))
	elif on_clock != null:
		text.add_child(UIStyle.label("Pick %d of %d" % [draft.current_pick_number(), draft.order.size()], 20, UIStyle.TEXT, 700))
		text.add_child(UIStyle.label("%s picking…" % on_clock.team_name, 20, UIStyle.MUTED))
	else:
		text.add_child(UIStyle.label("Draft complete", 20, UIStyle.WIN, 700))
	if League.is_generational_draft(draft.season):
		text.add_child(UIStyle.label("· Generational class", 20, UIStyle.GOLD, 700))
	for label in text.get_children():
		(label as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s := UIStyle.box(UIStyle.PLAYER_ROW if on_clock == _player else UIStyle.PANEL, 10,
		UIStyle.PLAYER if on_clock == _player else UIStyle.BORDER, 1)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	pill.add_theme_stylebox_override("panel", s)
	pill.add_child(text)
	_banner.add_child(pill)
	if on_clock == _player:
		var pass_button := UIStyle.secondary_button("Pass", 17)
		pass_button.custom_minimum_size = Vector2(100, 48)
		pass_button.tooltip_text = "Skip your pick"
		pass_button.pressed.connect(func() -> void:
			draft.make_pick(null)
			_after_player_pick())
		_banner.add_child(pass_button)
	_banner.add_child(UIStyle.spacer())
	var next_season := League.season + 1
	var info := UIStyle.label("Roster %d / %d    Salaries next season %s" % [_player.roster_count(), Team.MAX_ROSTER,
		UIStyle.money(ContractRules.payroll_in_season(_player, next_season))], 17, UIStyle.TEXT.darkened(0.08))
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner.add_child(info)
	var go := UIStyle.primary_button(continue_text, 20)
	go.custom_minimum_size = Vector2(280, 52)
	go.disabled = not player_done()
	go.tooltip_text = "" if player_done() else "Make your pick (or pass) first"
	go.pressed.connect(func() -> void: continue_pressed.emit())
	_banner.add_child(go)


func _build_order() -> void:
	_clear(_order_list)
	_order_list.add_child(UIStyle.heading("Draft order"))
	var on_clock := draft.team_on_clock()
	var standings := League.standings()
	for i in draft.order.size():
		var team: Team = draft.order[i]
		var h := UIStyle.hbox(10)
		var number := UIStyle.label(str(i + 1), 18, UIStyle.MUTED, 600)
		number.custom_minimum_size.x = 28
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(number)
		var v := UIStyle.vbox(0)
		v.add_child(UIStyle.label(team.team_name, 16, UIStyle.PLAYER if team.is_player else UIStyle.TEXT, 700 if team.is_player else 600))
		var sub := ""
		if i < draft.picks.size():
			var hero: Hero = draft.picks[i]
			sub = "Picked %s" % hero.hero_name if hero != null else "Passed"
		elif i == draft.picks.size():
			sub = "On the clock"
		else:
			var row := standings.row_for(team)
			sub = "%d–%d" % [row.wins, row.losses] if row != null else ""
		var from := draft.original_of(i)
		if from != team:
			sub += "  ·  via %s" % UIStyle.short_team_name(from)
		v.add_child(UIStyle.label(sub, 13, UIStyle.TEXT.darkened(0.2)))
		h.add_child(v)
		var p := PanelContainer.new()
		var current := i == draft.picks.size() and on_clock != null
		var s := UIStyle.box(UIStyle.PLAYER_ROW if current else Color(0, 0, 0, 0), 8, UIStyle.PLAYER if current else Color(0, 0, 0, 0), 1)
		s.content_margin_top = 3
		s.content_margin_bottom = 3
		p.add_theme_stylebox_override("panel", s)
		p.add_child(h)
		_order_list.add_child(p)


# ----- prospects table -----

func _table_header() -> Control:
	var h := UIStyle.hbox(0)
	var name := _cell("Prospect", 0.0, 14, UIStyle.MUTED)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name)
	for column in COLUMNS:
		h.add_child(_cell(column[0], column[1], 14, UIStyle.MUTED))
	for stat in Hero.Stat.values():
		var c := _cell(UIStyle.STAT_SHORT_NAMES[stat], STAT_WIDTH, 14, UIStyle.MUTED)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(c)
	if draft.has_started():
		var status := _cell("Status", STATUS_WIDTH, 14, UIStyle.MUTED)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(status)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_child(h)
	return margin


## The rows are made once and only their contents are rebuilt, so the table
## keeps its size and its scroll position when a row is picked or drafted.
func _build_rows() -> void:
	for hero in draft.prospects:
		if not _row_panels.has(hero):
			_row_panels[hero] = _row_panel(hero)
			_rows.add_child(_row_panels[hero])
		_fill_row(_row_panels[hero], hero)


func _row_panel(hero: Hero) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			selected = hero
			_refresh())
	return row


## Removes a container's children straight away. With only queue_free they
## linger until the end of the frame next to their replacements, the layout
## briefly grows, and the prospects table loses its scroll position.
static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _fill_row(row: PanelContainer, hero: Hero) -> void:
	_clear(row)
	row.add_child(_row_content(hero))
	var is_selected := hero == selected
	var s := UIStyle.box(UIStyle.PLAYER_ROW if is_selected else UIStyle.PANEL_RAISED, 8,
		UIStyle.PLAYER if is_selected else UIStyle.PANEL_RAISED, 2 if is_selected else 0)
	s.content_margin_left = 10
	s.content_margin_right = 12
	row.add_theme_stylebox_override("panel", s)


func _row_content(hero: Hero) -> Control:
	var taken := not draft.is_available(hero)
	var dim := UIStyle.TEXT.darkened(0.45)
	var h := UIStyle.hbox(0)
	var who := UIStyle.hbox(10)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(UIStyle.portrait(hero, 40))
	var name := UIStyle.label(hero.hero_name, 18, dim if taken else UIStyle.TEXT, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(name)
	if hero.generational:
		var tag := UIStyle.pill("GENERATIONAL", UIStyle.GOLD, true, 11)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		who.add_child(tag)
	who.add_child(UIStyle.spacer())
	var buzz_icon := _buzz_icon(hero)
	h.add_child(who)
	h.add_child(_cell(str(hero.level), COLUMNS[0][1], 17, dim if taken else UIStyle.TEXT))
	h.add_child(_cell(Ability.archetype_name(hero.archetype), COLUMNS[1][1], 16, dim if taken else UIStyle.TEXT.darkened(0.08)))
	if draft.is_scouted(hero):
		var stars := UIStyle.stars(roundi(hero.overall_potential()), 15)
		stars.custom_minimum_size.x = COLUMNS[2][1]
		stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(stars)
	else:
		h.add_child(_cell("?", COLUMNS[2][1], 17, UIStyle.MUTED))
	for stat in Hero.Stat.values():
		var visible := draft.is_stat_visible(hero, stat)
		var c := _cell(str(hero.get_stat(stat)) if visible else "?", STAT_WIDTH, 18,
			(dim if taken else UIStyle.TEXT) if visible else UIStyle.MUTED, 700 if visible else 400)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(c)
	var status_text := "Available"
	var status_color := UIStyle.WIN
	if taken:
		var number := draft.pick_number_for(hero)
		status_text = "Pick %d · %s" % [number, UIStyle.short_team_name(draft.order[number - 1])]
		status_color = UIStyle.MUTED
	if draft.has_started():
		var status := _cell(status_text, STATUS_WIDTH, 15, status_color)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(status)
	UIStyle.ignore_mouse(h)
	if buzz_icon != null:
		# After ignore_mouse, so the icon still shows its tooltip.
		buzz_icon.mouse_filter = Control.MOUSE_FILTER_PASS
		who.add_child(buzz_icon)
		who.move_child(buzz_icon, 2)
	return h


## 🔥 if the news has a good word for the prospect, ❄ if it's only cooled
## on them; the stories in the tooltip. Null if they haven't been in the
## news.
static func _buzz_icon(hero: Hero) -> Label:
	var buzz := League.draft_buzz(hero)
	var stories: Array = buzz["stories"]
	if stories.is_empty():
		return null
	var icon := UIStyle.label("🔥" if buzz["good"] else "❄", 18, UIStyle.PLAYER if buzz["good"] else UIStyle.OPPONENT)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.tooltip_text = "\n".join(stories)
	return icon


static func _cell(text: String, width: float, size: int, color: Color, weight := 400) -> Label:
	var l := UIStyle.label(text, size, color, weight)
	l.custom_minimum_size.x = width
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.clip_text = true
	return l


# ----- selected prospect -----

func _build_detail() -> void:
	_clear(_detail)
	if selected == null:
		return
	var hero := selected
	var v := UIStyle.vbox(8)
	var top := UIStyle.hbox(18)
	top.add_child(UIStyle.portrait(hero, 80))
	var title := UIStyle.vbox(4)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label(hero.hero_name, 30, UIStyle.TEXT, 700))
	var sub := UIStyle.hbox(8)
	sub.add_child(UIStyle.archetype_pill(hero.archetype, 14))
	sub.add_child(UIStyle.label("Lv %d" % hero.level, 16, UIStyle.TEXT.darkened(0.1)))
	if hero.generational:
		sub.add_child(UIStyle.pill("GENERATIONAL", UIStyle.GOLD, true, 12))
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)

	v.add_child(UIStyle.section_header("Stats", "Now · Potential"))
	for stat in Hero.Stat.values():
		var row := UIStyle.hbox(8)
		var label := UIStyle.label(Hero.stat_name(stat), 17, UIStyle.TEXT.darkened(0.05))
		label.custom_minimum_size.x = 110
		row.add_child(label)
		var visible := draft.is_stat_visible(hero, stat)
		var value := UIStyle.label(str(hero.get_stat(stat)) if visible else "?", 18, UIStyle.TEXT if visible else UIStyle.MUTED, 700)
		value.custom_minimum_size.x = 40
		row.add_child(value)
		if draft.is_scouted(hero):
			row.add_child(UIStyle.stars(hero.get_potential(stat), 16))
		else:
			row.add_child(UIStyle.label("?", 17, UIStyle.MUTED))
		v.add_child(StatTip.wrap(row, stat, hero.get_stat(stat) if visible else -1))

	v.add_child(UIStyle.heading("Starting moves"))
	for info in MoveInfo.moveset(hero):
		v.add_child(MoveRow.create(info, true))

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	v.add_child(_contract_box(hero))

	var buttons := UIStyle.hbox(12)
	var scout := UIStyle.secondary_button("Scouted" if draft.is_scouted(hero) else "Scout · %d left" % draft.scout_points, 17)
	scout.custom_minimum_size = Vector2(150, 56)
	scout.disabled = draft.is_scouted(hero) or draft.scout_points <= 0 or not draft.is_available(hero) or draft.is_complete()
	scout.tooltip_text = "Reveal all of this prospect's stats and potential"
	scout.pressed.connect(func() -> void:
		draft.scout(hero)
		_refresh())
	buttons.add_child(scout)
	v.add_child(buttons)
	_detail.add_child(v)
	if not draft.has_started():
		scout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var reason := draft.pick_blocked_reason(_player, hero)
	var pick := UIStyle.primary_button("DRAFT %s" % hero.hero_name.to_upper(), 20)
	pick.custom_minimum_size.y = 56
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.disabled = reason != ""
	pick.tooltip_text = reason
	pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pick.pressed.connect(func() -> void:
		if draft.make_pick(hero):
			_after_player_pick())
	buttons.add_child(pick)


func _contract_box(hero: Hero) -> Control:
	var v := UIStyle.vbox(4)
	var top := UIStyle.hbox(8)
	top.add_child(UIStyle.label("Rookie contract", 17, UIStyle.TEXT.darkened(0.05)))
	top.add_child(UIStyle.spacer())
	top.add_child(UIStyle.label("%s · %d seasons" % [UIStyle.money(draft.rookie_salary(hero)), Draft.ROOKIE_CONTRACT_SEASONS], 18, UIStyle.TEXT, 700))
	v.add_child(top)
	var bottom := UIStyle.hbox(8)
	bottom.add_child(UIStyle.label("Salaries next season after signing", 15, UIStyle.MUTED))
	bottom.add_child(UIStyle.spacer())
	var after := ContractRules.payroll_in_season(_player, League.season + 1) + draft.rookie_salary(hero)
	bottom.add_child(UIStyle.label(UIStyle.money(after), 15, UIStyle.TEXT.darkened(0.08)))
	v.add_child(bottom)
	return UIStyle.panel(v, 14, UIStyle.PANEL_RAISED)


func _after_player_pick() -> void:
	if selected != null and not draft.is_available(selected):
		selected = draft.available()[0] if not draft.available().is_empty() else null
	_refresh()
	changed.emit()
