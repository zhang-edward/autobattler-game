class_name SeasonIntroDialog
extends Control

## The season intro (mockup 11b), shown over the hub when a season starts:
## the league and how the season works.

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
	var v := UIStyle.vbox(16)
	v.custom_minimum_size.x = PANEL_WIDTH - 72

	var top := UIStyle.hbox(22)
	top.add_child(TeamBadge.create(team, 92))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(UIStyle.label("SEASON %d" % League.season, 14, UIStyle.PLAYER, 700))
	# Only shown when the player starts in a new league (League.intro_pending).
	title.add_child(UIStyle.label("Welcome to the %s" % League.league_name(), 34, UIStyle.TEXT, 700))
	top.add_child(title)
	v.add_child(top)

	var size := League.fight_size()
	v.add_child(UIStyle.tile_grid([
		["Teams", str(League.teams.size())],
		["Season", "%d matches, one against each team" % (League.teams.size() - 1)],
		["Fights", "%dv%d, best of %d rounds" % [size, size, LeagueMatch.ROUNDS_TO_WIN * 2 - 1]],
		["Post-season", "Top %d teams" % League.playoff_teams()],
		["Level limit", str(League.level_cap())],
		["Match pay", "%s a win · %s a loss" % [UIStyle.money(Finances.match_pay(2, 1)), UIStyle.money(Finances.match_pay(1, 2))]],
	], 2, 19))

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
