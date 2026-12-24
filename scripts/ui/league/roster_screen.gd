class_name RosterScreen
extends HBoxContainer

## The player's roster (mockup 06): the hero list down the left, and the
## selected hero's details: header with stars, season stats, attacks with
## their mastery ranks, the super, assist and reaction, and contract.
##
## The contract panel extends (ExtendContractDialog) or waives the hero.
##
## TeamScreen shows other teams the same way, with the static pieces here.

const LIST_WIDTH := 440.0
const CARD_HEIGHT := 84.0


## Stays selected between visits to the tab.
static var selected: Hero

var _team: Team
var _details: VBoxContainer
var _list: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	_team = League.player_team()
	if selected == null or not _team.roster.has(selected):
		selected = _team.roster[0] if not _team.roster.is_empty() else null

	_list = UIStyle.vbox(12)
	var list_panel := UIStyle.panel(_list, 16)
	list_panel.custom_minimum_size.x = LIST_WIDTH
	add_child(list_panel)

	_details = UIStyle.vbox(20)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_details)
	_refresh()


func select(hero: Hero) -> void:
	selected = hero
	_refresh()


func _refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	for hero in _team.roster:
		_list.add_child(hero_card(hero, hero == selected, select.bind(hero)))
	for i in Team.MAX_ROSTER - _team.roster_count():
		_list.add_child(UIStyle.dashed_box(UIStyle.label("Open roster spot", 16, UIStyle.MUTED), CARD_HEIGHT - 16))

	for child in _details.get_children():
		child.queue_free()
	if selected == null:
		return
	var top := UIStyle.hbox(20)
	var header := _header_panel(selected)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.size_flags_stretch_ratio = 1.05
	top.add_child(header)
	var season := season_panel(selected)
	season.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(season)
	_details.add_child(top)

	var bottom := UIStyle.hbox(20)
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var attacks := attacks_panel(selected)
	attacks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attacks.size_flags_stretch_ratio = 1.25
	bottom.add_child(attacks)
	for panel in [support_panel(selected), _contract_panel(selected)]:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(panel)
	_details.add_child(bottom)


# ----- hero list -----

## A hero in the list. `pressed` is called when it's clicked; `tag` is a
## small outlined pill after the name. Blue when selected if not `mine`.
static func hero_card(hero: Hero, is_selected: bool, pressed: Callable, mine := true, tag := "") -> Control:
	var accent := UIStyle.PLAYER if mine else UIStyle.OPPONENT
	var row_color := UIStyle.PLAYER_ROW if mine else UIStyle.OPPONENT_ROW
	var card := PanelContainer.new()
	var s := UIStyle.box(row_color if is_selected else UIStyle.PANEL_RAISED, 10,
		accent if is_selected else UIStyle.PANEL_RAISED, 2)
	s.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", s)
	card.custom_minimum_size.y = CARD_HEIGHT
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pressed.call())

	var h := UIStyle.hbox(14)
	h.add_child(UIStyle.portrait(hero, 56))
	var left := UIStyle.vbox(2)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(8)
	name_row.add_child(UIStyle.label(hero.hero_name, 19, UIStyle.TEXT, 700))
	if tag != "":
		name_row.add_child(UIStyle.pill(tag, accent, false, 11))
	if League.is_injured(hero):
		name_row.add_child(UIStyle.pill("INJURED", UIStyle.LOSS, true, 11))
	left.add_child(name_row)
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.stars(hero.stars, 13))
	sub.add_child(UIStyle.label("Lv %d · %d · %s" % [hero.level, hero.age, hero.type_text()], 14, UIStyle.MUTED))
	left.add_child(sub)
	h.add_child(left)
	var right := UIStyle.vbox(2)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	if hero.contract != null:
		var salary := UIStyle.label(UIStyle.money(hero.contract.salary), 17, UIStyle.TEXT, 700)
		salary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(salary)
		var remaining := hero.contract.seasons_remaining(League.season)
		var final := remaining <= 1 and hero.next_contract == null
		var term_text := "Final season" if final else "%d seasons left" % remaining
		if hero.next_contract != null:
			term_text = "Extended"
		# A hero retiring when the season ends says so instead.
		if hero.retires_this_season():
			term_text = "Retiring"
			final = true
		var term := UIStyle.label(term_text, 13, UIStyle.PLAYER if final else UIStyle.MUTED, 700 if final else 400)
		term.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(term)
	h.add_child(right)
	card.add_child(h)
	UIStyle.ignore_mouse(h)
	return card


