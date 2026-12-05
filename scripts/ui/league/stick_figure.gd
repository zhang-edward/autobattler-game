@tool
class_name StickFigure
extends Control

## A simple stick figure for the match preview's VS art.

@export var color := Color.WHITE:
	set(value):
		color = value
		queue_redraw()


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
