class_name TradeScreen
extends HBoxContainer

## Trade (mockups 13-13d): the Trade tab in season, and the offseason's
## Trade button. Your team on the left, the trade partner on the right
## (Change team), the deal in the middle: what you give and get with their
## value in gems, and how interested the other team is. Each hero's ⓘ opens
## their stats and moveset (HeroInfoDialog). Propose shows
## Trade Accepted or Trade Declined (with the other manager's answer).
## Draft picks trade until the draft starts; before the season's over they
## show a projected range (13b).

## Emitted when the player closes Trade Accepted: Done, or View roster.
signal traded(partner: Team, view_roster: bool)

const SIDE_WIDTH := 560.0
const ROW_HEIGHT := 66.0
const DEAL_ROW_HEIGHT := 54.0
const SALARY_WIDTH := 96.0
const PARTNER_ROW := Color("182a45")
const BAR_SEGMENTS := 5

## The team to open on. Cleared once used.
static var start_partner: Team

## The offseason has no roster tab to jump to.
var show_roster_button := true

var _player: Team
var _partner: Team
var _give_heroes: Array[Hero] = []
var _give_picks: Array[Team] = []
var _get_heroes: Array[Hero] = []
var _get_picks: Array[Team] = []
var _partners: Array[Team] = []
var _left: PanelContainer
var _middle: VBoxContainer
var _right: PanelContainer
var _team_menu: PopupMenu


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	_player = League.player_team()
	for row in League.standings().rows:
		if not row.team.is_player:
			_partners.append(row.team)
	_partner = start_partner if start_partner != null and _partners.has(start_partner) else _partners[0]
	start_partner = null

	_left = PanelContainer.new()
	_left.custom_minimum_size.x = SIDE_WIDTH
	add_child(_left)
	_middle = UIStyle.vbox(18)
	_middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_middle)
	_right = PanelContainer.new()
	_right.custom_minimum_size.x = SIDE_WIDTH
	add_child(_right)

	_team_menu = UIStyle.popup_menu()
	_team_menu.id_pressed.connect(func(id: int) -> void:
		_partner = _partners[id]
		_get_heroes.clear()
		_get_picks.clear()
		_refresh())
	add_child(_team_menu)
	_refresh()


func _refresh() -> void:
	_build_side(_left, _player, true)
	_build_side(_right, _partner, false)
	_build_middle()


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


# ----- a team's side -----

func _build_side(panel: PanelContainer, team: Team, mine: bool) -> void:
	_clear(panel)
	var color := UIStyle.PLAYER if mine else UIStyle.OPPONENT
	var s := UIStyle.box(UIStyle.PANEL, UIStyle.RADIUS, UIStyle.BORDER, 1)
	s.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", s)
	var v := UIStyle.vbox(12)
	panel.add_child(v)

	var top := UIStyle.hbox(14)
	top.add_child(TeamBadge.create(team, 58, color))
	var title := UIStyle.vbox(0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label("YOUR TEAM" if mine else "TRADE PARTNER", 13, color, 800))
	title.add_child(UIStyle.label(team.team_name, 24, UIStyle.TEXT, 700))
	top.add_child(title)
	if not mine:
		top.add_child(UIStyle.spacer())
		var change := UIStyle.secondary_button("Change team  ▾", 16)
		change.custom_minimum_size.y = 46
		change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		change.pressed.connect(_open_team_menu.bind(change))
		top.add_child(change)
	v.add_child(top)
	v.add_child(UIStyle.label(_team_subtitle(team), 15, UIStyle.MUTED))

	var out := _give_heroes if mine else _get_heroes
	var in_ := _get_heroes if mine else _give_heroes
	v.add_child(_payroll_box(team, out, in_, color, mine))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UIStyle.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	v.add_child(scroll)

	list.add_child(UIStyle.heading("Heroes"))
	var roster := team.roster.duplicate()
	roster.sort_custom(func(a: Hero, b: Hero) -> bool: return League.hero_gems(a) > League.hero_gems(b))
	var chosen_heroes := _give_heroes if mine else _get_heroes
	for hero in roster:
		list.add_child(_hero_row(hero, chosen_heroes, mine))
	var picks := League.picks_owned_by(team)
	if not picks.is_empty():
		list.add_child(RosterScreen._gap(4))
		list.add_child(UIStyle.heading("Draft pick" if picks.size() == 1 else "Draft picks"))
		var chosen_picks := _give_picks if mine else _get_picks
		for original in picks:
			list.add_child(_pick_row(original, team, chosen_picks, mine))


