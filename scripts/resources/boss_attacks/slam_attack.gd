class_name SlamAttack
extends BossAttack

## Hits the ground around itself. Can send out a shockwave to jump over.

@export var seconds := 1.0
@export var radius := 260.0
@export var damage := 25
@export var launch := Vector2(450.0, -400.0)
## 0: no shockwave
@export var wave_damage := 0
@export var slams := 1

var _left := 0.0
var _slams_left := 0
var _warning: Telegraph

func _begin() -> void:
	_slams_left = slams
	_wind_up()

func _wind_up() -> void:
	_left = seconds
	_warning = _mark(Telegraph.around(e, e.global_position.x, radius))
	if _target() != null:
		_face(_target().global_position.x)
	_play_windup(seconds)

func update(delta: float) -> bool:
	_left -= delta
	if _warning == null:
		return _left <= 0.0
	_warning.progress = 1.0 - _left / seconds
	if _left > 0.0:
		return false
	_hit(_warning, damage, launch, true)
	_unmark(_warning)
	_warning = null
	EffectManager.spawn_blast(e.global_position, radius)
	ScreenShake.shake_horizontal(20, 0.2, 14)
	_play_strike()
	if wave_damage > 0:
		Shockwave.spawn(e, wave_damage)
	_slams_left -= 1
	if _slams_left > 0:
		_wind_up()
	else:
		_left = 0.3
	return false
