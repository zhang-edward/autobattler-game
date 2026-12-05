class_name SeasonEndScreen
extends Control

## The end of a season (mockups 12, 12b, 12c): how the player's season
## ended (promoted, champions, eliminated or missed the post-season), the
## league's season awards, and either what's new next season (promoted) or
## the player's heroes and draft pick. The button opens payday (PaydayDialog:
## the season's salaries are paid), then goes to the offseason
## (OffseasonScreen), which starts the next season when it's done.

const OFFSEASON_SCENE := "res://scenes/offseason.tscn"
const MARGIN := 36.0
const AWARDS_WIDTH := 1050.0
const EMBLEM_SIZE := 146.0

var _player: Team
var _champion: Team
var _promoted := false
var _won_title := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	if League.teams.is_empty() or League.phase != League.Phase.SEASON_OVER:
		push_warning("SeasonEndScreen opened before the season is over")
	_player = League.player_team()
	_champion = League.bracket.champion() if League.bracket != null else null
	_won_title = _champion == _player
	_promoted = League.promoted_team() == _player

	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MARGIN))
	add_child(margin)
	var column := UIStyle.vbox(22)
	margin.add_child(column)

	var title := UIStyle.hbox(18)
	title.add_child(UIStyle.label("SEASON %d COMPLETE" % League.season, 32, UIStyle.TEXT, 700))
	var sub := UIStyle.label("%s · %s" % [_player.team_name, LeagueTier.display_name(League.tier)], 19, UIStyle.MUTED)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(sub)
	column.add_child(title)
	column.add_child(_banner())
	var body := UIStyle.hbox(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_awards_panel())
	body.add_child(_next_season_panel() if _promoted else _heroes_panel())
	column.add_child(body)


# ----- banner -----

func _banner() -> Control:
	var h := UIStyle.hbox(34)
	h.custom_minimum_size.y = 150
	h.add_child(_banner_emblem())
	var text := UIStyle.vbox(2)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var league_name := LeagueTier.display_name(League.tier)
	var kicker := ""
	var headline := ""
	var line := ""
	var row := League.standings().row_for(_player)
	if _won_title:
		var final_match: LeagueMatch = League.bracket.current_round()[0]
		kicker = "%s champions" % league_name
		headline = "Promoted to %s!" % LeagueTier.display_name(LeagueTier.next_tier(League.tier)) if _promoted else "Champions!"
		line = "Beat the %s %d–%d in the final." % [final_match.loser().team_name, final_match.rounds_won_by(_player), final_match.rounds_lost_by(_player)]
	elif League.bracket.has_team(_player):
		var lost := League.elimination_match(_player)
		var round_name := Bracket.round_name(_round_index(lost))
		kicker = "Post-season · %s" % round_name
		headline = "Eliminated"
		line = "Lost %d–%d to the %s in the %s." % [lost.rounds_won_by(_player), lost.rounds_lost_by(_player), lost.winner().team_name, round_name.to_lower()]
	else:
		var table := League.standings()
		var rank := table.rank_of(_player)
		var cutoff := table.rows[Bracket.SEED_COUNT - 1]
		var short := cutoff.wins - row.wins
		kicker = "Season over"
		headline = "Missed the post-season"
		line = "Finished %s of %d" % [UIStyle.ordinal(rank), League.teams.size()]
		if short > 0:
			line += ", %s short of %s place." % ["one win" if short == 1 else "%d wins" % short, UIStyle.ordinal(Bracket.SEED_COUNT)]
		else:
			line += ", out on tiebreakers."
	var accent := UIStyle.GOLD if _won_title else UIStyle.PLAYER
	text.add_child(UIStyle.heading(kicker, accent))
	text.add_child(UIStyle.label(headline, 68, UIStyle.GOLD if _won_title else UIStyle.TEXT, 700, true))
	text.add_child(UIStyle.label(line, 21, UIStyle.TEXT.darkened(0.05)))
	h.add_child(text)

	var facts := []
	if League.bracket.has_team(_player):
		var rounds := League.post_season_rounds(_player)
		facts = [["Regular season", "%d–%d" % [row.wins, row.losses]],
			["Seed", UIStyle.ordinal(League.bracket.seed_of(_player))],
			["Post-season rounds", "%d–%d" % [rounds.x, rounds.y]]]
	else:
		facts = [["Record", "%d–%d" % [row.wins, row.losses]],
			["Finish", UIStyle.ordinal(League.standings().rank_of(_player))],
			["Round diff", UIStyle.signed(row.round_diff())]]
	for fact in facts:
		h.add_child(TeamScreen._divider())
		var f := UIStyle.vbox(2)
		f.alignment = BoxContainer.ALIGNMENT_CENTER
		f.add_child(UIStyle.label(fact[0], 16, UIStyle.TEXT.darkened(0.12)))
		f.add_child(UIStyle.label(fact[1], 34, UIStyle.TEXT, 700))
		h.add_child(f)
	var gap := Control.new()
	gap.custom_minimum_size.x = 24
	h.add_child(gap)

	var panel := UIStyle.panel(h, 26)
	if _won_title:
		var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
		s.bg_color = UIStyle.GOLD.darkened(0.84)
		s.border_color = UIStyle.GOLD
		s.set_border_width_all(2)
	return panel


