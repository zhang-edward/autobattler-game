class_name BreatherState
extends AbilityState

func enter(_msg := {}) -> void:
	hit_connected = false
	phase = Phase.RECOVERY
	phase_timer = ability.recovery.duration / e.entity_config.speed_multiplier()
	e.absolute_velocity = Vector2.ZERO
	e.rig.play_animation(ability.anim)
	e.add_fatigue(ability.fatigue)

func physics_update(delta: float) -> void:
	phase_timer -= delta
	if phase_timer <= 0.0:
		_end_move()

# Never hits, but doesn't count as a miss
func exit() -> void:
	pass
