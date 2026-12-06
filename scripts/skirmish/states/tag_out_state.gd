class_name TagOutState
extends SkirmishState

const RUN_TIME := 0.45
const RUN_DISTANCE := 100.0

var _t := 0.0
var _from := Vector2.ZERO
var _exit_x := 0.0

func enter(msg := {}) -> void:
	_t = 0.0
	_from = e.position
	var entry_side: float = msg.get("entry_side", -e.facing())
	_exit_x = _from.x + entry_side * RUN_DISTANCE
	# Don't run through a wall: stop at it (the hero fades out as they go).
	if e.skirmish != null:
		_exit_x = e.skirmish.clamp_to_arena(Vector2(_exit_x, _from.y)).x
	e.absolute_velocity = Vector2.ZERO
	e.z = 0.0
	e.z_velocity = 0.0
	e.rig.play_animation("male-rig/walk")
	e.rig_wrapper.scale.x = -1.0 if _exit_x < _from.x else 1.0

func physics_update(delta: float) -> void:
	_t += delta
	var k := clampf(_t / RUN_TIME, 0.0, 1.0)
	e.position = Vector2(lerpf(_from.x, _exit_x, k), _from.y)
	e.modulate.a = 1.0 - k
	if k >= 1.0:
		var bench := Skirmish.HERO_BENCH if e.entity_type == EntityConfig.EntityType.HERO else Skirmish.VILLAIN_BENCH
		e.position = bench
		e.set_active(false)

func exit() -> void:
	e.modulate.a = 1.0
