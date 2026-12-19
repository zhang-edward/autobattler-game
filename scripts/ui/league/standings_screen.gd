class_name StandingsScreen
extends HBoxContainer

## The league table (mockup 07), with the player's next match, the last
## week's results and the league leaders down the right.

signal match_preview_pressed
## A team's row was clicked: open their page.
signal team_pressed(team: Team)

const SIDE_WIDTH := 420.0

const ROW_HEIGHT := 50.0
## Column widths after the team name, in order.
const COLUMNS := [
	["W", 64.0], ["L", 64.0], ["Win %", 96.0], ["Round diff", 116.0],
	["Streak", 92.0], ["Last 5", 170.0], ["GB", 56.0],
]
const RANK_WIDTH := 46.0
const BADGE_WIDTH := 52.0
## Inset at each end of a row, so the player's highlight has some room.
const ROW_PADDING := 10.0


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	var standings := League.standings()
	add_child(_table(standings))
	add_child(_side_column(standings))


# ----- table -----

func _table(standings: Standings) -> Control:
	var rows := UIStyle.vbox(0)
	rows.add_child(_header_row())
	rows.add_child(_rule(UIStyle.BORDER))
	var player := League.player_team()
	var next_match := League.player_match()
	var next_opponent := next_match.opponent_of(player) if next_match != null else null
	var leader := standings.leader()
	for i in standings.rows.size():
		var row := standings.rows[i]
		rows.add_child(_team_row(i + 1, row, leader, row.team == next_opponent))
		if i + 1 == League.playoff_teams():
			rows.add_child(_cut_line())
		elif i < standings.rows.size() - 1:
			rows.add_child(_rule(UIStyle.BORDER))
	var panel := UIStyle.panel(rows, 24)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _header_row() -> Control:
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = 40
	h.add_child(_cell(UIStyle.label("#", 14, UIStyle.MUTED), RANK_WIDTH, HORIZONTAL_ALIGNMENT_LEFT))
	var team_label := UIStyle.label("Team", 14, UIStyle.MUTED)
	team_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(team_label)
	for column in COLUMNS:
		h.add_child(_cell(UIStyle.label(column[0], 14, UIStyle.MUTED), column[1]))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(ROW_PADDING))
	margin.add_theme_constant_override("margin_right", int(ROW_PADDING))
	margin.add_child(h)
	return margin


func _team_row(rank: int, row: Standings.Row, leader: Standings.Row, is_next: bool) -> Control:
	var is_player := row.team.is_player
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = ROW_HEIGHT

	var rank_color := UIStyle.WIN if rank <= League.playoff_teams() else UIStyle.MUTED
	h.add_child(_cell(UIStyle.label(str(rank), 18, rank_color, 600), RANK_WIDTH, HORIZONTAL_ALIGNMENT_LEFT))
	var badge_box := CenterContainer.new()
	badge_box.custom_minimum_size.x = BADGE_WIDTH
	badge_box.add_child(TeamBadge.create(row.team, 38))
	h.add_child(badge_box)

	var name_row := UIStyle.hbox(10)
	name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_padding(8))
	var name := UIStyle.label(row.team.team_name, 19, UIStyle.PLAYER if is_player else UIStyle.TEXT, 700 if is_player else 500)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(name)
	if is_player:
		name_row.add_child(UIStyle.pill("YOU", UIStyle.MUTED))
	elif is_next:
		name_row.add_child(UIStyle.pill("NEXT", UIStyle.MUTED))
	h.add_child(name_row)

	h.add_child(_cell(UIStyle.label(str(row.wins), 19, UIStyle.TEXT, 700), COLUMNS[0][1]))
	h.add_child(_cell(UIStyle.label(str(row.losses), 19, UIStyle.TEXT), COLUMNS[1][1]))
	h.add_child(_cell(UIStyle.label(UIStyle.win_pct(row.win_pct()) if row.played() > 0 else "—", 19), COLUMNS[2][1]))
	var diff := row.round_diff()
	var diff_color := UIStyle.WIN if diff > 0 else (UIStyle.LOSS if diff < 0 else UIStyle.TEXT)
	h.add_child(_cell(UIStyle.label(UIStyle.signed(diff), 19, diff_color), COLUMNS[3][1]))
	var streak := row.streak()
	var streak_color := UIStyle.WIN if streak.begins_with("W") else UIStyle.LOSS
	h.add_child(_cell(UIStyle.label(streak if streak != "" else "—", 19, streak_color if streak != "" else UIStyle.MUTED, 700), COLUMNS[4][1]))
	h.add_child(_cell(_last_five(row), COLUMNS[5][1]))
	var gb := row.games_behind(leader)
	var gb_text := "—" if row == leader or gb <= 0.0 else (str(int(gb)) if is_equal_approx(gb, roundf(gb)) else "%.1f" % gb)
	h.add_child(_cell(UIStyle.label(gb_text, 19), COLUMNS[6][1], HORIZONTAL_ALIGNMENT_RIGHT))

	var highlight := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PLAYER_ROW if is_player else Color(0, 0, 0, 0), 4, UIStyle.PLAYER_ROW, 0)
	s.content_margin_left = ROW_PADDING
	s.content_margin_right = ROW_PADDING
	# Clickable: opens the team's page. Rows light up on hover.
	var hover := s.duplicate() as StyleBoxFlat
	hover.bg_color = UIStyle.PLAYER_ROW.lightened(0.05) if is_player else UIStyle.PANEL_RAISED
	highlight.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	highlight.tooltip_text = "View %s" % row.team.team_name
	highlight.mouse_entered.connect(func() -> void: highlight.add_theme_stylebox_override("panel", hover))
	highlight.mouse_exited.connect(func() -> void: highlight.add_theme_stylebox_override("panel", s))
	highlight.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			team_pressed.emit(row.team))
	UIStyle.ignore_mouse(h)
	highlight.add_theme_stylebox_override("panel", s)
	highlight.add_child(h)
	return highlight


