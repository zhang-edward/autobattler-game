class_name SeasonIntroDialog
extends Control

## The season intro (mockup 11b), shown over the hub when a season starts:
## the league, how the season works, and what's at stake.

signal finished

const PANEL_WIDTH := 840.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(_panel())


func _panel() -> Control:
	var team := League.player_team()
	var league_name := LeagueTier.display_name(League.tier)
	var v := UIStyle.vbox(16)
	v.custom_minimum_size.x = PANEL_WIDTH - 72

	var top := UIStyle.hbox(22)
	top.add_child(TeamBadge.create(team, 92))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(UIStyle.label("SEASON %d" % League.season, 14, UIStyle.PLAYER, 700))
	var new_league: bool = League.season == 1 or League.promoted_last_season
	title.add_child(UIStyle.label(("Welcome to the %s" if new_league else "Back to the %s") % league_name, 34, UIStyle.TEXT, 700))
	var sub := UIStyle.label(_subtitle(team), 18, UIStyle.TEXT.darkened(0.05))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)

	var size := LeagueTier.fight_size(League.tier)
	v.add_child(UIStyle.tile_grid([
		["Teams", str(League.teams.size())],
		["Season", "%d matches, one against each team" % (League.teams.size() - 1)],
		["Fights", "%dv%d tag, best of %d rounds" % [size, size, LeagueMatch.ROUNDS_TO_WIN * 2 - 1]],
		["Salary cap", UIStyle.money(LeagueTier.payroll_cap(League.tier))],
	], 2, 19))

	var stakes := UIStyle.label(_stakes(), 17, UIStyle.TEXT.darkened(0.05))
	stakes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(stakes)

	var bottom := UIStyle.hbox(0)
	bottom.add_child(UIStyle.spacer())
	var go := UIStyle.primary_button("TO THE SEASON", 23)
	go.custom_minimum_size = Vector2(266, 62)
	go.pressed.connect(func() -> void:
		finished.emit()
		queue_free())
	bottom.add_child(go)
	v.add_child(bottom)

	var panel := UIStyle.panel(v, 36)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.PLAYER.darkened(0.15)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	return panel


static func _subtitle(team: Team) -> String:
	if League.season == 1:
		var star: Hero = team.roster[0] if not team.roster.is_empty() else null
		return "The %s start at the bottom, with %s as your first hero." % [team.team_name, star.hero_name if star else "a rookie"]
	if League.promoted_last_season:
		return "The %s move up after winning the %s title." % [team.team_name, LeagueTier.display_name(League.tier - 1 as LeagueTier.Tier)]
	return "Another shot at the %s title for the %s." % [LeagueTier.display_name(League.tier), team.team_name]


static func _stakes() -> String:
	var text := "Finish in the top %d to make the post-season. " % Bracket.SEED_COUNT
	if LeagueTier.is_top_tier(League.tier):
		text += "Win the championship to be crowned %s champions." % LeagueTier.display_name(League.tier)
	else:
		text += "Win the championship to be promoted to the %s." % LeagueTier.display_name(LeagueTier.next_tier(League.tier))
	return text + " Miss out, and you'll pick earlier in the draft."
