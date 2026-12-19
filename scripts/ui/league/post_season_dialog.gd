class_name PostSeasonDialog
extends Control

## Shown over the hub when the regular season ends: whether the player made
## the post-season, their seed and first opponent, or where they finished.

signal finished

const PANEL_WIDTH := 760.0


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
	var bracket := League.bracket
	var made_it := bracket != null and bracket.has_team(team)
	var table := League.standings()
	var row := table.row_for(team)
	var accent := UIStyle.GOLD if made_it else UIStyle.MUTED

	var v := UIStyle.vbox(18)
	v.custom_minimum_size.x = PANEL_WIDTH - 72

	var top := UIStyle.hbox(22)
	top.add_child(TeamBadge.create(team, 92))
	var title := UIStyle.vbox(2)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(UIStyle.label("REGULAR SEASON COMPLETE", 14, accent, 700))
	title.add_child(UIStyle.label("You made the post-season!" if made_it else "Missed the post-season", 34, UIStyle.TEXT, 700))
	var finish := "The %s finished %s at %d–%d" % [team.team_name, UIStyle.ordinal(table.rank_of(team)), row.wins, row.losses]
	var sub := UIStyle.label(finish + (" and are the #%d seed." % bracket.seed_of(team) if made_it else "."), 18, UIStyle.TEXT.darkened(0.05))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_child(sub)
	top.add_child(title)
	v.add_child(top)

	if made_it:
		var match_ := bracket.current_match_for(team)
		var opponent := match_.team_b if match_.team_a == team else match_.team_a
		v.add_child(_matchup(opponent, bracket.seed_of(opponent)))
		v.add_child(_text("Win %s best-of-5 matches in a row to take the title. Lose once and your season is over." % ("two" if bracket.round_count() == 2 else "three")))
	else:
		v.add_child(_text("Only the top %d make the post-season. The upside: you'll pick earlier in the draft." % League.playoff_teams()))

	var bottom := UIStyle.hbox(0)
	bottom.add_child(UIStyle.spacer())
	var go := UIStyle.primary_button("TO THE %s" % bracket.round_name(0).to_upper() if made_it else "SEE THE BRACKET", 21)
	go.custom_minimum_size = Vector2(300, 60)
	go.pressed.connect(func() -> void:
		finished.emit()
		queue_free())
	bottom.add_child(go)
	v.add_child(bottom)

	var panel := UIStyle.panel(v, 36)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD.darkened(0.2) if made_it else UIStyle.BORDER
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	return panel


## "QUARTERFINALS  vs [badge] Opponent  #5 seed"
func _matchup(opponent: Team, seed: int) -> Control:
	var h := UIStyle.hbox(14)
	var round_label := UIStyle.label(League.bracket.round_name(0).to_upper(), 14, UIStyle.MUTED, 700)
	round_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(round_label)
	h.add_child(UIStyle.spacer())
	var vs := UIStyle.label("vs", 18, UIStyle.MUTED)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(vs)
	h.add_child(TeamBadge.create(opponent, 44))
	var name := UIStyle.label(opponent.team_name, 22, UIStyle.TEXT, 700)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name)
	var seed_label := UIStyle.label("#%d seed" % seed, 16, UIStyle.OPPONENT, 600)
	seed_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(seed_label)
	return UIStyle.panel(h, 16, UIStyle.PANEL_RAISED)


static func _text(text: String) -> Label:
	var label := UIStyle.label(text, 17, UIStyle.TEXT.darkened(0.05))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
