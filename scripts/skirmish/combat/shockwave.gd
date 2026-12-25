class_name Shockwave
extends Node2D

## A ring that spreads along the ground and hits everyone it passes who isn't
## in the air.

const SPEED := 750.0
const MAX_RADIUS := 1500.0
const THICKNESS := 26.0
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

## Along the ground
func distance_to(target: SkirmishEntity) -> float:
	var offset := target.global_position - global_position
	offset.y /= IsometryUtils.DEPTH_SCALE
	return offset.length()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, IsometryUtils.DEPTH_SCALE))
	draw_circle(Vector2.ZERO, radius, Color(Telegraph.COLOR, 0.8), false, THICKNESS, true)
	draw_circle(Vector2.ZERO, radius, Color.WHITE, false, 6.0, true)
