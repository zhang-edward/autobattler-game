class_name BlockState
extends SkirmishState

# TUNE
const BLOCK_SECONDS := 0.4
const COOLDOWN := 1.0

var block_timer := 0.0

func enter(_msg := {}) -> void:
	block_timer = BLOCK_SECONDS
	e.block_cooldown = COOLDOWN
	e.absolute_velocity = Vector2.ZERO
	e.rig.anim_player.play_section_with_markers("male-rig/block", "active")

func take_hit(dir: Vector2, pushback: float) -> void:
	if dir.x != 0.0:
		e.rig_wrapper.scale.x = - dir.x
	e.absolute_velocity = dir * pushback

func physics_update(delta: float) -> void:
	# Block pushback friction
	e.absolute_velocity *= 0.9

	block_timer -= delta
	if block_timer <= 0.0:
		state_machine.transition_to(e.move_state)