# ----- details -----

func _header_panel(hero: Hero) -> Control:
	var h := UIStyle.hbox(24)
	h.add_child(UIStyle.portrait(hero, 120))
	var v := UIStyle.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(14)
	name_row.add_child(UIStyle.label(hero.hero_name, 44, UIStyle.TEXT, 800))
	name_row.add_child(UIStyle.archetype_pill(hero.archetype, 15))
	if League.is_injured(hero):
		name_row.add_child(UIStyle.pill("INJURED · " + League.injury_text(hero).to_upper(), UIStyle.LOSS, true, 15))
	v.add_child(name_row)
	v.add_child(stars_age_row(hero))
	v.add_child(level_row(hero))
	if League.trading_unlocked():
		v.add_child(trade_value_row(hero))
	h.add_child(v)
	h.add_child(body_tiles(hero))
	return UIStyle.panel(h, 24)


## "Lv 7", a bar to the next level and "87 / 140 EXP".
static func level_row(hero: Hero) -> Control:
	var row := UIStyle.hbox(12)
	var lv := UIStyle.label("Lv %d" % hero.level, 17, UIStyle.TEXT, 800)
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lv)
	# Other teams' heroes don't show their progress.
	if not League.shows_progress(hero):
		return row
	var capped := hero.level >= League.level_cap()
	var bar := UIStyle.thin_bar(1.0 if capped else LevelRules.progress(hero.xp, hero.level), UIStyle.DIM if capped else UIStyle.LEVEL, 6)
	bar.custom_minimum_size.x = 220
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var text := "Max level"
	if not capped:
		var from := LevelRules.xp_to_reach(hero.level)
		text = "%d / %d EXP" % [hero.xp - from, LevelRules.xp_to_reach(hero.level + 1) - from]
	var progress := UIStyle.label(text, 14, UIStyle.MUTED)
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(progress)
	return row


## Health and poise as two small tiles.
static func body_tiles(hero: Hero) -> Control:
	var h := UIStyle.hbox(10)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for pair in [["Health", str(hero.max_health())], ["Poise", str(roundi(hero.max_poise()))]]:
		var v := UIStyle.vbox(0)
		v.add_child(UIStyle.label(pair[0], 12, UIStyle.MUTED))
		v.add_child(UIStyle.label(pair[1], 22, UIStyle.TEXT, 700))
		var panel := PanelContainer.new()
		var s := UIStyle.box(UIStyle.PANEL_RAISED, 6, UIStyle.PANEL_RAISED, 0)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", s)
		panel.custom_minimum_size.x = 84
		panel.add_child(v)
		h.add_child(panel)
	return h


## Stars and age, under the name.
static func stars_age_row(hero: Hero) -> Control:
	var row := UIStyle.hbox(16)
	var stars := UIStyle.stars(hero.stars, 22)
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stars)
	row.add_child(age_label(hero))
	return row


## "Age 24".
static func age_label(hero: Hero) -> Control:
	var h := UIStyle.hbox(5)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(UIStyle.label("Age", 16, UIStyle.MUTED))
	h.add_child(UIStyle.label(str(hero.age), 16, UIStyle.TEXT, 700))
	return h