## "Rookie League · this season 6–2 · 3rd of 16"
static func _team_subtitle(team: Team) -> String:
	var table := League.standings()
	var row := table.row_for(team)
	return "%s · this season %d–%d · %s of %d" % [LeagueTier.display_name(League.tier), row.wins, row.losses,
		UIStyle.ordinal(table.rank_of(team)), League.teams.size()]


func _open_team_menu(button: Button) -> void:
	_team_menu.clear()
	for i in _partners.size():
		var row := League.standings().row_for(_partners[i])
		_team_menu.add_item("%s  (%d–%d)" % [_partners[i].team_name, row.wins, row.losses], i)
	_team_menu.reset_size()
	var at := button.get_screen_position() + Vector2(button.size.x - _team_menu.size.x, button.size.y + 4)
	_team_menu.popup(Rect2i(Vector2i(at), Vector2i(0, 0)))


## Salaries after the trade: "$1.26M → $1.51M" due at the end of the
## season, and the change. (No cap: the player pays whatever they hold at
## payday.)
func _payroll_box(team: Team, out: Array[Hero], in_: Array[Hero], color: Color, mine: bool) -> Control:
	var start := League.signing_start()
	var before := ContractRules.payroll_in_season(team, start)
	var after := before
	for hero in out:
		var c := hero.contract_for_season(start)
		after -= c.salary if c != null else 0
	for hero in in_:
		var c := hero.contract_for_season(start)
		after += c.salary if c != null else 0
	var v := UIStyle.vbox(6)
	var head := UIStyle.hbox(6)
	head.add_child(UIStyle.label("Salaries after trade" if start == League.season else "Next season's salaries after trade", 16, UIStyle.TEXT.darkened(0.05)))
	head.add_child(UIStyle.spacer())
	if after != before:
		head.add_child(UIStyle.label("%s →" % UIStyle.money(before), 15, UIStyle.MUTED))
	head.add_child(UIStyle.label(UIStyle.money(after), 15, UIStyle.TEXT, 700))
	v.add_child(head)
	var change := after - before
	var note := "No change" if change == 0 else "%s salary" % Finances.signed_money(change)
	v.add_child(UIStyle.label(note, 13, color if change != 0 else UIStyle.MUTED))
	return UIStyle.panel(v, 14, UIStyle.PANEL_RAISED)