func _banner_emblem() -> Control:
	if not _won_title:
		return TeamBadge.create(_player, EMBLEM_SIZE)
	var ring := Emblem.new()
	ring.custom_minimum_size = Vector2(EMBLEM_SIZE, EMBLEM_SIZE)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(BracketScreen.Trophy.create(UIStyle.GOLD, 72))
	ring.add_child(center)
	return ring


## The gold ring behind the champions' trophy.
class Emblem extends Control:
	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 2
		draw_circle(size * 0.5, r, UIStyle.GOLD.darkened(0.78))
		draw_arc(size * 0.5, r, 0, TAU, 64, UIStyle.GOLD, 3.0, true)


func _round_index(match_: LeagueMatch) -> int:
	for i in League.bracket.rounds.size():
		if League.bracket.rounds[i].has(match_):
			return i
	return 0


# ----- awards -----

func _awards_panel() -> Control:
	var awards := League.season_awards()
	var v := UIStyle.vbox(14)
	v.add_child(UIStyle.section_header("Season awards", "League-wide · %s" % LeagueTier.display_name(League.tier)))
	var h := UIStyle.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(_mvp_card(awards.get("mvp", {})))
	var rows := UIStyle.vbox(10)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var specs := [
		["most_improved", "Most improved", func(hero: Hero) -> String: return "Lv %d → %d" % [hero.season_stats.start_level, hero.level]],
		["best_defender", "Best defender", func(hero: Hero) -> String: return "%s dmg taken per fight" % UIStyle.thousands(hero.season_stats.avg_damage_taken())],
		["best_support", "Best support", func(hero: Hero) -> String: return "%s healing" % UIStyle.thousands(hero.season_stats.healing)],
		["damage_leader", "Damage leader", func(hero: Hero) -> String: return "%s dmg" % UIStyle.thousands(hero.season_stats.damage_dealt)],
	]
	for spec in specs:
		if awards.has(spec[0]):
			var award: Dictionary = awards[spec[0]]
			rows.add_child(_award_row(spec[1], award["hero"], award["team"], spec[2].call(award["hero"])))
	if awards.has("manager"):
		rows.add_child(_manager_row(awards["manager"]["team"]))
	h.add_child(rows)
	v.add_child(h)
	var panel := UIStyle.panel(v, 24)
	panel.custom_minimum_size.x = AWARDS_WIDTH
	return panel


