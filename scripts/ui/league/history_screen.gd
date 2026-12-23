class_name HistoryScreen
extends VBoxContainer

## The History tab (mocks E and F):
##   My team  the Pro League titles as banners, the Rookie and Intermediate
##            League trophies, and everyone who has won each award.
##   League   the Pro League's champions, record book and every team. A
##            team in the list opens its own history, laid out like the
##            player's. Only once the player is in the Pro League.
##   Hall of Fame  the player's retired greats (HallOfFamePage).

enum View { MY_TEAM, LEAGUE, HALL_OF_FAME }

const TITLES_HEIGHT := 340.0
const COUNT_WIDTH := 300.0
const CHAMPIONS_WIDTH := 500.0
const RECORDS_WIDTH := 560.0
## Most titles shown as large banners, as tall ones, and at all (the latest).
const LARGE_BANNERS := 6
const TALL_BANNERS := 12
const MAX_BANNERS := 24
const ROOKIE_COLOR := Color("d08a55")
const INTERMEDIATE_COLOR := Color("c3ccda")

## Kept while moving between tabs.
static var _view: View = View.MY_TEAM

## Another team whose history is open, or null.
var _team: Team


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	_build()


static func _league_unlocked() -> bool:
	return League.tier == LeagueRules.Tier.PRO


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not _league_unlocked() and _view == View.LEAGUE:
		_view = View.MY_TEAM
	if _team != null:
		add_child(_team_header())
		_add_team_page(_team)
		return
	add_child(_switch())
	match _view:
		View.LEAGUE:
			add_child(_league_page())
		View.HALL_OF_FAME:
			add_child(HallOfFamePage.new())
		_:
			_add_team_page(League.player_team())


func _switch() -> Control:
	var h := UIStyle.hbox(8)
	var entries := [["My team", View.MY_TEAM]]
	if _league_unlocked():
		entries.append(["League", View.LEAGUE])
	entries.append(["Hall of Fame", View.HALL_OF_FAME])
	for entry in entries:
		var b := UIStyle.primary_button(entry[0], 17) if entry[1] == _view else UIStyle.secondary_button(entry[0], 17)
		b.custom_minimum_size = Vector2(150, 44)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			_view = entry[1]
			_build.call_deferred())
		h.add_child(b)
	return h


func _open_team(team: Team) -> void:
	_view = View.MY_TEAM if team.is_player else View.LEAGUE
	_team = null if team.is_player else team
	_build.call_deferred()


# ----- a team's history -----

## "‹ League", for another team.
func _team_header() -> Control:
	var h := UIStyle.hbox(16)
	var back := UIStyle.secondary_button("‹ League", 17)
	back.custom_minimum_size.y = 44
	back.pressed.connect(func() -> void:
		_team = null
		_build.call_deferred())
	h.add_child(back)
	h.add_child(_centered_badge(_team, 44))
	h.add_child(UIStyle.label(_team.team_name, 26, UIStyle.TEXT, 700))
	var record := UIStyle.label(_record_text(League.history.pro_record(_team)), 18, UIStyle.MUTED)
	record.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(record)
	return h


func _add_team_page(team: Team) -> void:
	var top := UIStyle.hbox(20)
	top.custom_minimum_size.y = TITLES_HEIGHT
	top.add_child(_titles_panel(team))
	if team.is_player:
		var lower := UIStyle.vbox(20)
		lower.custom_minimum_size.x = COUNT_WIDTH
		lower.add_child(_lower_league_card(LeagueRules.Tier.INTERMEDIATE, INTERMEDIATE_COLOR))
		lower.add_child(_lower_league_card(LeagueRules.Tier.ROOKIE, ROOKIE_COLOR))
		top.add_child(lower)
	add_child(top)
	var awards := UIStyle.hbox(20)
	awards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for award in LeagueHistory.AWARDS:
		awards.add_child(_award_card(team, award))
	add_child(awards)