func _hero_row(hero: Hero, chosen: Array[Hero], mine: bool) -> Control:
	var on := chosen.has(hero)
	var h := UIStyle.hbox(14)
	h.add_child(_check(on, mine))
	h.add_child(UIStyle.portrait(hero, 44))
	var who := UIStyle.vbox(0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(8)
	name_row.add_child(UIStyle.label(hero.hero_name, 18, UIStyle.TEXT, 700))
	if League.is_injured(hero):
		name_row.add_child(UIStyle.pill("INJURED", UIStyle.LOSS, true, 10))
	who.add_child(name_row)
	who.add_child(UIStyle.label("Lv %d · %s" % [hero.level, Hero.power_type_name(hero.power_type)], 14, UIStyle.MUTED))
	h.add_child(who)
	h.add_child(ValueGems.create(League.hero_gems(hero), 15))
	var money := UIStyle.vbox(0)
	money.alignment = BoxContainer.ALIGNMENT_CENTER
	money.custom_minimum_size.x = SALARY_WIDTH
	var contract := hero.contract_for_season(League.signing_start())
	var salary := UIStyle.label(UIStyle.money(contract.salary) if contract != null else "Expiring", 17,
		UIStyle.TEXT if contract != null else UIStyle.LOSS, 700)
	salary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(salary)
	if contract != null:
		var term := UIStyle.label(RosterScreen._seasons(contract.final_season() - League.signing_start() + 1), 13, UIStyle.MUTED)
		term.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		money.add_child(term)
	h.add_child(money)
	var info := _info_button(hero)
	h.add_child(info)
	var row := _toggle_row(h, on, mine, func() -> void:
		if chosen.has(hero):
			chosen.erase(hero)
		else:
			chosen.append(hero))
	row.tooltip_text = "Trade value %s" % ValueGems.text(League.hero_gems(hero))
	# _toggle_row stops the row's contents taking the mouse; the button needs it.
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


## ⓘ: the hero's stats and moveset in a pop-up (HeroInfoDialog).
func _info_button(hero: Hero) -> Button:
	var b := UIStyle.secondary_button("ⓘ", 18)
	b.custom_minimum_size = Vector2(40, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Stats and moves"
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed"]:
		var box := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		box.content_margin_left = 0
		box.content_margin_right = 0
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(func() -> void: HeroInfoDialog.open(get_tree(), hero, League.team_of(hero)))
	return b


func _pick_row(original: Team, owner: Team, chosen: Array[Team], mine: bool) -> Control:
	var on := chosen.has(original)
	var h := UIStyle.hbox(14)
	h.add_child(_check(on, mine))
	var text := UIStyle.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UIStyle.label(League.pick_text(original, owner), 17, UIStyle.TEXT, 700))
	text.add_child(UIStyle.label(League.pick_subtitle(original), 14, UIStyle.MUTED))
	h.add_child(text)
	h.add_child(ValueGems.create(League.pick_gems(original), 15))
	var row := _toggle_row(h, on, mine, func() -> void:
		if chosen.has(original):
			chosen.erase(original)
		else:
			chosen.append(original))
	if not League.picks_tradable():
		row.modulate.a = 0.5
		row.tooltip_text = "Draft picks can't be traded now"
	return row


## A rounded checkbox: orange for your side, blue for theirs.
static func _check(on: bool, mine: bool) -> Label:
	var color := UIStyle.PLAYER if mine else UIStyle.OPPONENT
	var l := UIStyle.label("✓" if on else "", 17, UIStyle.DARK_TEXT, 800)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(28, 28)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_stylebox_override("normal", UIStyle.box(color if on else Color(0, 0, 0, 0), 6, color if on else UIStyle.MUTED.darkened(0.2), 2))
	return l


func _toggle_row(content: Control, on: bool, mine: bool, toggle: Callable) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg := (UIStyle.PLAYER_ROW if mine else PARTNER_ROW) if on else UIStyle.PANEL_RAISED
	var border := (UIStyle.PLAYER if mine else UIStyle.OPPONENT) if on else UIStyle.PANEL_RAISED
	var s := UIStyle.box(bg, 10, border, 2)
	s.content_margin_left = 14
	s.content_margin_right = 14
	row.add_theme_stylebox_override("panel", s)
	UIStyle.ignore_mouse(content)
	row.add_child(content)
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			toggle.call()
			_refresh())
	return row


# ----- the deal -----

func _build_middle() -> void:
	_clear(_middle)
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.label("THE DEAL", 24, UIStyle.TEXT, 800))
	var approximate_give := not _give_picks.is_empty() and not League.pick_order_set()
	var approximate_get := not _get_picks.is_empty() and not League.pick_order_set()
	v.add_child(_deal_header("You give", UIStyle.PLAYER, League.trade_side_gems(_give_heroes, _give_picks), approximate_give))
	_add_deal_items(v, _give_heroes, _give_picks, _player, true)
	var arrows := UIStyle.label("⇅", 26, UIStyle.MUTED)
	arrows.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(arrows)
	v.add_child(_deal_header("You get", UIStyle.OPPONENT, League.trade_side_gems(_get_heroes, _get_picks), approximate_get))
	_add_deal_items(v, _get_heroes, _get_picks, _partner, false)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	v.add_child(_interest_box())
	var panel := UIStyle.panel(v, 22)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_middle.add_child(panel)

	var reason := _blocked_reason()
	var buttons := UIStyle.hbox(14)
	var clear := UIStyle.secondary_button("Clear", 20)
	clear.custom_minimum_size = Vector2(110, 68)
	clear.pressed.connect(func() -> void:
		_clear_offer()
		_refresh())
	buttons.add_child(clear)
	var propose := UIStyle.primary_button("PROPOSE TRADE", 26)
	propose.custom_minimum_size.y = 68
	propose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	propose.disabled = reason != ""
	propose.tooltip_text = reason
	propose.pressed.connect(_propose)
	buttons.add_child(propose)
	_middle.add_child(buttons)


func _clear_offer() -> void:
	_give_heroes.clear()
	_give_picks.clear()
	_get_heroes.clear()
	_get_picks.clear()


func _blocked_reason() -> String:
	return League.trade_blocked_reason(_partner, _give_heroes, _give_picks, _get_heroes, _get_picks)


