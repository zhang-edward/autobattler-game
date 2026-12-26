class_name Telegraph
extends Node2D

## Marks the part of the floor where a boss attack is about to hit. It fills up until then.

const LAYER := -50
const COLOR := Color(0.95, 0.25, 0.2)
const HEIGHT := 36.0

## 0 when the warning starts, 1 when it hits
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

var _width := 0.0

static func around(source: SkirmishEntity, x: float, radius: float) -> Telegraph:
	return between(source, x - radius, x + radius)

static func between(source: SkirmishEntity, from_x: float, to_x: float) -> Telegraph:
	var telegraph := Telegraph.new()
	telegraph._width = absf(to_x - from_x)
	telegraph.z_index = LAYER
	telegraph.add_to_group("telegraphs")
	source.get_parent().get_parent().add_child(telegraph)
	telegraph.global_position = Vector2((from_x + to_x) * 0.5, source.global_position.y)
	return telegraph

func covers(x: float) -> bool:
	return absf(x - global_position.x) <= _width * 0.5

func _draw() -> void:
	draw_rect(_strip(_width), Color(COLOR, 0.25))
	draw_rect(_strip(_width * clampf(progress, 0.0, 1.0)), Color(COLOR, 0.45))
	draw_rect(_strip(_width), COLOR, false, 4.0)

func _strip(width: float) -> Rect2:
	return Rect2(-width * 0.5, -HEIGHT * 0.5, width, HEIGHT)
