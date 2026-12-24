class_name BlastEffect
extends Node2D

## A ring that spreads along the ground.

const SECONDS := 0.35
const COLOR := Color(1.0, 0.75, 0.35)
const WIDTH := 28.0

var radius := 300.0
var _progress := 0.0

func _ready() -> void:
	scale.y = IsometryUtils.DEPTH_SCALE
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_set_progress, 0.0, 1.0, SECONDS)
	tween.tween_callback(queue_free)

func _set_progress(value: float) -> void:
	_progress = value
	queue_redraw()

func _draw() -> void:
	var fade := 1.0 - _progress
	draw_circle(Vector2.ZERO, radius * _progress, Color(COLOR, 0.35 * fade))
	draw_arc(Vector2.ZERO, radius * _progress, 0.0, TAU, 64, Color(COLOR, fade), WIDTH * fade + 2.0, true)
