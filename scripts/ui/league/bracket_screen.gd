class_name BracketScreen
extends HBoxContainer

## The post-season bracket (mockups 10, 10b): each round's matches as cards
## joined by lines (quarterfinals to final, or just semifinals and final), the champion box, and a side panel about
## the player's post-season: their next match, how they went out, or the
## champions once the final is played.
##
## In this game each pairing is one best-of-3 match (the mockups show
## series of games), so cards show rounds won.

signal preview_pressed
signal standings_pressed
## The player is out (or missed it): sim the rest of the post-season.
signal sim_pressed
## Season over: on to the end-of-season screen.
signal continue_pressed
signal team_pressed(team: Team)

const SIDE_WIDTH := 420.0
const CARD_SIZE := Vector2(360, 160)
const COLUMN_SPACING := 480.0
## The most rounds there can be; the view is laid out to fit them.
const MAX_ROUNDS := 3
const TOP := 74.0
const CARD_SPACING := 200.0
const LINE_COLOR := Color("34405a")

var _player: Team


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	_player = League.player_team()
	var bracket_panel := UIStyle.panel(_bracket_view(), 28)
	bracket_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(bracket_panel)
	add_child(_side_panel())


# ----- bracket -----

func _bracket_view() -> Control:
	var view := BracketLines.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bracket := League.bracket
	var rounds := bracket.round_count()
	# A shorter bracket is the last columns of the full one, centred.
	var skipped := MAX_ROUNDS - rounds
	var column_x: Array[float] = []
	var centers: Array[Array] = []
	for column in rounds:
		column_x.append((column + skipped * 0.5) * COLUMN_SPACING)
		var head := UIStyle.vbox(2)
		head.position = Vector2(column_x[column], 0)
		head.add_child(UIStyle.label(bracket.round_name(column).to_upper(), 20, UIStyle.TEXT, 700))
		head.add_child(UIStyle.label(_round_subtitle(column), 15, UIStyle.MUTED))
		view.add_child(head)
		# Each card is level with the middle of the two that feed it.
		var group := 1 << (column + skipped)
		centers.append([])
		for i in 1 << (rounds - 1 - column):
			centers[column].append(TOP + CARD_SIZE.y * 0.5 + CARD_SPACING * ((i + 0.5) * group - 0.5))
	for column in rounds:
		for i in centers[column].size():
			var match_: LeagueMatch = null
			if bracket.rounds.size() > column:
				match_ = bracket.rounds[column][i]
			var card := _match_card(column, match_)
			card.position = Vector2(column_x[column], centers[column][i] - CARD_SIZE.y * 0.5)
			view.add_child(card)
	view.centers = centers
	view.column_x = column_x
	view.player_path = _player_path()

	var champion_box := _champion_box()
	champion_box.position = Vector2(column_x[-1], centers[-1][0] + CARD_SIZE.y * 0.5 + 60)
	view.add_child(champion_box)

	var link := UIStyle.secondary_button("Regular season standings", 16)
	link.custom_minimum_size = Vector2(CARD_SIZE.x, 46)
	link.position = champion_box.position + Vector2(0, 150 + 24)
	link.pressed.connect(standings_pressed.emit)
	view.add_child(link)
	return view


static func _round_subtitle(column: int) -> String:
	if column == 0:
		return "Best of 5 · top %d seeds" % League.playoff_teams()
	if column < League.bracket.round_count() - 1:
		return "Best of 5"
	return "Best of 5 · for the title"


## Each (column, index) match the player's team won, so the lines they
## advanced along are drawn in their colour.
func _player_path() -> Dictionary:
	var path := {}
	var bracket := League.bracket
	for column in bracket.rounds.size():
		for i in bracket.rounds[column].size():
			var m := bracket.rounds[column][i] as LeagueMatch
			if m.is_played and m.winner() == _player:
				path[Vector2i(column, i)] = true
	return path