func _mvp_card(award: Dictionary) -> Control:
	var v := UIStyle.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_award_label("League MVP", true))
	if award.is_empty():
		v.add_child(_centered(UIStyle.label("—", 30, UIStyle.MUTED)))
	else:
		var hero: Hero = award["hero"]
		var team: Team = award["team"]
		var face := UIStyle.portrait(hero, 180)
		(face.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UIStyle.GOLD
		(face.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(3)
		v.add_child(_centered(face))
		var name := UIStyle.label(hero.hero_name, 30, UIStyle.PLAYER if team.is_player else UIStyle.TEXT, 700)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(name)
		var team_label := UIStyle.label(team.team_name, 18, UIStyle.TEXT.darkened(0.1))
		team_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(team_label)
		var stats := hero.season_stats
		var chip := UIStyle.pill("%s dmg · %d MVP%s" % [UIStyle.thousands(stats.damage_dealt), stats.mvps, "" if stats.mvps == 1 else "s"], UIStyle.MUTED.darkened(0.2), false, 15)
		(chip.get_child(0) as Label).add_theme_color_override("font_color", UIStyle.TEXT)
		v.add_child(_centered(chip))
		if team.is_player:
			v.add_child(_centered(UIStyle.pill("YOUR TEAM", UIStyle.PLAYER, true, 12)))
	var is_player: bool = not award.is_empty() and (award["team"] as Team).is_player
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.GOLD.darkened(0.84) if is_player else UIStyle.PANEL_RAISED, 10,
		UIStyle.GOLD.darkened(0.2) if is_player else UIStyle.BORDER, 1)
	s.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", s)
	panel.custom_minimum_size.x = 330
	panel.add_child(v)
	return panel


func _award_row(title: String, hero: Hero, team: Team, value: String) -> Control:
	var h := UIStyle.hbox(14)
	h.add_child(_award_label(title, team.is_player))
	h.add_child(UIStyle.portrait(hero, 52))
	h.add_child(_name_block(hero.hero_name, team.team_name, team.is_player))
	h.add_child(_value_label(value))
	return _award_box(h, team.is_player)


func _manager_row(team: Team) -> Control:
	var row := League.standings().row_for(team)
	var h := UIStyle.hbox(14)
	h.add_child(_award_label("Manager of the year", team.is_player))
	var badge := TeamBadge.create(team, 52, UIStyle.OPPONENT)
	h.add_child(badge)
	h.add_child(_name_block("You" if team.is_player else team.team_name,
		team.team_name if team.is_player else "", team.is_player))
	var value := "%d–%d regular season" % [row.wins, row.losses]
	if team == _champion:
		value = "Champions · %d–%d" % [row.wins, row.losses]
	h.add_child(_value_label(value))
	return _award_box(h, team.is_player)


func _award_label(title: String, gold: bool) -> Control:
	var h := UIStyle.hbox(8)
	h.custom_minimum_size.x = 190
	var trophy := BracketScreen.Trophy.create(UIStyle.GOLD if gold else UIStyle.MUTED, 15)
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(trophy)
	var l := UIStyle.heading(title, UIStyle.GOLD if gold else UIStyle.TEXT.darkened(0.15))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


static func _name_block(name: String, sub: String, is_player: bool) -> Control:
	var v := UIStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIStyle.hbox(8)
	top.add_child(UIStyle.label(name, 20, UIStyle.PLAYER if is_player else UIStyle.TEXT, 700))
	if is_player:
		top.add_child(UIStyle.pill("YOUR TEAM", UIStyle.PLAYER, true, 11))
	v.add_child(top)
	if sub != "":
		v.add_child(UIStyle.label(sub, 15, UIStyle.TEXT.darkened(0.15)))
	return v


static func _value_label(text: String) -> Label:
	var l := UIStyle.label(text, 17, UIStyle.TEXT.darkened(0.05))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


static func _award_box(content: Control, is_player: bool) -> Control:
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.GOLD.darkened(0.84) if is_player else UIStyle.PANEL_RAISED, 10,
		UIStyle.GOLD.darkened(0.2) if is_player else UIStyle.BORDER, 1)
	s.content_margin_left = 20
	s.content_margin_right = 20
	panel.add_theme_stylebox_override("panel", s)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return panel


