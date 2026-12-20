class_name TeamBadge
extends Control

## A team's round badge: the abbreviation in a ringed circle, in the team's
## colour (picked on New Game for the player's, LeagueGenerator for the rest).

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/team_badge.tscn"

var team: Team


static func create(team_: Team, diameter := 40.0) -> TeamBadge:
	var badge := (load(SCENE) as PackedScene).instantiate() as TeamBadge
	badge.custom_minimum_size = Vector2(diameter, diameter)
	badge.setup(team_)
	return badge


## Shows `team_`. The size comes from the node's minimum size.
func setup(team_: Team) -> void:
	team = team_
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var color := team.color if team != null else UIStyle.DIM
	var ring_width := maxf(radius * 0.07, 1.5)
	draw_circle(center, radius - ring_width * 0.5, color.darkened(0.75))
	draw_arc(center, radius - ring_width * 0.5, 0.0, TAU, 48, color, ring_width, true)
	if team == null:
		return
	var font := UIStyle.font(700)
	var font_size := int(radius * 0.72)
	var text_size := font.get_string_size(team.abbreviation, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.35)
	draw_string(font, baseline, team.abbreviation, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