## "YOU GIVE                Total value ◆ 5½"
static func _deal_header(title: String, color: Color, total: float, approximate: bool) -> Control:
	var h := UIStyle.hbox(8)
	var t := UIStyle.label(title.to_upper(), 14, color, 800)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	h.add_child(UIStyle.spacer())
	var label := UIStyle.label("Total value", 15, UIStyle.MUTED)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(label)
	h.add_child(ValueGems.icon(16))
	h.add_child(UIStyle.label(ValueGems.text(total, approximate), 20, UIStyle.TEXT, 800))
	return h


func _add_deal_items(v: VBoxContainer, heroes: Array[Hero], picks: Array[Team], owner: Team, mine: bool) -> void:
	if heroes.is_empty() and picks.is_empty():
		var hint := UIStyle.label("Pick heroes or draft picks from %s" % ("your team" if mine else "their team"), 16, UIStyle.DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(UIStyle.dashed_box(hint, DEAL_ROW_HEIGHT))
		return
	for hero in heroes:
		var contract := hero.contract_for_season(League.signing_start())
		var sub := "Lv %d · %s" % [hero.level, UIStyle.money(contract.salary) if contract != null else "expiring"]
		var row := _deal_row(UIStyle.portrait(hero, 34), hero.hero_name, sub, ValueGems.text(League.hero_gems(hero)), mine)
		var info := _info_button(hero)
		info.custom_minimum_size = Vector2(36, 36)
		(row.get_child(0) as HBoxContainer).add_child(info)
		v.add_child(row)
	for original in picks:
		var sub := "Draft pick"
		if not League.pick_order_set():
			var r := League.projected_pick_range(original)
			sub = "Projected #%d–%d" % [r.x, r.y]
		v.add_child(_deal_row(TeamBadge.create(original, 34), League.pick_text(original, owner), sub,
			ValueGems.text(League.pick_gems(original), not League.pick_order_set()), mine))


static func _deal_row(icon: Control, title: String, sub: String, value: String, mine: bool) -> Control:
	var h := UIStyle.hbox(14)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var name := UIStyle.label(title, 20, UIStyle.TEXT, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name)
	h.add_child(UIStyle.spacer())
	var sub_label := UIStyle.label(sub, 15, UIStyle.TEXT.darkened(0.15))
	sub_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sub_label)
	var gem := ValueGems.icon(14)
	h.add_child(gem)
	var value_label := UIStyle.label(value, 16, ValueGems.FILL, 800)
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(value_label)
	var p := PanelContainer.new()
	p.custom_minimum_size.y = DEAL_ROW_HEIGHT
	var color := UIStyle.PLAYER if mine else UIStyle.OPPONENT
	var s := UIStyle.box(UIStyle.PLAYER_ROW if mine else PARTNER_ROW, 8, color.darkened(0.35), 1)
	s.content_margin_left = 12
	s.content_margin_right = 14
	p.add_theme_stylebox_override("panel", s)
	p.add_child(h)
	return p


## "Monarchs' interest — Likely to accept" and a 5-part bar. Shows why a
## trade can't be offered, when it can't.
func _interest_box() -> Control:
	var v := UIStyle.vbox(10)
	var h := UIStyle.hbox(8)
	h.add_child(UIStyle.label("%s' interest" % UIStyle.short_team_name(_partner), 17, UIStyle.TEXT.darkened(0.05)))
	h.add_child(UIStyle.spacer())
	var empty := _give_heroes.is_empty() and _give_picks.is_empty() and _get_heroes.is_empty() and _get_picks.is_empty()
	var reason := _blocked_reason()
	var level := 0
	var status := "—"
	var color := UIStyle.MUTED
	if not empty and reason == "":
		var chance := League.trade_accept_chance(_partner, _give_heroes, _give_picks, _get_heroes, _get_picks)
		var levels := [[0.9, 5, "Very likely to accept", UIStyle.WIN], [0.6, 4, "Likely to accept", UIStyle.WIN],
			[0.35, 3, "Could go either way", UIStyle.GOLD], [0.1, 2, "Unlikely to accept", UIStyle.LOSS],
			[-1.0, 1, "Not interested", UIStyle.LOSS]]
		for entry in levels:
			if chance >= entry[0]:
				level = entry[1]
				status = entry[2]
				color = entry[3]
				break
	h.add_child(UIStyle.label(status, 18, color, 800))
	v.add_child(h)
	var bar := UIStyle.hbox(4)
	for i in BAR_SEGMENTS:
		var segment := UIStyle.thin_bar(1.0 if i < level else 0.0, color, 8)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(segment)
	v.add_child(bar)
	if reason != "" and not empty:
		var why := UIStyle.label(reason, 15, UIStyle.LOSS)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(why)
	return UIStyle.panel(v, 16, UIStyle.PANEL_RAISED)


