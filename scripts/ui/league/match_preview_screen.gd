class_name MatchPreviewScreen
extends VBoxContainer

## The Next Match tab (mockups 01, 01b): both teams, each lead's moves, a
## stat comparison, and the tag-ins. The player picks their lead and tag-ins
## here with the ⇅ buttons. Post-season matches get a "win or go home" header.

signal play_pressed
## Debug builds only: sim the match instead of playing it.
signal quick_sim_pressed
## Debug builds only: sim the whole rest of the season.
signal sim_season_pressed
signal team_pressed(team: Team)

const SIDE_WIDTH := 604.0
const TAG_IN_PANEL_HEIGHT := 166.0
## Tag-in slots shown, locked ones included (4v4 is the most there is).
const MAX_TAG_INS := 3

var _player: Team
var _opponent: Team
var _match: LeagueMatch
var _swap_menu: PopupMenu
## The lineup slot the swap menu is choosing for, and the heroes it lists.
var _swap_slot := 0
var _swap_choices: Array[Hero] = []


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	_player = League.player_team()
	_match = League.player_match()
	_opponent = _match.opponent_of(_player)
	_swap_menu = UIStyle.popup_menu()
	_swap_menu.id_pressed.connect(_on_swap_chosen)
	add_child(_swap_menu)
	_build()


func _build() -> void:
	for child in get_children():
		if child != _swap_menu:
			child.queue_free()
	add_child(_header())
	var body := UIStyle.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var player_lineup := League.lineup_for(_player)
	var opponent_lineup := League.lineup_for(_opponent)
	body.add_child(_side(player_lineup, true))
	body.add_child(_center(player_lineup[0], opponent_lineup[0]))
	body.add_child(_side(opponent_lineup, false))
	add_child(body)


# ----- header -----

func _header() -> Control:
	var h := UIStyle.hbox(20)
	h.add_child(_team_title(_player, true))
	var middle := UIStyle.vbox(2)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if League.phase == League.Phase.POST_SEASON:
		var stakes := "FOR THE TITLE" if _match == League.bracket.current_round()[0] and League.bracket.current_round().size() == 1 else "WIN OR GO HOME"
		var pill := UIStyle.pill(stakes, UIStyle.PLAYER, true, 12)
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		middle.add_child(pill)
		middle.add_child(_centered_label("%s · Best of %d rounds" % [SeasonHub.match_label(_match), _match.max_rounds()], 17, UIStyle.TEXT))
	else:
		middle.add_child(_centered_label("Best of %d rounds" % _match.max_rounds(), 17, UIStyle.TEXT))
	var last := _last_meeting()
	if last != "":
		middle.add_child(_centered_label(last, 16, UIStyle.MUTED))
	h.add_child(middle)
	h.add_child(_team_title(_opponent, false))
	return UIStyle.panel(h, 22)


func _team_title(team: Team, left: bool) -> Control:
	var h := UIStyle.hbox(18)
	var badge := TeamBadge.create(team, 78, UIStyle.PLAYER if left else UIStyle.OPPONENT)
	var v := UIStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var name := UIStyle.label(team.team_name, 32, UIStyle.TEXT, 700)
	var sub := UIStyle.label(_team_subtitle(team), 19, UIStyle.MUTED)
	if not left:
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(name)
	v.add_child(sub)
	if left:
		h.add_child(badge)
		h.add_child(v)
	else:
		h.add_child(v)
		h.add_child(badge)
	# The opponent's name opens their team page.
	if not left:
		h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		h.tooltip_text = "View %s" % team.team_name
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				team_pressed.emit(team))
		for child in [badge, v]:
			UIStyle.ignore_mouse(child)
	return h


## "2–4 · 11th of 16 · Lost 2", or "5th seed · 8–6" in the post-season.
static func _team_subtitle(team: Team) -> String:
	var standings := League.standings()
	var row := standings.row_for(team)
	var record := "%d–%d" % [row.wins, row.losses]
	if League.phase == League.Phase.POST_SEASON:
		return "%s seed · %s" % [UIStyle.ordinal(League.bracket.seed_of(team)), record]
	var parts := [record, "%s of %d" % [UIStyle.ordinal(standings.rank_of(team)), League.teams.size()]]
	var streak := row.streak()
	if streak != "":
		parts.append(("Won " if streak.begins_with("W") else "Lost ") + streak.substr(1))
	return " · ".join(parts)


## "Last met: lost 0–2", from the player's side. Empty if they haven't met.
func _last_meeting() -> String:
	var matches := League.schedule.all_matches()
	if League.bracket != null:
		matches.append_array(League.bracket.all_matches())
	var last: LeagueMatch = null
	for m in matches:
		if m.is_played and m.involves(_player) and m.involves(_opponent) and (last == null or m.week > last.week):
			last = m
	if last == null:
		return ""
	var won := last.winner() == _player
	return "Last met: %s %d–%d" % ["won" if won else "lost", last.rounds_won_by(_player), last.rounds_lost_by(_player)]