static func _centered(content: Control) -> Control:
	var c := CenterContainer.new()
	c.add_child(content)
	return c


# ----- right panel -----

## Promoted: the league they're moving up to and what it unlocks.
func _next_season_panel() -> Control:
	var next := LeagueTier.next_tier(League.tier)
	var v := UIStyle.vbox(14)
	v.add_child(UIStyle.section_header("Next season"))
	var league_card := UIStyle.hbox(10)
	var names := UIStyle.vbox(0)
	names.add_child(UIStyle.label("League", 15, UIStyle.TEXT.darkened(0.12)))
	names.add_child(UIStyle.label(LeagueTier.display_name(next), 28, UIStyle.GOLD, 700))
	league_card.add_child(names)
	league_card.add_child(UIStyle.spacer())
	var size := LeagueTier.fight_size(next)
	var tagline := UIStyle.label("Tougher teams · %dv%d tag fights" % [size, size], 17, UIStyle.TEXT.darkened(0.05))
	tagline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	league_card.add_child(tagline)
	var card := PanelContainer.new()
	var s := UIStyle.box(UIStyle.GOLD.darkened(0.84), 10, UIStyle.GOLD.darkened(0.4), 1)
	s.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", s)
	card.add_child(league_card)
	v.add_child(card)

	v.add_child(UIStyle.heading("New in %s" % LeagueTier.display_name(next)))
	var unlocks := []
	unlocks.append(["%dv%d tag fights" % [size, size], "Field a lead and %d tag-ins." % LeagueTier.tag_in_count(next)])
	if LeagueTier.trades_unlocked(next) and not LeagueTier.trades_unlocked(League.tier):
		unlocks.append(["Trades", "Swap heroes and picks with other teams."])
	if LeagueTier.free_agency_unlocked(next) and not LeagueTier.free_agency_unlocked(League.tier):
		unlocks.append(["Free agency", "Sign unsigned heroes, for a signing fee."])
	if LeagueTier.negotiation_unlocked(next) and not LeagueTier.negotiation_unlocked(League.tier):
		unlocks.append(["Contract negotiation", "Extend and re-sign your heroes."])
	for i in unlocks.size():
		if i > 0:
			v.add_child(RosterScreen._rule())
		var row := UIStyle.hbox(14)
		row.custom_minimum_size.y = 64
		var icon := UIStyle.pill("🔓", UIStyle.GOLD.darkened(0.5), false, 14)
		row.add_child(icon)
		var text := UIStyle.vbox(0)
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_child(UIStyle.label(unlocks[i][0], 20, UIStyle.TEXT, 700))
		text.add_child(UIStyle.label(unlocks[i][1], 15, UIStyle.TEXT.darkened(0.12)))
		row.add_child(text)
		v.add_child(row)
	v.add_child(BracketScreen._filler())
	v.add_child(_continue_button())
	var panel := UIStyle.panel(v, 24)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