func _match_card(column: int, match_: LeagueMatch) -> Control:
	var bracket := League.bracket
	var is_player := match_ != null and match_.involves(_player)
	var is_final := column == bracket.round_count() - 1
	var champions := is_final and match_ != null and match_.is_played
	var v := UIStyle.vbox(0)

	var header := UIStyle.hbox(6)
	header.custom_minimum_size.y = 28
	header.add_child(UIStyle.heading(bracket.round_name(column), UIStyle.MUTED if not champions else UIStyle.DARK_TEXT))
	header.add_child(UIStyle.spacer())
	if champions:
		header.add_child(UIStyle.heading("Champions", UIStyle.DARK_TEXT))
	elif is_player:
		var live := match_ != null and not match_.is_played
		header.add_child(UIStyle.heading("Your match · next" if live else "Your match", UIStyle.PLAYER))
	var header_box := PanelContainer.new()
	var hs := UIStyle.box(UIStyle.GOLD if champions else (UIStyle.PLAYER_ROW if is_player else UIStyle.PANEL_RAISED), 0, UIStyle.BORDER, 0)
	hs.corner_radius_top_left = 10
	hs.corner_radius_top_right = 10
	hs.content_margin_left = 14
	hs.content_margin_right = 14
	header_box.add_theme_stylebox_override("panel", hs)
	header_box.add_child(header)
	v.add_child(header_box)

	if match_ == null:
		v.add_child(_tbd_row())
		v.add_child(_rule())
		v.add_child(_tbd_row())
		v.add_child(_footer("Waiting for the %s" % bracket.round_name(column - 1).to_lower(), UIStyle.MUTED))
	else:
		v.add_child(_team_row(match_, match_.team_a))
		v.add_child(_rule())
		v.add_child(_team_row(match_, match_.team_b))
		var footer := ""
		var footer_color := UIStyle.MUTED
		if match_.is_played:
			footer = "%s win %d–%d" % [UIStyle.short_team_name(match_.winner()), match_.rounds_won_by(match_.winner()), match_.rounds_lost_by(match_.winner())]
			if champions:
				footer_color = UIStyle.GOLD
		else:
			footer = "Up next"
			if is_player:
				footer_color = UIStyle.PLAYER
		v.add_child(_footer(footer, footer_color))

	var card := PanelContainer.new()
	var border := UIStyle.GOLD if champions else (UIStyle.PLAYER if is_player else UIStyle.BORDER)
	var s := UIStyle.box(UIStyle.PANEL_RAISED.darkened(0.1), 10, border, 2 if (champions or is_player) else 1)
	s.set_content_margin_all(0)
	card.add_theme_stylebox_override("panel", s)
	card.custom_minimum_size = CARD_SIZE
	card.size = CARD_SIZE
	card.add_child(v)
	return card


func _team_row(match_: LeagueMatch, team: Team) -> Control:
	var played := match_.is_played
	var lost := played and match_.loser() == team
	var won := played and match_.winner() == team
	var h := UIStyle.hbox(10)
	h.custom_minimum_size.y = 50
	var seed_label := UIStyle.label(str(League.bracket.seed_of(team)), 16, UIStyle.MUTED)
	seed_label.custom_minimum_size.x = 16
	seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(seed_label)
	var badge := TeamBadge.create(team, 32, UIStyle.OPPONENT if not team.is_player else Color(0, 0, 0, 0))
	h.add_child(badge)
	var name_color := UIStyle.PLAYER if team.is_player else UIStyle.TEXT
	if lost:
		name_color = name_color.darkened(0.45)
	var name := UIStyle.label(team.team_name, 18, name_color, 700 if team.is_player else 500)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name)
	if played:
		h.add_child(UIStyle.label(str(match_.rounds_won_by(team)), 24, UIStyle.WIN if won else UIStyle.MUTED, 700))
	for child in h.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := PanelContainer.new()
	var rs := UIStyle.box(UIStyle.PLAYER_ROW if team.is_player else Color(0, 0, 0, 0), 0, UIStyle.BORDER, 0)
	rs.content_margin_left = 12
	rs.content_margin_right = 14
	row.add_theme_stylebox_override("panel", rs)
	row.add_child(h)
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.tooltip_text = "View %s" % team.team_name
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			team_pressed.emit(team))
	UIStyle.ignore_mouse(h)
	return row


