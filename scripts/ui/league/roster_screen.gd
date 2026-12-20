class_name RosterScreen
extends HBoxContainer

## The player's roster (mockup 06): the hero list down the left, and the
## selected hero's details: header with level and EXP, season stats, stats
## with potential, moveset and contract.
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
	for panel in [stats_panel(selected), moveset_panel(selected), _contract_panel(selected)]:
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
	if mine and hero.pending_level_ups > 0:
		name_row.add_child(UIStyle.pill(_pending_text(hero, false), UIStyle.GOLD, true, 11))
	if League.is_injured(hero):
		name_row.add_child(UIStyle.pill("INJURED", UIStyle.LOSS, true, 11))
	left.add_child(name_row)
	left.add_child(UIStyle.label("%s · %s" % ["Lv %d" % hero.level, hero.type_text()], 14, UIStyle.MUTED))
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
	if hero.pending_level_ups > 0:
		name_row.add_child(UIStyle.spacer())
		var level_up := UIStyle.gold_button(_pending_text(hero, true), 18)
		level_up.custom_minimum_size = Vector2(170, 46)
		level_up.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		level_up.pressed.connect(_open_level_up.bind(hero))
		name_row.add_child(level_up)
	v.add_child(name_row)
	var level_row := UIStyle.hbox(10)
	var level := UIStyle.hbox(4)
	var lv := UIStyle.label("Lv", 18, UIStyle.MUTED)
	lv.size_flags_vertical = Control.SIZE_SHRINK_END
	level.add_child(lv)
	level.add_child(UIStyle.label(str(hero.level), 26, UIStyle.TEXT, 800))
	level_row.add_child(level)
	var maxed := hero.is_max_level(League.level_cap())
	var bar := UIStyle.thin_bar(1.0 if maxed else float(hero.xp) / hero.xp_to_next_level(), UIStyle.EXP, 8)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_row.add_child(bar)
	var xp := UIStyle.label("Max level" if maxed else "%d / %d EXP" % [hero.xp, hero.xp_to_next_level()], 15, UIStyle.MUTED)
	xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_row.add_child(xp)
	v.add_child(level_row)
	if League.trading_unlocked():
		v.add_child(trade_value_row(hero))
	h.add_child(v)
	return UIStyle.panel(h, 24)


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


## "LEVEL UP" (×2 for two). `button` adds the button's "!".
static func _pending_text(hero: Hero, button: bool) -> String:
	var text := "LEVEL UP!" if button else "LEVEL UP"
	if hero.pending_level_ups > 1:
		text += " ×%d" % hero.pending_level_ups
	return text


## Level-ups the player hasn't picked yet (e.g. from a quick-simmed match).
func _open_level_up(hero: Hero) -> void:
	var dialog := LevelUpDialog.create(hero)
	dialog.finished.connect(_refresh, CONNECT_DEFERRED)
	get_tree().current_scene.add_child(dialog)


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


static func stats_panel(hero: Hero, bar_color := UIStyle.PLAYER) -> Control:
	var v := UIStyle.vbox(0)
	v.add_child(UIStyle.section_header("Stats", "Growth potential"))
	v.add_child(_gap(10))
	for stat in Hero.Stat.values():
		var row := UIStyle.vbox(6)
		var top := UIStyle.hbox(8)
		top.add_child(UIStyle.label(Hero.stat_name(stat), 17))
		top.add_child(UIStyle.label(str(hero.get_stat(stat)), 17, UIStyle.TEXT, 700))
		top.add_child(UIStyle.spacer())
		top.add_child(UIStyle.stars(hero.get_potential(stat), 17))
		row.add_child(top)
		row.add_child(UIStyle.thin_bar(hero.get_stat(stat) / UIStyle.STAT_BAR_MAX, bar_color, 5))
		v.add_child(StatTip.wrap(row, stat, hero.get_stat(stat)))
		v.add_child(_gap(12))
		v.add_child(_rule())
		v.add_child(_gap(12))
	return UIStyle.panel(v, 20)


static func moveset_panel(hero: Hero) -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.section_header("Moveset"))
	v.add_child(_gap(2))
	for info in MoveInfo.moveset(hero):
		v.add_child(MoveRow.create(info))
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