# ----- proposing -----

func _propose() -> void:
	var give_heroes := _give_heroes.duplicate()
	var give_picks := _give_picks.duplicate()
	var get_heroes := _get_heroes.duplicate()
	var get_picks := _get_picks.duplicate()
	var offered := League.trade_side_gems(give_heroes, give_picks)
	var asked := League.trade_side_gems(get_heroes, get_picks)
	var result := League.propose_trade(_partner, give_heroes, give_picks, get_heroes, get_picks)
	if result["message"] != "":
		return
	if result["accepted"]:
		_clear_offer()
		_refresh()
		_show_dialog(_accepted_dialog(give_heroes, give_picks, get_heroes, get_picks), UIStyle.WIN)
	else:
		_refresh()
		_show_dialog(_declined_dialog(result["quote"], offered, asked), UIStyle.LOSS)


## A dialog over the whole screen.
func _show_dialog(content: Control, border: Color) -> void:
	var overlay := Control.new()
	overlay.name = "TradeDialog"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL, 18, border, 2)
	s.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(content)
	center.add_child(panel)
	get_tree().current_scene.add_child(overlay)


static func _close_dialog(node: Node) -> void:
	while node != null and node.name != "TradeDialog":
		node = node.get_parent()
	if node != null:
		node.queue_free()


## The ✓ or ✕ in a ring at the top of a result dialog.
static func _result_icon(text: String, color: Color) -> Control:
	var l := UIStyle.label(text, 34, color, 800)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(76, 76)
	l.add_theme_stylebox_override("normal", UIStyle.box(color.darkened(0.8), 38, color, 3))
	var c := CenterContainer.new()
	c.add_child(l)
	return c


static func _centered_label(text: String, size: int, color: Color, weight := 400, italic := false) -> Label:
	var l := UIStyle.label(text, size, color, weight, italic)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Trade Accepted (mockup 13c).
func _accepted_dialog(give_heroes: Array, give_picks: Array, get_heroes: Array, get_picks: Array) -> Control:
	var v := UIStyle.vbox(16)
	v.custom_minimum_size.x = 820
	v.add_child(_result_icon("✓", UIStyle.WIN))
	v.add_child(_centered_label("TRADE ACCEPTED", 46, UIStyle.WIN, 800, true))
	var names: Array[String] = []
	for hero: Hero in get_heroes:
		names.append(hero.hero_name)
	var line := "The deal is done."
	if names.size() == 1:
		line = "%s joins the %s." % [names[0], _player.team_name]
	elif names.size() > 1:
		line = "%s and %s join the %s." % [", ".join(names.slice(0, names.size() - 1)), names[-1], _player.team_name]
	v.add_child(_centered_label(line, 21, UIStyle.TEXT))

	var boxes := UIStyle.hbox(18)
	boxes.add_child(_moved_box("To the " + _partner.team_name, give_heroes, give_picks, _player, true))
	var swap := UIStyle.label("⇄", 30, UIStyle.MUTED)
	swap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boxes.add_child(swap)
	boxes.add_child(_moved_box("To the " + _player.team_name, get_heroes, get_picks, _partner, false))
	v.add_child(boxes)

	var start := League.signing_start()
	v.add_child(_centered_label("Salaries at season's end are now %s · Roster %d / %d" % [UIStyle.money(ContractRules.payroll_in_season(_player, start)),
		_player.roster_count(), Team.MAX_ROSTER], 17, UIStyle.TEXT.darkened(0.1)))

	var buttons := UIStyle.hbox(14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var partner := _partner
	var done := UIStyle.secondary_button("Done", 20)
	done.custom_minimum_size = Vector2(110, 60)
	done.pressed.connect(func() -> void:
		_close_dialog(done)
		traded.emit(partner, false))
	buttons.add_child(done)
	if show_roster_button:
		var roster := UIStyle.primary_button("VIEW ROSTER", 22)
		roster.custom_minimum_size = Vector2(210, 60)
		roster.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.WIN, 10, UIStyle.WIN, 0))
		roster.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.WIN.lightened(0.1), 10, UIStyle.WIN, 0))
		roster.add_theme_stylebox_override("pressed", UIStyle.box(UIStyle.WIN.darkened(0.1), 10, UIStyle.WIN, 0))
		roster.pressed.connect(func() -> void:
			_close_dialog(roster)
			traded.emit(partner, true))
		buttons.add_child(roster)
	v.add_child(buttons)
	return v


