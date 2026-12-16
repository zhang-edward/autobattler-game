class_name TeamScreen
extends VBoxContainer

## Another team's page (mockup 08): their record and payroll, then a card
## per hero with contract, stats, season stats and moveset. Opened from the
## standings table or the next match.

const CARD_WIDTH := 340.0

## Propose trade: open the Trade tab with this team as the partner.
signal trade_pressed(team: Team)

var team: Team



static func create(team_: Team) -> TeamScreen:
	var screen := TeamScreen.new()
	screen.team = team_
	return screen


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	add_child(_header())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cards := UIStyle.hbox(20)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lead: Hero = null
	var lineup := QuickSim.pick_lineup(team)
	if not lineup.is_empty():
		lead = lineup[0]
	for hero in team.roster:
		cards.add_child(_hero_card(hero, hero == lead))
	scroll.add_child(cards)
	add_child(scroll)


# ----- header -----

func _header() -> Control:
	var standings := League.standings()
	var row_data := standings.row_for(team)
	var h := UIStyle.hbox(24)
	var badge := TeamBadge.create(team, 92, UIStyle.PLAYER if team.is_player else UIStyle.OPPONENT)
	h.add_child(badge)
	var title := UIStyle.vbox(4)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_row := UIStyle.hbox(12)
	name_row.add_child(UIStyle.label(team.team_name, 38, UIStyle.TEXT, 800))
	if team.is_player:
		name_row.add_child(UIStyle.pill("YOU", UIStyle.MUTED, false, 13))
	title.add_child(name_row)
	title.add_child(UIStyle.label("%d–%d · %s of %d" % [row_data.wins, row_data.losses,
		UIStyle.ordinal(standings.rank_of(team)), League.teams.size()], 19, UIStyle.MUTED))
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
		var v := UIStyle.vbox(2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(UIStyle.label(fact[0], 15, UIStyle.MUTED))
		v.add_child(UIStyle.label(fact[1], 24, fact[2], 700))
		h.add_child(v)
	if not team.is_player:
		var trade := UIStyle.secondary_button("Propose trade", 17)
		trade.disabled = not League.trades_open()
		if trade.disabled:
			trade.tooltip_text = "Trades are closed during the post-season."
		trade.pressed.connect(func() -> void: trade_pressed.emit(team))
		trade.custom_minimum_size = Vector2(0, 58)
		trade.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(trade)
	return UIStyle.panel(h, 24)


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


# ----- hero cards -----

func _hero_card(hero: Hero, is_lead: bool) -> Control:
	var v := UIStyle.vbox(14)
	v.custom_minimum_size.x = CARD_WIDTH - 40

	var top := UIStyle.hbox(14)
	top.add_child(UIStyle.portrait(hero, 60))
	var name_box := UIStyle.vbox(2)
	name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	name_box.add_child(UIStyle.label(hero.hero_name, 22, UIStyle.TEXT, 700))
	name_box.add_child(UIStyle.label("%s · %s" % ["Lv %d" % hero.level, hero.type_text()], 15, UIStyle.MUTED))
	top.add_child(name_box)
	if League.is_injured(hero):
		top.add_child(UIStyle.spacer())
		top.add_child(UIStyle.pill("INJURED · " + League.injury_text(hero).to_upper(), UIStyle.LOSS, true, 11))
	v.add_child(top)

	var contract_row := UIStyle.hbox(8)
	contract_row.add_child(UIStyle.label(_contract_text(hero), 15, UIStyle.TEXT))
	contract_row.add_child(UIStyle.spacer())
	if is_lead:
		contract_row.add_child(UIStyle.pill("USUAL LEAD", UIStyle.OPPONENT, false, 11))
	v.add_child(contract_row)

	var chips := GridContainer.new()
	chips.columns = 3
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	for stat in Hero.Stat.values():
		chips.add_child(_stat_chip(stat, hero.get_stat(stat)))
	v.add_child(chips)

	v.add_child(UIStyle.heading("Season match stats"))
	v.add_child(UIStyle.tile_grid(RosterScreen.season_tiles(hero.season_stats, false), 3, 17))

	v.add_child(UIStyle.heading("Moveset"))
	var moves := UIStyle.vbox(8)
	for info in MoveInfo.moveset(hero):
		moves.add_child(MoveRow.create(info, true))
	v.add_child(moves)

	var panel := UIStyle.panel(v, 20)
	panel.custom_minimum_size.x = CARD_WIDTH
	return panel


static func _contract_text(hero: Hero) -> String:
	var contract := hero.contract
	if contract == null:
		return "No contract"
	var remaining := contract.seasons_remaining(League.season)
	var term := "final season" if remaining <= 1 else "%d seasons left" % remaining
	if contract.kind == Contract.Kind.ROOKIE:
		return "%s · Rookie · %s" % [UIStyle.money(contract.salary), term]
	return "%s · %s" % [UIStyle.money(contract.salary), term]


static func _stat_chip(stat: Hero.Stat, value: int) -> Control:
	var h := UIStyle.hbox(4)
	var name := UIStyle.label(UIStyle.STAT_SHORT_NAMES[stat], 12, UIStyle.MUTED, 600)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name)
	h.add_child(UIStyle.label(str(value), 17, UIStyle.TEXT, 700))
	var p := StatTip.new()
	p.setup(stat, value)
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 6, UIStyle.BORDER, 1)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(h)
	return p