## "2 🏆 Championships", then a banner for each.
func _titles_panel(team: Team) -> Control:
	var titles := League.history.titles(team)
	var any := not titles.is_empty()
	var h := UIStyle.hbox(32)
	var count := UIStyle.vbox(0)
	count.alignment = BoxContainer.ALIGNMENT_CENTER
	count.custom_minimum_size.x = COUNT_WIDTH
	var number := UIStyle.hbox(14)
	number.add_child(UIStyle.label(str(titles.size()), 120, UIStyle.GOLD if any else UIStyle.DIM, 700))
	var trophy := _trophy(UIStyle.GOLD, 96, any)
	number.add_child(trophy)
	count.add_child(number)
	count.add_child(UIStyle.label("Championship" if titles.size() == 1 else "Championships", 34, UIStyle.TEXT if any else UIStyle.MUTED, 700))
	h.add_child(count)

	var rails := UIStyle.vbox(14)
	rails.alignment = BoxContainer.ALIGNMENT_CENTER
	rails.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shown := titles.slice(maxi(titles.size() - MAX_BANNERS, 0))
	if shown.is_empty():
		# One still to be won
		rails.add_child(_rail([0] as Array[int], team.color, TitleBanner.Style.LARGE))
	elif shown.size() <= TALL_BANNERS:
		rails.add_child(_rail(shown, team.color,
			TitleBanner.Style.LARGE if shown.size() <= LARGE_BANNERS else TitleBanner.Style.TALL))
	else:
		var half := ceili(shown.size() / 2.0)
		rails.add_child(_rail(shown.slice(0, half), team.color, TitleBanner.Style.SMALL))
		rails.add_child(_rail(shown.slice(half), team.color, TitleBanner.Style.SMALL))
	h.add_child(rails)

	var panel := UIStyle.panel(h, 14)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.content_margin_left = 36
	s.content_margin_right = 36
	if any:
		s.border_color = UIStyle.GOLD
		s.set_border_width_all(2)
	return panel


static func _rail(seasons: Array[int], color: Color, style: TitleBanner.Style) -> Control:
	var v := UIStyle.vbox(0)
	var bar := Panel.new()
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.DIM, 3, UIStyle.DIM, 0))
	v.add_child(bar)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 4)
	var h := UIStyle.hbox(18 if style == TitleBanner.Style.LARGE else 10)
	for season in seasons:
		h.add_child(TitleBanner.create(season, color, style))
	margin.add_child(h)
	v.add_child(margin)
	return v


## The player's Rookie or Intermediate League title: there's only ever one.
func _lower_league_card(tier: LeagueRules.Tier, color: Color) -> Control:
	var titles := League.history.titles(League.player_team(), tier)
	var won := not titles.is_empty()
	var h := UIStyle.hbox(16)
	h.add_child(_trophy(color, 60, won))
	var text := UIStyle.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIStyle.label(LeagueRules.display_name(tier), 18, UIStyle.TEXT if won else UIStyle.MUTED, 700)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title)
	if won:
		text.add_child(UIStyle.label("Season %d" % titles[0], 14, UIStyle.MUTED))
	h.add_child(text)
	var panel := UIStyle.panel(h, 20)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return panel


func _award_card(team: Team, award: String) -> Control:
	var wins := League.history.award_wins(team, award)
	var any := not wins.is_empty()
	var v := UIStyle.vbox(14)
	var head := UIStyle.hbox(12)
	head.add_child(AwardIcon.create(award, UIStyle.GOLD if any else UIStyle.DIM))
	var title := UIStyle.label(LeagueHistory.AWARDS[award], 18, UIStyle.TEXT if any else UIStyle.MUTED, 700)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	head.add_child(UIStyle.label(str(wins.size()), 30, UIStyle.TEXT if any else UIStyle.DIM, 700))
	v.add_child(head)
	var list := UIStyle.vbox(8)
	for win in wins:
		list.add_child(_win_row(team, win))
	v.add_child(_scroll(list))
	var panel := UIStyle.panel(v, 18)
	# All five the same width
	panel.custom_minimum_size.x = 1
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


static func _win_row(team: Team, win: LeagueHistory.Win) -> Control:
	var h := UIStyle.hbox(12)
	h.add_child(UIStyle.portrait(win.hero, 44) if win.hero != null else _centered_badge(team, 44))
	var text := UIStyle.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_child(UIStyle.label(win.hero.hero_name if win.hero != null else "%s record" % _record_text(win.record), 17, UIStyle.TEXT, 700))
	var season := "Season %d" % win.season
	if win.tier != LeagueRules.Tier.PRO:
		season = "%s · %s" % [LeagueRules.display_name(win.tier), season]
	text.add_child(UIStyle.label(season, 14, UIStyle.MUTED))
	h.add_child(text)
	var row := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 8, UIStyle.BORDER, 0)
	s.set_content_margin_all(8)
	row.add_theme_stylebox_override("panel", s)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(h)
	return row


