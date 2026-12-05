class_name JumpState
extends SkirmishState

const JUMP_VELOCITY = 600
const AIR_SPEED := 250.0

@export var fall_state: FallState

func enter(_msg := {}) -> void:
	e.z_velocity = - JUMP_VELOCITY
	e.absolute_velocity = Vector2(e.facing() * AIR_SPEED, 0.0)
	e.rig.play_animation("male-rig/jump")

func physics_update(delta: float) -> void:
	var intent := e.brain.get_intent(delta)
	if intent != null and intent.facing != 0.0:
		e.rig_wrapper.scale.x = -1.0 if intent.facing < 0.0 else 1.0
	if _try_start_ability(intent):
		return

	if e.z_velocity >= 0:
		state_machine.transition_to(fall_state)