static func _centered_label(text: String, size: int, color: Color) -> Label:
	var l := UIStyle.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# ----- each side: lead card and tag-ins -----

func _side(lineup: Array[Hero], is_player: bool) -> Control:
	var v := UIStyle.vbox(16)
	v.custom_minimum_size.x = SIDE_WIDTH
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lead := _lead_card(lineup[0], is_player)
	lead.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(lead)
	v.add_child(_tag_ins(lineup, is_player))
	return v


func _lead_card(hero: Hero, is_player: bool) -> Control:
	var v := UIStyle.vbox(12)
	var top := UIStyle.hbox(12)
	top.add_child(UIStyle.label(hero.hero_name, 30, UIStyle.TEXT, 700))
	top.add_child(UIStyle.power_pill(hero.power_type, 14))
	top.add_child(UIStyle.spacer())
	var lv := UIStyle.label("Lv", 18, UIStyle.MUTED)
	lv.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(lv)
	top.add_child(UIStyle.label(str(hero.level), 28, UIStyle.TEXT, 700))
	if is_player:
		top.add_child(_swap_button(0, "Change lead"))
	v.add_child(top)
	var moves := MoveInfo.moveset(hero)
	for info in moves:
		if info.kind == MoveInfo.Kind.SUPER:
			v.add_child(MoveRow.create_super_card(info))
	for info in moves:
		if info.kind != MoveInfo.Kind.SUPER:
			v.add_child(MoveRow.create(info, false, true))
	return UIStyle.panel(v, 20)


func _tag_ins(lineup: Array[Hero], is_player: bool) -> Control:
	var v := UIStyle.vbox(6)
	v.add_child(UIStyle.heading("Tag-ins", UIStyle.PLAYER if is_player else UIStyle.OPPONENT))
	var open := LeagueTier.tag_in_count(League.tier)
	for i in MAX_TAG_INS:
		var slot := i + 1
		if i < open and slot < lineup.size():
			v.add_child(_tag_in_row(lineup[slot], slot, is_player))
		elif i >= open:
			v.add_child(_locked_row(i + 2))
	var panel := UIStyle.panel(v, 12)
	panel.custom_minimum_size.y = TAG_IN_PANEL_HEIGHT
	return panel


func _tag_in_row(hero: Hero, slot: int, is_player: bool) -> Control:
	var h := UIStyle.hbox(8)
	h.custom_minimum_size.y = 36
	var name := UIStyle.label(hero.hero_name, 17, UIStyle.TEXT, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name)
	var info := UIStyle.label("Lv %d · %s" % [hero.level, Hero.power_type_name(hero.power_type)], 16, UIStyle.MUTED)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(info)
	h.add_child(UIStyle.spacer())
	if hero.tag_in_move != null:
		var tag_in := MoveInfo.for_tag_in(hero.tag_in_move, EntityConfig.from_hero(hero))
		var tag_pill := UIStyle.pill(tag_in.move_name, UIStyle.MUTED.darkened(0.2), false, 14)
		(tag_pill.get_child(0) as Label).add_theme_color_override("font_color", UIStyle.TEXT)
		tag_pill.tooltip_text = tag_in.description
		h.add_child(tag_pill)
	if is_player:
		h.add_child(_swap_button(slot, "Change tag-in"))
	var p := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 6, UIStyle.PANEL_RAISED, 0)
	s.content_margin_left = 10
	s.content_margin_right = 6
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	p.add_child(h)
	return p


## "🔒 3v3 unlocks in Pro League"
static func _locked_row(fight_size: int) -> Control:
	var tier_name := ""
	for tier in LeagueTier.FIGHT_SIZE:
		if LeagueTier.FIGHT_SIZE[tier] == fight_size:
			tier_name = LeagueTier.display_name(tier)
	var text := UIStyle.label("🔒  %dv%d unlocks in %s" % [fight_size, fight_size, tier_name], 15, UIStyle.MUTED)
	var p := PanelContainer.new()
	var s := UIStyle.box(Color(0, 0, 0, 0), 6, UIStyle.BORDER, 1)
	s.content_margin_left = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	p.add_child(text)
	return p


# ----- picking the lineup -----

func _swap_button(slot: int, tooltip: String) -> Button:
	var b := Button.new()
	b.text = "⇅"
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(36, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", UIStyle.PLAYER)
	b.add_theme_color_override("font_hover_color", UIStyle.PLAYER.lightened(0.2))
	b.add_theme_stylebox_override("normal", UIStyle.box(Color(0, 0, 0, 0), 6, UIStyle.PLAYER, 1))
	b.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.PLAYER_ROW, 6, UIStyle.PLAYER, 1))
	b.add_theme_stylebox_override("pressed", UIStyle.box(UIStyle.PLAYER_ROW, 6, UIStyle.PLAYER, 1))
	b.pressed.connect(_open_swap_menu.bind(slot, b))
	return b


