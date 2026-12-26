class_name Shockwave
extends Node2D

## Runs along the floor both ways and hits everyone it passes who isn't in the air.

const SPEED := 750.0
const MAX_RADIUS := 1500.0
const THICKNESS := 26.0
const HEIGHT := 90.0
# TUNE: how high a jump has to be to clear it
const CLEAR_HEIGHT := 25.0

var radius := 0.0
var _source: SkirmishEntity
var _damage := 0
var _passed: Array[SkirmishEntity] = []

static func spawn(source: SkirmishEntity, damage: int) -> void:
	var wave := Shockwave.new()
	wave._source = source
	wave._damage = damage
	wave.z_index = Telegraph.LAYER + 1
	wave.add_to_group("shockwaves")
	source.get_parent().get_parent().add_child(wave)
	wave.global_position = source.global_position

func _physics_process(delta: float) -> void:
	radius += SPEED * delta
	if radius >= MAX_RADIUS or not is_instance_valid(_source) or _source.is_dead:
		queue_free()
		return
	for target in _source.brain.opponents():
		if _passed.has(target) or absf(distance_to(target) - radius) > THICKNESS:
			continue
		if target.z > -CLEAR_HEIGHT:
			_passed.append(target)
			target.take_hit(HitConfig.create(_damage, Vector2(250.0, -300.0), true), _source)
	queue_redraw()

func distance_to(target: SkirmishEntity) -> float:
	return absf(target.global_position.x - global_position.x)

func _draw() -> void:
	for side: float in [-1.0, 1.0]:
		var front := side * (radius + THICKNESS)
		var back := side * (radius - THICKNESS * 2.0)
		draw_colored_polygon([Vector2(back, 0.0), Vector2(front, -HEIGHT), Vector2(front, 0.0)], Color(Telegraph.COLOR, 0.8))
		draw_line(Vector2(back, 0.0), Vector2(front, -HEIGHT), Color.WHITE, 6.0, true)