static func _tbd_row() -> Control:
	var h := UIStyle.hbox(10)
	h.custom_minimum_size.y = 50
	var pad := Control.new()
	pad.custom_minimum_size.x = 16
	h.add_child(pad)
	h.add_child(EmptyBadge.new())
	var l := UIStyle.label("To be decided", 18, UIStyle.MUTED)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_child(h)
	return m


static func _footer(text: String, color: Color) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_top", 2)
	m.add_child(UIStyle.label(text, 14, color))
	return m


static func _rule() -> Control:
	return RosterScreen._rule()


func _champion_box() -> Control:
	var champion := League.bracket.champion()
	var v := UIStyle.vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var trophy := Trophy.create(UIStyle.GOLD if champion != null else UIStyle.MUTED, 34)
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(trophy)
	var kicker := UIStyle.heading("%s champion" % League.league_name(), UIStyle.TEXT.darkened(0.15))
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kicker)
	var name := UIStyle.label(champion.team_name if champion != null else "To be decided", 22,
		(UIStyle.GOLD if champion != null else UIStyle.MUTED), 700)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name)
	if champion == null:
		var dashed := UIStyle.dashed_box(v, 150)
		dashed.custom_minimum_size = Vector2(CARD_SIZE.x, 150)
		dashed.size = dashed.custom_minimum_size
		return dashed
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.GOLD.darkened(0.8), 10, UIStyle.GOLD, 2))
	panel.custom_minimum_size = Vector2(CARD_SIZE.x, 150)
	panel.size = panel.custom_minimum_size
	panel.add_child(v)
	return panel


## Draws the lines joining each round's cards to the next round's.
class BracketLines extends Control:
	var centers: Array[Array] = []
	var column_x: Array[float] = []
	var player_path := {}

	func _draw() -> void:
		for column in centers.size() - 1:
			var x0: float = column_x[column] + CARD_SIZE.x
			var x2: float = column_x[column + 1]
			var xm := (x0 + x2) * 0.5
			for i in centers[column + 1].size():
				var top: float = centers[column][i * 2]
				var bottom: float = centers[column][i * 2 + 1]
				var target: float = centers[column + 1][i]
				var top_color := UIStyle.PLAYER if player_path.has(Vector2i(column, i * 2)) else LINE_COLOR
				var bottom_color := UIStyle.PLAYER if player_path.has(Vector2i(column, i * 2 + 1)) else LINE_COLOR
				var out_color := UIStyle.PLAYER if top_color == UIStyle.PLAYER or bottom_color == UIStyle.PLAYER else LINE_COLOR
				draw_line(Vector2(x0, top), Vector2(xm, top), top_color, 2)
				draw_line(Vector2(xm, top), Vector2(xm, target), top_color, 2)
				draw_line(Vector2(x0, bottom), Vector2(xm, bottom), bottom_color, 2)
				draw_line(Vector2(xm, bottom), Vector2(xm, target), bottom_color, 2)
				draw_line(Vector2(xm, target), Vector2(x2, target), out_color, 2)


class EmptyBadge extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(32, 32)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		draw_arc(size * 0.5, 15, 0, TAU, 32, UIStyle.DIM, 1.5, true)


## A simple trophy cup.
class Trophy extends Control:
	var color := Color.WHITE

	static func create(color_: Color, height: float) -> Trophy:
		var t := Trophy.new()
		t.color = color_
		t.custom_minimum_size = Vector2(height, height)
		return t

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var lw := maxf(h * 0.07, 2.0)
		# Cup
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.22, h * 0.08), Vector2(w * 0.78, h * 0.08),
			Vector2(w * 0.72, h * 0.42), Vector2(w * 0.5, h * 0.58), Vector2(w * 0.28, h * 0.42),
		]), color)
		# Handles
		draw_arc(Vector2(w * 0.22, h * 0.24), w * 0.14, PI * 0.5, PI * 1.5, 12, color, lw, true)
		draw_arc(Vector2(w * 0.78, h * 0.24), w * 0.14, -PI * 0.5, PI * 0.5, 12, color, lw, true)
		# Stem and base
		draw_rect(Rect2(w * 0.45, h * 0.56, w * 0.1, h * 0.2), color)
		draw_rect(Rect2(w * 0.28, h * 0.78, w * 0.44, h * 0.12), color)