func _last_five(row: Standings.Row) -> Control:
	var pills := UIStyle.hbox(6)
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	for won in row.last_results(5):
		pills.add_child(UIStyle.pill("W" if won else "L", UIStyle.WIN if won else UIStyle.LOSS, true, 11, 22))
	return pills


func _cell(content: Control, width: float, align := HORIZONTAL_ALIGNMENT_CENTER) -> Control:
	var box := HBoxContainer.new()
	box.custom_minimum_size.x = width
	box.alignment = {
		HORIZONTAL_ALIGNMENT_LEFT: BoxContainer.ALIGNMENT_BEGIN,
		HORIZONTAL_ALIGNMENT_CENTER: BoxContainer.ALIGNMENT_CENTER,
		HORIZONTAL_ALIGNMENT_RIGHT: BoxContainer.ALIGNMENT_END,
	}[align]
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(content)
	return box


static func _rule(color: Color) -> Control:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size.y = 1
	return line


static func _padding(width: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = width
	return c


## The dashed line under 8th place: teams above it make the post-season.
static func _cut_line() -> Control:
	var line := DashedLine.new()
	line.custom_minimum_size.y = 3
	line.tooltip_text = "Top %d make the post-season" % League.playoff_teams()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	return line


class DashedLine extends Control:
	func _draw() -> void:
		draw_dashed_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), UIStyle.WIN, 2.0, 7.0, true, true)


# ----- side column -----

func _side_column(standings: Standings) -> Control:
	var col := UIStyle.vbox(20)
	col.custom_minimum_size.x = SIDE_WIDTH
	col.add_child(_next_match_card(standings))
	col.add_child(_results_card())
	var leaders := _leaders_card()
	leaders.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(leaders)
	return col


func _next_match_card(standings: Standings) -> Control:
	var v := UIStyle.vbox(12)
	var player := League.player_team()
	var match_ := League.player_match()
	if match_ == null:
		v.add_child(UIStyle.heading(_no_match_heading()))
		v.add_child(UIStyle.label(_no_match_text(), 20, UIStyle.TEXT, 700))
		return UIStyle.panel(v, 22)

	v.add_child(UIStyle.heading("Next match · " + SeasonHub.match_label(match_)))
	var opponent := match_.opponent_of(player)
	var row := UIStyle.hbox(8)
	row.add_child(UIStyle.label("vs " + opponent.team_name, 21, UIStyle.TEXT, 700))
	row.add_child(UIStyle.spacer())
	var opp_row := standings.row_for(opponent)
	row.add_child(UIStyle.label("%d–%d · %s" % [opp_row.wins, opp_row.losses, UIStyle.ordinal(standings.rank_of(opponent))], 18, UIStyle.MUTED))
	v.add_child(row)
	var button := UIStyle.primary_button("MATCH PREVIEW")
	button.custom_minimum_size.y = 60
	button.pressed.connect(match_preview_pressed.emit)
	v.add_child(button)
	return UIStyle.panel(v, 22)


