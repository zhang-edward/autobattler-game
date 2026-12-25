class_name LightningBolt
extends Node2D

const SECONDS := 0.25
const HEIGHT := 1100.0
const SEGMENTS := 9
const SPREAD := 45.0

var _points := PackedVector2Array()

static func spawn(at: Vector2) -> void:
	if EffectManager.instance == null:
		return
	var bolt := LightningBolt.new()
	for i in SEGMENTS + 1:
		var sway := 0.0 if i == SEGMENTS else randf_range(-SPREAD, SPREAD)
		bolt._points.append(Vector2(sway, -HEIGHT * (1.0 - float(i) / SEGMENTS)))
	EffectManager.instance.add_child(bolt)
	bolt.global_position = at
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "modulate:a", 0.0, SECONDS)
	tween.tween_callback(bolt.queue_free)

func _draw() -> void:
	draw_polyline(_points, Color(0.55, 0.8, 1.0, 0.7), 26.0, true)
	draw_polyline(_points, Color.WHITE, 9.0, true)