## Lists every other hero on the roster. Picking one already in the lineup
## swaps the two.
func _open_swap_menu(slot: int, button: Button) -> void:
	var lineup := League.player_lineup()
	_swap_slot = slot
	_swap_choices.clear()
	_swap_menu.clear()
	for hero in _player.roster:
		if hero == lineup[slot]:
			continue
		var where := lineup.find(hero)
		var note := ""
		if where == 0:
			note = "  (lead, swaps)"
		elif where > 0:
			note = "  (tag-in, swaps)"
		_swap_menu.add_item("%s · Lv %d %s%s" % [hero.hero_name, hero.level, Hero.power_type_name(hero.power_type), note], _swap_choices.size())
		_swap_choices.append(hero)
	_swap_menu.reset_size()
	var at := button.get_screen_position() + Vector2(0, button.size.y + 4)
	_swap_menu.popup(Rect2i(Vector2i(at), Vector2i(0, 0)))


func _on_swap_chosen(id: int) -> void:
	League.set_player_lineup_slot(_swap_slot, _swap_choices[id])
	_build()


# ----- middle: VS, stat comparison, play -----

func _center(player_lead: Hero, opponent_lead: Hero) -> Control:
	var v := UIStyle.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vs := UIStyle.hbox(30)
	vs.alignment = BoxContainer.ALIGNMENT_CENTER
	vs.add_child(StickFigure.create(UIStyle.PLAYER))
	var vs_label := UIStyle.label("VS", 76, UIStyle.GOLD, 700, true)
	vs_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vs.add_child(vs_label)
	vs.add_child(StickFigure.create(UIStyle.OPPONENT))
	v.add_child(vs)
	v.add_child(RosterScreen._gap(24))
	for stat in Hero.Stat.values():
		v.add_child(StatTip.wrap(_stat_row(stat, player_lead.get_stat(stat), opponent_lead.get_stat(stat)), stat))
		v.add_child(RosterScreen._rule())
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(filler)
	if OS.is_debug_build():
		var debug := UIStyle.hbox(10)
		var quick := UIStyle.secondary_button("Quick Sim (debug)", 16)
		quick.custom_minimum_size.y = 40
		quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick.pressed.connect(quick_sim_pressed.emit)
		debug.add_child(quick)
		var season := UIStyle.secondary_button("Sim Season (debug)", 16)
		season.custom_minimum_size.y = 40
		season.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		season.tooltip_text = "Sim the rest of the season, post-season included, and go to the end of the season"
		season.pressed.connect(sim_season_pressed.emit)
		debug.add_child(season)
		v.add_child(debug)
		v.add_child(RosterScreen._gap(12))
	var play := UIStyle.primary_button("PLAY MATCH", 34)
	play.custom_minimum_size.y = 90
	play.pressed.connect(play_pressed.emit)
	v.add_child(play)
	return v


## One stat, player's value left in orange and opponent's right in blue.
## The lower value of the two is dimmed.
static func _stat_row(stat: Hero.Stat, mine: int, theirs: int) -> Control:
	var h := UIStyle.hbox(0)
	h.custom_minimum_size.y = 50
	var left := UIStyle.label(str(mine), 28, UIStyle.PLAYER if mine >= theirs else UIStyle.PLAYER.darkened(0.35), 700 if mine > theirs else 400)
	var name := UIStyle.label(Hero.stat_name(stat), 19, UIStyle.TEXT.darkened(0.1))
	var right := UIStyle.label(str(theirs), 28, UIStyle.OPPONENT if theirs >= mine else UIStyle.OPPONENT.darkened(0.35), 700 if theirs > mine else 400)
	for l in [left, name, right]:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	return h


## A simple stick figure for the VS art.
class StickFigure extends Control:
	var color := Color.WHITE

	static func create(color_: Color) -> StickFigure:
		var f := StickFigure.new()
		f.color = color_
		f.custom_minimum_size = Vector2(110, 175)
		return f

	func _draw() -> void:
		var w := 11.0
		var cx := size.x * 0.5
		draw_circle(Vector2(cx, 24), 22, color)
		var neck := Vector2(cx, 44)
		var hip := Vector2(cx, 110)
		draw_line(neck, hip, color, w, true)
		var shoulder := Vector2(cx, 70)
		for arm in [Vector2(cx - 34, 84), Vector2(cx + 34, 84)]:
			draw_line(shoulder, arm, color, w, true)
			draw_circle(arm, w * 0.5, color)
		for foot in [Vector2(cx - 28, 162), Vector2(cx + 28, 162)]:
			draw_line(hip, foot, color, w, true)
			draw_circle(foot, w * 0.5, color)
		draw_circle(hip, w * 0.5, color)