# ----- the league -----

func _league_page() -> Control:
	var h := UIStyle.hbox(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(_champions_panel())
	h.add_child(_records_panel())
	h.add_child(_teams_panel())
	return h


func _champions_panel() -> Control:
	var v := UIStyle.vbox(8)
	v.add_child(UIStyle.section_header("Champions"))
	if League.history.pro_seasons().is_empty():
		v.add_child(UIStyle.label("No champions yet", 16, UIStyle.MUTED))
	var list := UIStyle.vbox(0)
	for past in League.history.pro_seasons():
		var h := UIStyle.hbox(14)
		h.custom_minimum_size.y = 76
		var number := UIStyle.label(str(past.number), 22, UIStyle.MUTED, 700)
		number.custom_minimum_size.x = 32
		h.add_child(number)
		h.add_child(_centered_badge(past.champion, 44))
		h.add_child(_names(past.champion.team_name, past.champion.is_player,
			"beat %s %d–%d" % [past.runner_up.team_name, past.final_score.x, past.final_score.y]))
		list.add_child(_table_row(h, past.champion.is_player))
	v.add_child(_scroll(list))
	var panel := UIStyle.panel(v, 18)
	panel.custom_minimum_size.x = CHAMPIONS_WIDTH
	return panel


func _records_panel() -> Control:
	# All ten just fit the screen.
	var v := UIStyle.vbox(4)
	v.add_child(UIStyle.section_header("Records"))
	if League.history.records.is_empty():
		v.add_child(UIStyle.label("No records yet", 16, UIStyle.MUTED))
	for key in LeagueHistory.RECORDS:
		if not League.history.records.has(key):
			continue
		var record: Dictionary = League.history.records[key]
		var team: Team = record["team"]
		var hero: Hero = record.get("hero")
		var h := UIStyle.hbox(14)
		h.custom_minimum_size.y = 72
		if hero != null:
			var face := UIStyle.portrait(hero, 52)
			face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(face)
		else:
			h.add_child(_centered_badge(team, 52))
		var season := "Season %d" % record["season"]
		h.add_child(_names(hero.hero_name if hero != null else team.team_name, team.is_player,
			"%s · %s" % [team.team_name, season] if hero != null else season, LeagueHistory.RECORDS[key]))
		h.add_child(UIStyle.label(_record_value(key, record["value"]), 26, UIStyle.TEXT, 700))
		var row := _table_row(h, team.is_player)
		v.add_child(row)
	var panel := UIStyle.panel(v, 18)
	panel.custom_minimum_size.x = RECORDS_WIDTH
	return panel


static func _record_value(key: String, value: Variant) -> String:
	match key:
		"best_record":
			return _record_text(value)
		"combo":
			return "%d hits" % value
		"win_streak":
			return "%d matches" % value
	return UIStyle.thousands(value)


## Every team, most titles first. Each opens its history.
func _teams_panel() -> Control:
	var history := League.history
	var rows: Array[Dictionary] = []
	for team in League.teams:
		rows.append({"team": team, "titles": history.titles(team).size(), "awards": _pro_award_count(team), "record": history.pro_record(team)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for key in ["titles", "awards"]:
			if a[key] != b[key]:
				return a[key] > b[key]
		if a["record"].x != b["record"].x:
			return a["record"].x > b["record"].x
		return a["team"].team_name < b["team"].team_name)
	var v := UIStyle.vbox(0)
	v.add_child(UIStyle.section_header("Teams"))
	v.add_child(RosterScreen._gap(6))
	var head := UIStyle.hbox(0)
	var team_head := UIStyle.label("Team", 14, UIStyle.MUTED)
	team_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(team_head)
	for title in ["Titles", "Awards", "W–L"]:
		head.add_child(_cell(title, 14, UIStyle.MUTED))
	v.add_child(_table_row(head, false))
	for entry in rows:
		var team: Team = entry["team"]
		var h := UIStyle.hbox(0)
		h.add_child(_centered_badge(team, 32))
		var gap := Control.new()
		gap.custom_minimum_size.x = 10
		h.add_child(gap)
		var name_label := UIStyle.label(team.team_name, 17, UIStyle.PLAYER if team.is_player else UIStyle.TEXT, 600)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(name_label)
		h.add_child(_cell(str(entry["titles"]) if entry["titles"] > 0 else "—", 19, UIStyle.GOLD if entry["titles"] > 0 else UIStyle.MUTED, 700))
		h.add_child(_cell(str(entry["awards"]) if entry["awards"] > 0 else "—", 17, UIStyle.TEXT if entry["awards"] > 0 else UIStyle.MUTED))
		var record: Vector2i = entry["record"]
		h.add_child(_cell(_record_text(record) if record != Vector2i.ZERO else "—", 17, UIStyle.TEXT if record != Vector2i.ZERO else UIStyle.MUTED))
		var row := _table_row(h, team.is_player, true)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_open_team(team))
		v.add_child(row)
	var panel := UIStyle.panel(v, 18)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


## Awards won in the Pro League (the player's earlier ones don't compare).
static func _pro_award_count(team: Team) -> int:
	var total := 0
	for past in League.history.pro_seasons():
		for award in past.awards:
			if past.awards[award]["team"] == team:
				total += 1
	return total


# ----- pieces -----

static func _record_text(record: Vector2i) -> String:
	return "%d–%d" % [record.x, record.y]


static func _centered_badge(team: Team, diameter: float) -> TeamBadge:
	var badge := TeamBadge.create(team, diameter)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


## A name with a muted line under it, and one over it if `over` is given.
static func _names(title: String, is_player: bool, under: String, over := "") -> Control:
	var v := UIStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if over != "":
		v.add_child(UIStyle.label(over, 14, UIStyle.MUTED))
	v.add_child(UIStyle.label(title, 18, UIStyle.PLAYER if is_player else UIStyle.TEXT, 700))
	v.add_child(UIStyle.label(under, 14, UIStyle.MUTED))
	return v


static func _cell(text: String, font_size: int, color: Color, weight := 400) -> Label:
	var l := UIStyle.label(text, font_size, color, weight)
	l.custom_minimum_size.x = 100
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## A row with a line under it, tinted for the player's team. `clickable`
## ones light up on hover.
static func _table_row(content: Control, is_player: bool, clickable := false) -> PanelContainer:
	var row := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PLAYER_ROW if is_player else Color(UIStyle.PANEL_RAISED, 0.0), 0, UIStyle.BORDER, 0)
	s.border_width_bottom = 1
	s.content_margin_left = 10
	s.content_margin_right = 10
	row.add_theme_stylebox_override("panel", s)
	row.add_child(content)
	UIStyle.ignore_mouse(content)
	if clickable:
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var lit := s.duplicate() as StyleBoxFlat
		lit.bg_color = UIStyle.PLAYER_ROW.lightened(0.06) if is_player else UIStyle.PANEL_RAISED
		row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override("panel", lit))
		row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", s))
	return row


