class_name ExhaustedState
extends SkirmishState

@export var move_state: MoveState

## Speed kept per tick, like HurtState's.
const HURT_FRICTION := 0.9
const TINT := Color(0.55, 0.6, 0.8)

func enter(_msg := {}) -> void:
	e.rig.modulate = e.base_tint() * TINT
	e.absolute_velocity = Vector2.ZERO
	e.z = 0.0
	e.z_velocity = 0.0
	e.rig.play_animation("male-rig/downed")

## A hit while they're down: they flinch where they lie instead of getting
## up into hitstun.
func take_hit() -> void:
	e.absolute_velocity = Vector2.ZERO
	e.hit_shake = SkirmishEntity.HitShake.HORIZONTAL
	e.rig.play_animation("male-rig/downed")
	e.rig.anim_player.seek(e.rig.anim_player.current_animation_length, true)

func exit() -> void:
	e.rig.modulate = e.base_tint()

func physics_update(_delta: float) -> void:
	# A pull (Web Line, Web Pull) drags them a little way, then they stop,
	# as in hitstun.
	e.absolute_velocity *= HURT_FRICTION
	if e.exhausted_time_left <= 0.0:
		state_machine.transition_to(move_state)
