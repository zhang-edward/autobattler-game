class_name ChargeAttack
extends BossAttack

## Runs across the screen along the player's row.

const HALF_HEIGHT := 70.0
const REACH := 110.0
# How high a jump has to be to clear it
const CLEAR_HEIGHT := 150.0
const WALL_MARGIN := 130.0

@export var seconds := 0.9
@export var speed := 1700.0
@export var damage := 28
@export var charges := 1

var _left := 0.0
var _charges_left := 0
var _to_x := 0.0
var _from_y := 0.0
var _warning: Telegraph
var _hit_targets: Array[SkirmishEntity] = []

func _begin() -> void:
	_charges_left = charges
	_wind_up()

func _wind_up() -> void:
	var target := _target()
	var at := target.global_position if target != null else e.global_position
	_left = seconds
	_from_y = e.global_position.y
	_face(at.x)
	_to_x = e.get_viewport_rect().size.x - WALL_MARGIN if e.facing() > 0.0 else WALL_MARGIN
	_warning = _mark(Telegraph.lane(e, Vector2(e.global_position.x, at.y), _to_x, HALF_HEIGHT))
	_hit_targets.clear()
	e.rig.play_animation("male-rig/run")

func update(delta: float) -> bool:
	if _left > 0.0:
		_left -= delta
		_warning.progress = 1.0 - maxf(_left, 0.0) / seconds
		# Lines up with the lane first
		e.global_position.y = lerpf(_from_y, _warning.global_position.y, minf(_warning.progress * 2.0, 1.0))
		if _left <= 0.0:
			_unmark(_warning)
			e.rig.play_animation("male-rig/dash_forward")
			EffectManager.spawn_dash_dust(e.global_position, e.facing())
		return false
	e.absolute_velocity = Vector2(e.facing() * speed, 0.0)
	for target in e.brain.opponents():
		var offset := target.global_position - e.global_position
		if not _hit_targets.has(target) and absf(offset.x) <= REACH and absf(offset.y) <= HALF_HEIGHT and target.z > -CLEAR_HEIGHT:
			_hit_targets.append(target)
			target.take_hit(HitConfig.create(damage, Vector2(600.0, -450.0), true), e)
	if (_to_x - e.global_position.x) * e.facing() > 0.0:
		return false
	e.absolute_velocity = Vector2.ZERO
	ScreenShake.shake_horizontal(20, 0.2, 14)
	_charges_left -= 1
	if _charges_left == 0:
		return true
	_wind_up()
	return false