func _no_match_heading() -> String:
	return "Season over" if League.phase == League.Phase.SEASON_OVER else "Post-season"


func _no_match_text() -> String:
	if League.phase == League.Phase.SEASON_OVER:
		var champion := League.bracket.champion()
		return "%s are champions" % champion.team_name
	return "You're out of the post-season"


func _results_card() -> Control:
	var v := UIStyle.vbox(4)
	var results := League.last_results()
	var matches: Array[LeagueMatch] = results["matches"]
	v.add_child(UIStyle.heading(("%s results" % results["label"]) if results["label"] != "" else "Results"))
	v.add_child(_padding_v(6))
	if matches.is_empty():
		v.add_child(UIStyle.label("No matches played yet", 16, UIStyle.MUTED))
		return UIStyle.panel(v, 22)
	var sorted := matches.duplicate()
	# The player's match first, like the mockup.
	sorted.sort_custom(func(a: LeagueMatch, b: LeagueMatch) -> bool:
		return a.involves(League.player_team()) and not b.involves(League.player_team()))
	for match_ in sorted:
		v.add_child(_result_row(match_))
	return UIStyle.panel(v, 22)


func _result_row(match_: LeagueMatch) -> Control:
	var winner := match_.winner()
	var loser := match_.loser()
	var is_player := match_.involves(League.player_team())
	var h := UIStyle.hbox(10)
	h.custom_minimum_size.y = 40
	var left := UIStyle.label(winner.team_name, 16, UIStyle.PLAYER if winner.is_player else UIStyle.TEXT, 700)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.clip_text = true
	h.add_child(left)
	var score := UIStyle.label("%d–%d" % [match_.rounds_won_by(winner), match_.rounds_won_by(loser)], 16, UIStyle.TEXT, 700)
	score.custom_minimum_size.x = 40
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(score)
	var right := UIStyle.label(loser.team_name, 16, UIStyle.PLAYER if loser.is_player else UIStyle.MUTED)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	right.clip_text = true
	h.add_child(right)
	for l in [left, score, right]:
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wrap := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PLAYER_ROW if is_player else Color(0, 0, 0, 0), 4, UIStyle.PLAYER_ROW, 0)
	s.content_margin_left = 8
	s.content_margin_right = 8
	wrap.add_theme_stylebox_override("panel", s)
	wrap.add_child(h)
	return wrap


func _leaders_card() -> Control:
	var v := UIStyle.vbox(0)
	v.add_child(UIStyle.heading("League leaders"))
	v.add_child(_padding_v(10))
	var leaders := League.league_leaders()
	var categories := [
		["damage", "Most damage", func(n: int) -> String: return UIStyle.thousands(n)],
		["mvps", "Most MVPs", func(n: int) -> String: return str(n)],
		["combo", "Best combo", func(n: int) -> String: return "%d hits" % n],
	]
	var shown := 0
	for category in categories:
		if not leaders.has(category[0]):
			continue
		if shown > 0:
			v.add_child(_rule(UIStyle.BORDER))
		v.add_child(_leader_row(category[1], leaders[category[0]], category[2]))
		shown += 1
	if shown == 0:
		v.add_child(UIStyle.label("No fights yet", 16, UIStyle.MUTED))
	return UIStyle.panel(v, 22)


func _leader_row(title: String, entry: Dictionary, format: Callable) -> Control:
	var hero: Hero = entry["hero"]
	var team: Team = entry["team"]
	var h := UIStyle.hbox(12)
	h.custom_minimum_size.y = 66
	var face := UIStyle.portrait(hero, 42)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(face)
	var text := UIStyle.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UIStyle.label(title, 14, UIStyle.MUTED))
	var name_row := UIStyle.hbox(6)
	name_row.add_child(UIStyle.label(hero.hero_name, 19, UIStyle.PLAYER if team.is_player else UIStyle.TEXT, 700))
	var team_label := UIStyle.label("· " + UIStyle.short_team_name(team), 14, UIStyle.MUTED)
	team_label.size_flags_vertical = Control.SIZE_SHRINK_END
	name_row.add_child(team_label)
	text.add_child(name_row)
	h.add_child(text)
	var value := UIStyle.label(format.call(entry["value"]), 21, UIStyle.TEXT, 700)
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(value)
	return h


static func _padding_v(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	return c