# ----- side panel -----

func _side_panel() -> Control:
	var panel: PanelContainer
	if League.phase == League.Phase.SEASON_OVER:
		panel = _champions_panel()
	elif League.player_match() != null:
		panel = _your_match_panel()
	else:
		panel = _out_panel()
	panel.custom_minimum_size.x = SIDE_WIDTH
	return panel


func _your_match_panel() -> PanelContainer:
	var match_ := League.player_match()
	var opponent := match_.opponent_of(_player)
	var round_index := League.bracket.current_round_index()
	var v := UIStyle.vbox(16)
	v.add_child(UIStyle.heading("Your match · %s" % League.bracket.round_name(round_index), UIStyle.PLAYER))
	var teams := UIStyle.hbox(10)
	teams.add_child(_side_team(_player))
	var vs := UIStyle.label("vs", 26, UIStyle.MUTED, 700, true)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	teams.add_child(vs)
	teams.add_child(_side_team(opponent))
	v.add_child(teams)
	v.add_child(_rule())
	for row in _player_results():
		v.add_child(row)
	var goal := UIStyle.label(_stakes_text(round_index), 17, UIStyle.TEXT.darkened(0.05))
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(goal)
	v.add_child(_filler())
	var button := UIStyle.primary_button("MATCH PREVIEW", 26)
	button.custom_minimum_size.y = 68
	button.pressed.connect(preview_pressed.emit)
	v.add_child(button)
	return _side_box(v, UIStyle.PLAYER)


static func _stakes_text(round_index: int) -> String:
	if round_index >= League.bracket.round_count() - 1:
		if LeagueRules.is_top_tier(League.tier):
			return "Win the final to be crowned champions."
		return "Win the final to move up to the %s." % LeagueRules.display_name(LeagueRules.next_tier(League.tier))
	return "Win to reach the %s." % League.bracket.round_name(round_index + 1).to_lower()


func _side_team(team: Team) -> Control:
	var v := UIStyle.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var badge := TeamBadge.create(team, 76, UIStyle.OPPONENT)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(badge)
	var name := UIStyle.label(team.team_name, 18, UIStyle.TEXT, 700)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name)
	var seed_label := UIStyle.label("%s seed" % UIStyle.ordinal(League.bracket.seed_of(team)), 15, UIStyle.MUTED)
	seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(seed_label)
	return v