## Everyone else: their heroes' season, the champions and their draft pick.
func _heroes_panel() -> Control:
	var v := UIStyle.vbox(10)
	v.add_child(UIStyle.section_header("Your heroes this season"))
	var columns := [["Fights", 64.0], ["W–L", 64.0], ["Avg dmg", 80.0], ["Avg taken", 80.0], ["Healing", 76.0], ["Combo", 70.0]]
	var head := UIStyle.hbox(0)
	var hero_head := UIStyle.label("Hero", 14, UIStyle.TEXT.darkened(0.15))
	hero_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hero_head)
	for c in columns:
		var l := UIStyle.label(c[0], 14, UIStyle.TEXT.darkened(0.15))
		l.custom_minimum_size.x = c[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(l)
	v.add_child(head)
	# The rows scroll when a full roster doesn't fit above the cards below.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := UIStyle.vbox(10)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	v.add_child(scroll)
	var heroes := _player.roster.duplicate()
	heroes.sort_custom(func(a: Hero, b: Hero) -> bool: return a.season_stats.fights > b.season_stats.fights)
	for hero: Hero in heroes:
		var s := hero.season_stats
		var row := UIStyle.hbox(0)
		row.custom_minimum_size.y = 50
		var who := UIStyle.hbox(10)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(UIStyle.portrait(hero, 34))
		var names := UIStyle.vbox(0)
		names.add_child(UIStyle.label(hero.hero_name, 17, UIStyle.TEXT, 700))
		names.add_child(UIStyle.label("Lv %d · %s" % [hero.level, Hero.power_type_name(hero.power_type)], 13, UIStyle.TEXT.darkened(0.15)))
		who.add_child(names)
		row.add_child(who)
		var none := s.fights == 0
		var values := [str(s.fights), "%d–%d" % [s.wins, s.losses],
			"—" if none else UIStyle.thousands(s.avg_damage_dealt()),
			"—" if none else UIStyle.thousands(s.avg_damage_taken()),
			"—" if s.healing == 0 else UIStyle.thousands(s.healing),
			"—" if s.best_combo == 0 else "%d hits" % s.best_combo]
		for i in columns.size():
			var l := UIStyle.label(values[i], 17, UIStyle.TEXT)
			l.custom_minimum_size.x = columns[i][1]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
		rows.add_child(row)
		rows.add_child(RosterScreen._rule())

	if _champion != null and not _won_title:
		v.add_child(_champions_card())
	if not _won_title:
		v.add_child(_draft_card())
	v.add_child(_continue_button())
	var panel := UIStyle.panel(v, 24)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _champions_card() -> Control:
	var final_match: LeagueMatch = League.bracket.current_round()[0]
	var h := UIStyle.hbox(18)
	h.add_child(TeamBadge.create(_champion, 70, UIStyle.OPPONENT))
	var v := UIStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UIStyle.heading("%s champions" % LeagueTier.display_name(League.tier), UIStyle.GOLD))
	v.add_child(UIStyle.label(_champion.team_name, 26, UIStyle.TEXT, 700))
	# AI champions don't actually move up a league (yet), so no "promoted".
	var line := "Beat the %s %d–%d in the final" % [final_match.loser().team_name, final_match.rounds_won_by(_champion), final_match.rounds_lost_by(_champion)]
	v.add_child(UIStyle.label(line, 15, UIStyle.TEXT.darkened(0.08)))
	h.add_child(v)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.GOLD.darkened(0.86), 10, UIStyle.GOLD.darkened(0.45), 1)
	s.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(h)
	return panel


func _draft_card() -> Control:
	var picks := League.player_draft_picks()
	var h := UIStyle.hbox(10)
	var left := UIStyle.vbox(0)
	left.add_child(UIStyle.label("Your draft pick" if picks.size() <= 1 else "Your draft picks", 15, UIStyle.TEXT.darkened(0.12)))
	var numbers: Array[String] = []
	for pick in picks:
		numbers.append("#%d" % pick)
	left.add_child(UIStyle.label(", ".join(numbers) if not picks.is_empty() else "—", 34, UIStyle.TEXT, 700))
	h.add_child(left)
	h.add_child(UIStyle.spacer())
	var note_text := "The deeper a team goes in the post-season, the later it picks." if League.bracket.has_team(_player) \
		else "Missing the post-season puts you near the top of the draft."
	var note := UIStyle.label(note_text, 15, UIStyle.TEXT.darkened(0.08))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(note)
	var panel := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.BORDER, 1)
	s.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", s)
	panel.add_child(h)
	return panel


func _continue_button() -> Button:
	var b := UIStyle.primary_button("TO THE OFFSEASON", 25)
	b.custom_minimum_size.y = 68
	b.pressed.connect(func() -> void:
		if League.salaries_paid:
			get_tree().change_scene_to_file(OFFSEASON_SCENE)
			return
		var payday := PaydayDialog.new()
		payday.paid.connect(func() -> void: get_tree().change_scene_to_file(OFFSEASON_SCENE))
		add_child(payday))
	return b