## "Trade value ◆◆◆◇◇ 3", with an arrow when recent form is moving it.
static func trade_value_row(hero: Hero) -> Control:
	var row := UIStyle.hbox(10)
	var title := UIStyle.label("Trade value", 15, UIStyle.MUTED)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var gems := League.hero_gems(hero)
	row.add_child(ValueGems.create(gems, 18))
	row.add_child(UIStyle.label(ValueGems.text(gems), 17, UIStyle.TEXT, 700))
	if hero.form_trend() != 0:
		var hot := hero.form_trend() > 0
		var arrow := UIStyle.label("▲" if hot else "▼", 15, UIStyle.WIN if hot else UIStyle.LOSS, 700)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arrow.mouse_filter = Control.MOUSE_FILTER_PASS
		arrow.tooltip_text = "Playing well lately" if hot else "Struggling lately"
		row.add_child(arrow)
	return row


static func season_panel(hero: Hero) -> Control:
	var v := UIStyle.vbox(12)
	v.add_child(UIStyle.section_header("Season match stats", "Season %d" % League.season))
	v.add_child(UIStyle.tile_grid(season_tiles(hero.season_stats), 5))
	return UIStyle.panel(v, 20)


static func season_tiles(stats: HeroSeasonStats) -> Array:
	var none := stats.fights == 0
	return [
		["Fights", str(stats.fights)],
		["W–L", "%d–%d" % [stats.wins, stats.losses]],
		["MVPs", str(stats.mvps), UIStyle.GOLD if stats.mvps > 0 else UIStyle.TEXT],
		["Knockouts", str(stats.knockouts)],
		["Flawless", str(stats.flawless)],
		["Best combo", "—" if stats.best_combo == 0 else "%d hits" % stats.best_combo],
		["Avg dmg dealt", "—" if none else UIStyle.thousands(stats.avg_damage_dealt())],
		["Avg dmg taken", "—" if none else UIStyle.thousands(stats.avg_damage_taken())],
		["Avg healing", "—" if stats.healing == 0 else UIStyle.thousands(stats.avg_healing())],
		["Total dmg", UIStyle.thousands(stats.damage_dealt)],
	]


## The hero's attacks, each with its rank and progress (MasteryRow).
static func attacks_panel(hero: Hero) -> Control:
	return _moves_panel(hero, "Attacks", func(info: MoveInfo) -> bool: return info.kind == MoveInfo.Kind.ATTACK,
		"%d of %d" % [hero.moves.size(), hero.attack_limit()])


## The super, assist and reaction, each with its rank and progress.
static func support_panel(hero: Hero) -> Control:
	return _moves_panel(hero, "Super, assist, reaction", func(info: MoveInfo) -> bool: return info.kind != MoveInfo.Kind.ATTACK)


static func _moves_panel(hero: Hero, title: String, include: Callable, right_text := "") -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.section_header(title, right_text))
	v.add_child(_gap(2))
	for info in MoveInfo.moveset(hero):
		if include.call(info):
			v.add_child(MasteryRow.create(hero, info))
	return UIStyle.panel(v, 20)


func _contract_panel(hero: Hero) -> Control:
	var v := contract_facts(hero)
	if hero.contract == null:
		return UIStyle.panel(v, 20)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)

	var extend := UIStyle.primary_button("Extended" if hero.next_contract != null else "Extend contract", 18)
	extend.custom_minimum_size.y = 52
	extend.disabled = not ContractRules.can_extend(hero)
	extend.tooltip_text = ContractRules.extend_blocked_reason(hero)
	extend.pressed.connect(_open_extend.bind(hero))
	v.add_child(extend)
	v.add_child(_gap(10))
	var waive := UIStyle.secondary_button("Waive hero · %s" % UIStyle.money(League.waive_cost(hero)), 17)
	waive.custom_minimum_size.y = 52
	var blocked := ContractRules.waive_blocked_reason(_team, hero)
	waive.disabled = blocked != ""
	waive.tooltip_text = blocked
	waive.add_theme_color_override("font_color", UIStyle.LOSS)
	waive.add_theme_color_override("font_hover_color", UIStyle.LOSS.lightened(0.2))
	waive.add_theme_stylebox_override("disabled", UIStyle.box(UIStyle.PANEL, 10, UIStyle.LOSS.darkened(0.55), 1))
	waive.add_theme_color_override("font_disabled_color", UIStyle.LOSS.darkened(0.35))
	waive.pressed.connect(_confirm_waive.bind(hero))
	v.add_child(waive)
	return UIStyle.panel(v, 20)