## A row per post-season match the player has played: W/L, round and score.
func _player_results() -> Array[Control]:
	var rows: Array[Control] = []
	var bracket := League.bracket
	for column in bracket.rounds.size():
		for match_ in bracket.rounds[column]:
			var m := match_ as LeagueMatch
			if not m.is_played or not m.involves(_player):
				continue
			var won := m.winner() == _player
			var h := UIStyle.hbox(12)
			h.custom_minimum_size.y = 40
			var round_label := UIStyle.label(bracket.round_name(column), 15, UIStyle.MUTED)
			round_label.custom_minimum_size.x = 110
			h.add_child(round_label)
			h.add_child(UIStyle.pill("W" if won else "L", UIStyle.WIN if won else UIStyle.LOSS, true, 12, 24))
			var text := "%s %d–%d vs %s" % ["Won" if won else "Lost", m.rounds_won_by(_player), m.rounds_lost_by(_player), UIStyle.short_team_name(m.opponent_of(_player))]
			h.add_child(UIStyle.label(text, 17, UIStyle.TEXT))
			for child in h.get_children():
				(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rows.append(h)
	return rows


## The player is out, or missed the post-season.
func _out_panel() -> PanelContainer:
	var v := UIStyle.vbox(14)
	var in_it := League.bracket.has_team(_player)
	v.add_child(UIStyle.heading("Your post-season"))
	if in_it:
		var lost := League.elimination_match(_player)
		v.add_child(UIStyle.label("Eliminated", 40, UIStyle.TEXT, 700, true))
		if lost != null:
			var round_index := League.bracket.rounds.find(_round_of(lost))
			var line := UIStyle.label("Lost %d–%d to the %s in the %s." % [lost.rounds_won_by(_player), lost.rounds_lost_by(_player),
				lost.winner().team_name, League.bracket.round_name(round_index).to_lower()], 17, UIStyle.TEXT.darkened(0.05))
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(line)
		v.add_child(_rule())
		for row in _player_results():
			v.add_child(row)
	else:
		var table := League.standings()
		v.add_child(UIStyle.label("Missed the post-season", 34, UIStyle.TEXT, 700, true))
		var line := UIStyle.label("Finished %s of %d. The top %d make the post-season." % [UIStyle.ordinal(table.rank_of(_player)),
			League.teams.size(), League.playoff_teams()], 17, UIStyle.TEXT.darkened(0.05))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(line)
	v.add_child(_filler())
	var button := UIStyle.primary_button("SIM TO THE FINAL" if in_it else "SIM THE POST-SEASON", 24)
	button.custom_minimum_size.y = 68
	button.pressed.connect(sim_pressed.emit)
	v.add_child(button)
	return _side_box(v, UIStyle.BORDER)


func _round_of(match_: LeagueMatch) -> Array:
	for round_matches in League.bracket.rounds:
		if round_matches.has(match_):
			return round_matches
	return []


## The final has been played.
func _champions_panel() -> PanelContainer:
	var bracket := League.bracket
	var champion := bracket.champion()
	var final_match: LeagueMatch = bracket.current_round()[0]
	var won := champion == _player
	var v := UIStyle.vbox(12)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	var trophy := Trophy.create(UIStyle.GOLD, 64)
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(trophy)
	var title := UIStyle.label("CHAMPIONS!" if won else "%s champions" % League.league_name(), 46 if won else 22,
		UIStyle.GOLD, 700, won)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title)
	var name := UIStyle.label(champion.team_name, 22 if won else 30, UIStyle.TEXT, 700)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name)
	var line := UIStyle.label("Beat the %s %d–%d in the final" % [final_match.loser().team_name,
		final_match.rounds_won_by(champion), final_match.rounds_lost_by(champion)], 17, UIStyle.TEXT.darkened(0.05))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(line)
	v.add_child(RosterScreen._gap(8))

	var facts := []
	if final_match.box_score != null and final_match.box_score.mvp != null:
		facts.append(["Finals MVP", final_match.box_score.mvp.hero_name, UIStyle.TEXT])
	if won:
		var rounds := League.post_season_rounds(_player)
		facts.append(["Post-season rounds", "%d–%d" % [rounds.x, rounds.y], UIStyle.TEXT])
		facts.append(["Next season", LeagueRules.display_name(League.next_season_tier()) if League.player_promoted() else "Defend the title", UIStyle.GOLD])
	else:
		var yours := "Missed the post-season"
		var lost := League.elimination_match(_player)
		if lost != null:
			yours = "Out in the %s" % bracket.round_name(League.bracket.rounds.find(_round_of(lost))).to_lower()
		facts.append(["Your season", yours, UIStyle.TEXT])
	for i in facts.size():
		if i > 0:
			v.add_child(_rule())
		var h := UIStyle.hbox(8)
		h.custom_minimum_size.y = 44
		var key := UIStyle.label(facts[i][0], 18, UIStyle.TEXT.darkened(0.08))
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(key)
		h.add_child(UIStyle.spacer())
		var value := UIStyle.label(facts[i][1], 18, facts[i][2], 700)
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(value)
		v.add_child(h)
	v.add_child(_filler())
	var button := UIStyle.gold_button("CONTINUE", 26) if won else UIStyle.primary_button("CONTINUE", 26)
	button.custom_minimum_size.y = 68
	button.pressed.connect(continue_pressed.emit)
	v.add_child(button)
	var panel := _side_box(v, UIStyle.GOLD if won else UIStyle.BORDER)
	if won:
		(panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = UIStyle.GOLD.darkened(0.82)
	return panel


static func _side_box(content: Control, border: Color) -> PanelContainer:
	var panel := UIStyle.panel(content, 24)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = border
	s.set_border_width_all(2 if border != UIStyle.BORDER else 1)
	return panel


static func _filler() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c
