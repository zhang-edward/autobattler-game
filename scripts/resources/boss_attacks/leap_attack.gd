class_name LeapAttack
extends BossAttack

## Jumps onto where the player was.

@export var seconds := 0.9
@export var radius := 200.0
@export var damage := 24
@export var leaps := 1

var _left := 0.0
var _leaps_left := 0
var _warning: Telegraph

func _begin() -> void:
	_leaps_left = leaps
	_leap()

func _leap() -> void:
	var target := _target()
	var to := target.global_position if target != null else e.global_position
	var offset := to - e.global_position
	_left = seconds
	_warning = _mark(Telegraph.circle(e, to, radius))
	_face(to.x)
	e.absolute_velocity = Vector2(offset.x, offset.y / IsometryUtils.DEPTH_SCALE) / seconds
	e.z_velocity = -0.5 * SkirmishEntity.GRAVITY * seconds
	e.rig.play_animation("male-rig/jump")

func update(delta: float) -> bool:
	_left -= delta
	_warning.progress = 1.0 - maxf(_left, 0.0) / seconds
	if _left > 0.0:
		return false
	e.absolute_velocity = Vector2.ZERO
	e.z = 0.0
	e.z_velocity = 0.0
	_hit(_warning, damage, Vector2(400.0, -400.0), true)
	EffectManager.spawn_blast(_warning.global_position, radius)
	ScreenShake.shake_horizontal(16, 0.15, 14)
	_unmark(_warning)
	_leaps_left -= 1
	if _leaps_left == 0:
		return true
	_leap()
	return false