## The contract panel's contents: salary, length and when it ends.
static func contract_facts(hero: Hero) -> VBoxContainer:
	var v := UIStyle.vbox(0)
	var contract := hero.contract
	var is_rookie := contract != null and contract.kind == Contract.Kind.ROOKIE
	v.add_child(UIStyle.section_header("Contract", "", UIStyle.pill("ROOKIE DEAL", UIStyle.MUTED, false, 12) if is_rookie else null))
	if contract == null:
		v.add_child(UIStyle.label("No contract", 16, UIStyle.MUTED))
		return v
	v.add_child(_gap(14))
	v.add_child(UIStyle.label("Salary per season", 15, UIStyle.MUTED))
	v.add_child(UIStyle.label(UIStyle.money(contract.salary), 40, UIStyle.TEXT, 800))
	v.add_child(_gap(18))
	var remaining := contract.seasons_remaining(League.season)
	var drafted := "Season %d · Pick %d" % [contract.drafted_season, contract.drafted_pick] if contract.drafted_season > 0 else "—"
	if contract.drafted_season > 0 and contract.drafted_tier != League.tier:
		drafted = "%s · Pick %d" % [LeagueRules.display_name(contract.drafted_tier), contract.drafted_pick]
	var rows := [
		["Length", _seasons(contract.length)],
		["Remaining", "Final season" if remaining <= 1 else _seasons(remaining)],
		["Expires", "End of %s" % League.season_text(contract.final_season())],
	]
	if hero.next_contract != null:
		var next := hero.next_contract
		rows.append(["Extension", "%s × %s" % [UIStyle.money(next.salary), _seasons(next.length)]])
	else:
		rows.append(["Drafted", drafted])
	for i in rows.size():
		if i > 0:
			v.add_child(_rule())
		var h := UIStyle.hbox(8)
		h.custom_minimum_size.y = 42
		var key := UIStyle.label(rows[i][0], 18, UIStyle.TEXT.darkened(0.08))
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(key)
		h.add_child(UIStyle.spacer())
		var final_season: bool = rows[i][1] == "Final season" and hero.next_contract == null
		var value := UIStyle.label(rows[i][1], 18, UIStyle.PLAYER if final_season else UIStyle.TEXT)
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(value)
		v.add_child(h)
	return v


func _open_extend(hero: Hero) -> void:
	var dialog := ExtendContractDialog.create(hero)
	dialog.finished.connect(func(extended: bool) -> void:
		if extended:
			_refresh_all(), CONNECT_DEFERRED)
	get_tree().current_scene.add_child(dialog)


func _confirm_waive(hero: Hero) -> void:
	var cost := League.waive_cost(hero)
	var text := "%s becomes a free agent, and you pay the %s left on their contract." % [hero.hero_name, UIStyle.money(cost)]
	if cost > League.money:
		text += " You'll be %s in debt." % UIStyle.money(cost - League.money)
	var dialog := ConfirmDialog.create("Waive %s?" % hero.hero_name, text, "WAIVE", true)
	dialog.confirmed.connect(func() -> void:
		if League.waive(hero):
			selected = null
			_refresh_all())
	get_tree().current_scene.add_child(dialog)


## The roster and the nav bar's payroll and roster count both change:
## reload the hub on this tab.
func _refresh_all() -> void:
	SeasonHub.start_tab = NavBar.Tab.ROSTER
	get_tree().reload_current_scene()


static func _seasons(n: int) -> String:
	return "1 season" if n == 1 else "%d seasons" % n


static func _gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	return c


static func _rule() -> Control:
	var line := ColorRect.new()
	line.color = UIStyle.BORDER
	line.custom_minimum_size.y = 1
	return line