## One side of what moved: "TO THE NEO METRO MONARCHS" and its heroes/picks.
func _moved_box(title: String, heroes: Array, picks: Array, owner: Team, from_me: bool) -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.label(title.to_upper(), 14, UIStyle.PLAYER if from_me else UIStyle.OPPONENT, 800))
	if heroes.is_empty() and picks.is_empty():
		v.add_child(UIStyle.label("Nothing", 18, UIStyle.DIM))
	for hero: Hero in heroes:
		var h := UIStyle.hbox(12)
		h.add_child(UIStyle.portrait(hero, 38))
		var who := UIStyle.vbox(0)
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		who.add_child(UIStyle.label(hero.hero_name, 20, UIStyle.TEXT, 700))
		if not from_me:
			var contract := hero.contract_for_season(League.signing_start())
			who.add_child(UIStyle.label("Lv %d · %s%s" % [hero.level, Hero.power_type_name(hero.power_type),
				(" · " + UIStyle.money(contract.salary)) if contract != null else ""], 15, UIStyle.TEXT.darkened(0.15)))
		h.add_child(who)
		v.add_child(h)
	for original: Team in picks:
		var h := UIStyle.hbox(12)
		h.add_child(TeamBadge.create(original, 38))
		var label := UIStyle.label(League.pick_text(original, owner), 20, UIStyle.TEXT, 700)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(label)
		v.add_child(h)
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var color := UIStyle.PLAYER if from_me else UIStyle.OPPONENT
	var s := UIStyle.box(UIStyle.PANEL_RAISED if from_me else PARTNER_ROW, 10, UIStyle.BORDER if from_me else color.darkened(0.2), 1)
	s.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", s)
	p.add_child(v)
	return p


## Trade Declined (mockup 13d).
func _declined_dialog(quote: String, offered: float, asked: float) -> Control:
	var v := UIStyle.vbox(16)
	v.custom_minimum_size.x = 760
	v.add_child(_result_icon("✕", UIStyle.LOSS))
	v.add_child(_centered_label("TRADE DECLINED", 46, UIStyle.LOSS, 800, true))
	v.add_child(_centered_label("The %s turned down your offer." % _partner.team_name, 21, UIStyle.TEXT))

	var q := UIStyle.hbox(16)
	q.add_child(TeamBadge.create(_partner, 52, UIStyle.OPPONENT))
	var said := UIStyle.vbox(2)
	said.alignment = BoxContainer.ALIGNMENT_CENTER
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.add_child(UIStyle.label("%s manager" % UIStyle.short_team_name(_partner), 14, UIStyle.TEXT.darkened(0.15)))
	var words := UIStyle.label("\"%s\"" % quote, 19, UIStyle.TEXT, 500)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.add_child(words)
	q.add_child(said)
	v.add_child(UIStyle.panel(q, 16, UIStyle.PANEL_RAISED))

	var totals := UIStyle.hbox(12)
	for entry in [["You offered", offered], ["You asked for", asked]]:
		var h := UIStyle.hbox(8)
		h.add_child(UIStyle.label(entry[0], 19, UIStyle.TEXT.darkened(0.05)))
		h.add_child(UIStyle.spacer())
		h.add_child(UIStyle.label(ValueGems.text(entry[1]), 22, ValueGems.FILL, 800))
		var box := UIStyle.panel(h, 14, UIStyle.PANEL_RAISED)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		totals.add_child(box)
	v.add_child(totals)

	var buttons := UIStyle.hbox(14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var cancel := UIStyle.secondary_button("Cancel trade", 19)
	cancel.custom_minimum_size = Vector2(170, 60)
	cancel.pressed.connect(func() -> void:
		_close_dialog(cancel)
		_clear_offer()
		_refresh())
	buttons.add_child(cancel)
	var adjust := UIStyle.primary_button("ADJUST OFFER", 22)
	adjust.custom_minimum_size = Vector2(220, 60)
	adjust.pressed.connect(func() -> void: _close_dialog(adjust))
	buttons.add_child(adjust)
	v.add_child(buttons)
	return v
