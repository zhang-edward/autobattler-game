class_name Telegraph
extends Node2D

## Marks the ground where a boss attack is about to hit. It fills up until then.

const LAYER := -50
const COLOR := Color(0.95, 0.25, 0.2)

## 0 when the warning starts, 1 when it hits
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

# On the floor, before IsometryUtils squashes it. A lane has a size, a circle a radius.
var _radius := 0.0
var _size := Vector2.ZERO

static func circle(source: SkirmishEntity, at: Vector2, radius: float) -> Telegraph:
	var telegraph := _create(source, at)
	telegraph._radius = radius
	return telegraph

## `half_height` is in screen pixels
static func lane(source: SkirmishEntity, from: Vector2, to_x: float, half_height: float) -> Telegraph:
	var telegraph := _create(source, Vector2((from.x + to_x) * 0.5, from.y))
	telegraph._size = Vector2(absf(to_x - from.x), half_height * 2.0)
	return telegraph

static func _create(source: SkirmishEntity, at: Vector2) -> Telegraph:
	var telegraph := Telegraph.new()
	telegraph.z_index = LAYER
	telegraph.add_to_group("telegraphs")
	source.get_parent().get_parent().add_child(telegraph)
	telegraph.global_position = at
	return telegraph

func covers(point: Vector2) -> bool:
	var offset := point - global_position
	if _radius > 0.0:
		offset.y /= IsometryUtils.DEPTH_SCALE
		return offset.length() <= _radius
	return absf(offset.x) <= _size.x * 0.5 and absf(offset.y) <= _size.y * 0.5

func _draw() -> void:
	if _radius > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, IsometryUtils.DEPTH_SCALE))
		draw_circle(Vector2.ZERO, _radius, Color(COLOR, 0.2))
		draw_circle(Vector2.ZERO, _radius * progress, Color(COLOR, 0.35))
		draw_circle(Vector2.ZERO, _radius, COLOR, false, 5.0, true)
		return
	draw_rect(Rect2(-_size * 0.5, _size), Color(COLOR, 0.2))
	var filled := Vector2(_size.x, _size.y * progress)
	draw_rect(Rect2(-filled * 0.5, filled), Color(COLOR, 0.35))
	draw_rect(Rect2(-_size * 0.5, _size), COLOR, false, 4.0)
