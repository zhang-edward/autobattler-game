class_name BlastEffect
extends Node2D

## A dome that spreads from a point on the floor.

const SECONDS := 0.35
const COLOR := Color(1.0, 0.75, 0.35)
const WIDTH := 28.0
const POINTS := 32

var radius := 300.0
var _progress := 0.0

func _ready() -> void:
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_set_progress, 0.0, 1.0, SECONDS)
	tween.tween_callback(queue_free)

func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()

func _draw() -> void:
	if _progress <= 0.0:
		return
	var fade := 1.0 - _progress
	var dome := PackedVector2Array()
	for i in POINTS + 1:
		dome.append(Vector2.from_angle(PI + PI * i / POINTS) * radius * _progress)
	draw_colored_polygon(dome, Color(COLOR, 0.35 * fade))
	draw_arc(Vector2.ZERO, radius * _progress, PI, TAU, POINTS, Color(COLOR, fade), WIDTH * fade + 2.0, true)