static func _scroll(content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return scroll


## A trophy, or the dashed outline of one that hasn't been won.
static func _trophy(color: Color, height: float, won: bool) -> Control:
	var trophy: Control = BracketScreen.Trophy.create(color, height) if won else TrophyOutline.new()
	trophy.custom_minimum_size = Vector2(height, height)
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return trophy


## BracketScreen.Trophy's shape, dashed.
class TrophyOutline extends Control:
	const LINES: Array = [
		[Vector2(0.22, 0.08), Vector2(0.78, 0.08), Vector2(0.72, 0.42), Vector2(0.5, 0.58), Vector2(0.28, 0.42), Vector2(0.22, 0.08)],
		[Vector2(0.22, 0.12), Vector2(0.08, 0.16), Vector2(0.09, 0.32), Vector2(0.25, 0.38)],
		[Vector2(0.78, 0.12), Vector2(0.92, 0.16), Vector2(0.91, 0.32), Vector2(0.75, 0.38)],
		[Vector2(0.5, 0.58), Vector2(0.5, 0.78)],
		[Vector2(0.28, 0.78), Vector2(0.72, 0.78), Vector2(0.72, 0.9), Vector2(0.28, 0.9), Vector2(0.28, 0.78)],
	]

	func _draw() -> void:
		for line: Array in LINES:
			for i in range(1, line.size()):
				draw_dashed_line(line[i - 1] * size, line[i] * size, UIStyle.DIM, 2.0, 5.0)
