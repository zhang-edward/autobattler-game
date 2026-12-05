class_name TeamBadge
extends Control

## A team's round badge: the abbreviation in a ringed circle. The ring is
## the player's team colour for their team, and grey for everyone else
## unless a colour is given.

var team: Team
var ring_color: Color = UIStyle.DIM
var _diameter := 40.0


static func create(team_: Team, diameter := 40.0, ring := Color(0, 0, 0, 0)) -> TeamBadge:
	var badge := TeamBadge.new()
	badge.team = team_
	badge._diameter = diameter
	# The player's badge is always in their team colour (picked on New Game).
	if team_ != null and team_.is_player:
		badge.ring_color = team_.color
	elif ring.a > 0.0:
		badge.ring_color = ring
	badge.custom_minimum_size = Vector2(diameter, diameter)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var ring_width := maxf(radius * 0.07, 1.5)
	draw_circle(center, radius - ring_width * 0.5, ring_color.darkened(0.75))
	draw_arc(center, radius - ring_width * 0.5, 0.0, TAU, 48, ring_color, ring_width, true)
	if team == null:
		return
	var font := UIStyle.font(700)
	var font_size := int(radius * 0.72)
	var text_size := font.get_string_size(team.abbreviation, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.35)
	var text_color := ring_color if team.is_player or ring_color != UIStyle.DIM else UIStyle.MUTED
	draw_string(font, baseline, team.abbreviation, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
