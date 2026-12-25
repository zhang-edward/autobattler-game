class_name LightningAttack
extends BossAttack

## Lightning on marked spots: every other one on the player, the rest around them.

@export var strikes := 4
@export var interval := 0.4
@export var seconds := 0.9
@export var radius := 130.0
@export var spread := 380.0
@export var damage := 18

var _strikes_left := 0
var _next := 0.0

func _begin() -> void:
	_strikes_left = strikes
	e.rig.play_animation("male-rig/level_up")

func update(delta: float) -> bool:
	_next -= delta
	if _strikes_left > 0 and _next <= 0.0:
		_next = interval
		_strikes_left -= 1
		_mark_strike()
	for telegraph: Telegraph in _telegraphs.duplicate():
		telegraph.progress += delta / seconds
		if telegraph.progress >= 1.0:
			LightningBolt.spawn(telegraph.global_position)
			EffectManager.spawn_blast(telegraph.global_position, radius)
			_hit(telegraph, damage, Vector2.ZERO, false)
			_unmark(telegraph)
	return _strikes_left == 0 and _telegraphs.is_empty()

func _mark_strike() -> void:
	var target := _target()
	if target == null:
		return
	var at := target.global_position
	if (strikes - _strikes_left) % 2 == 0:
		at += Vector2(randf_range(-spread, spread), randf_range(-spread, spread) * IsometryUtils.DEPTH_SCALE)
	_mark(Telegraph.circle(e, at, radius))
