class_name TeamScreen
extends VBoxContainer

## Another team's page: their record and payroll across the top, and under
## it their roster laid out like the player's (RosterScreen): the hero list
## down the left, usual lead first, and the selected hero's details. Opened
## from the standings table, the next match or trade stock news.

## Propose trade: open the Trade tab with this team as the partner.
signal trade_pressed(team: Team)

var team: Team
var _selected: Hero
var _lead: Hero
## Usual lineup first, then the rest by rating.
var _heroes: Array[Hero] = []
var _list: VBoxContainer
var _details: VBoxContainer


## `hero` is selected at first; null for the usual lead.
static func create(team_: Team, hero: Hero = null) -> TeamScreen:
	var screen := TeamScreen.new()
	screen.team = team_
	screen._selected = hero
	return screen


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	add_child(_header())
	_heroes = QuickSim.pick_lineup(team)
	_lead = _heroes[0] if not _heroes.is_empty() else null
	var rest := team.roster.filter(func(h: Hero) -> bool: return not _heroes.has(h))
	rest.sort_custom(func(a: Hero, b: Hero) -> bool: return a.overall_rating() > b.overall_rating())
	_heroes.append_array(rest)
	if not _heroes.has(_selected):
		_selected = _lead

	var body := UIStyle.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = UIStyle.vbox(12)
	var list_panel := UIStyle.panel(_list, 16)
	list_panel.custom_minimum_size.x = RosterScreen.LIST_WIDTH
	body.add_child(list_panel)
	_details = UIStyle.vbox(20)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_details)
	add_child(body)
	_refresh()


func _select(hero: Hero) -> void:
	_selected = hero
	_refresh()


func _refresh() -> void:
	for node: Node in [_list, _details]:
		for child in node.get_children():
			child.queue_free()
	for hero in _heroes:
		_list.add_child(RosterScreen.hero_card(hero, hero == _selected, _select.bind(hero), false, "LEAD" if hero == _lead else ""))
	if _selected == null:
		return
	var top := UIStyle.hbox(20)
	var header := _hero_header(_selected)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.size_flags_stretch_ratio = 1.05
	top.add_child(header)
	var season := RosterScreen.season_panel(_selected)
	season.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(season)
	_details.add_child(top)

	var bottom := UIStyle.hbox(20)
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var attacks := RosterScreen.attacks_panel(_selected)
	attacks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attacks.size_flags_stretch_ratio = 1.25
	bottom.add_child(attacks)
	for panel: Control in [RosterScreen.support_panel(_selected), UIStyle.panel(RosterScreen.contract_facts(_selected), 20)]:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(panel)
	_details.add_child(bottom)


# ----- header -----

func _header() -> Control:
	var standings := League.standings()
	var row_data := standings.row_for(team)
	var h := UIStyle.hbox(24)
	var badge := TeamBadge.create(team, 64)
	h.add_child(badge)
	var title := UIStyle.vbox(0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_row := UIStyle.hbox(12)
	name_row.add_child(UIStyle.label(team.team_name, 30, UIStyle.TEXT, 800))
	if team.is_player:
		name_row.add_child(UIStyle.pill("YOU", UIStyle.MUTED, false, 13))
	title.add_child(name_row)
	title.add_child(UIStyle.label("%d–%d · %s of %d" % [row_data.wins, row_data.losses,
		UIStyle.ordinal(standings.rank_of(team)), League.teams.size()], 17, UIStyle.MUTED))
	h.add_child(title)
	h.add_child(UIStyle.spacer())

	var streak := row_data.streak()
	var vs := _record_vs_player()
	var facts := [
		["Streak", streak if streak != "" else "—", UIStyle.WIN if streak.begins_with("W") else (UIStyle.LOSS if streak != "" else UIStyle.TEXT)],
		["Vs you this season", vs, UIStyle.TEXT],
		["Payroll", UIStyle.money(team.payroll()), UIStyle.TEXT],
		["Roster", "%d / %d" % [team.roster_count(), Team.MAX_ROSTER], UIStyle.TEXT],
	]
	for fact in facts:
		h.add_child(_divider())
		var v := UIStyle.vbox(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(UIStyle.label(fact[0], 14, UIStyle.MUTED))
		v.add_child(UIStyle.label(fact[1], 23, fact[2], 700))
		h.add_child(v)
	if not team.is_player and League.trading_unlocked():
		var trade := UIStyle.secondary_button("Propose trade", 17)
		trade.disabled = not League.trades_open()
		if trade.disabled:
			trade.tooltip_text = "Trades are closed during the post-season."
		trade.pressed.connect(func() -> void: trade_pressed.emit(team))
		trade.custom_minimum_size = Vector2(0, 52)
		trade.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(trade)
	return UIStyle.panel(h, 18)


## This team's wins–losses against the player this season, or "—".
func _record_vs_player() -> String:
	var player := League.player_team()
	if team == player:
		return "—"
	var matches := League.schedule.all_matches()
	if League.bracket != null:
		matches.append_array(League.bracket.all_matches())
	var wins := 0
	var losses := 0
	for match_ in matches:
		if match_.is_played and match_.involves(team) and match_.involves(player):
			if match_.winner() == team:
				wins += 1
			else:
				losses += 1
	return "—" if wins + losses == 0 else "%d–%d" % [wins, losses]


static func _divider() -> Control:
	var line := ColorRect.new()
	line.color = UIStyle.BORDER
	line.custom_minimum_size = Vector2(1, 52)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


# ----- selected hero -----

## Name, type, stars and trade value.
static func _hero_header(hero: Hero) -> Control:
	var h := UIStyle.hbox(24)
	h.add_child(UIStyle.portrait(hero, 120))
	var v := UIStyle.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_row := UIStyle.hbox(14)
	name_row.add_child(UIStyle.label(hero.hero_name, 42, UIStyle.TEXT, 800))
	name_row.add_child(UIStyle.archetype_pill(hero.archetype, 15))
	if League.is_injured(hero):
		name_row.add_child(UIStyle.pill("INJURED · " + League.injury_text(hero).to_upper(), UIStyle.LOSS, true, 15))
	v.add_child(name_row)
	v.add_child(RosterScreen.stars_age_row(hero))
	v.add_child(RosterScreen.level_row(hero))
	if League.trading_unlocked():
		v.add_child(RosterScreen.trade_value_row(hero))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	h.add_child(RosterScreen.body_tiles(hero))
	return UIStyle.panel(h, 24)
