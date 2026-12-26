class_name JunkState
extends AbilityState

var junk_ability: JunkAbility

func init(ability_: Ability) -> void:
	super.init(ability_)
	junk_ability = ability as JunkAbility

func enter(_msg := {}) -> void:
	hit_connected = false
	phase = Phase.RECOVERY
	phase_timer = junk_ability.recovery.duration
	e.absolute_velocity = Vector2.ZERO
	e.rig.play_animation(junk_ability.anim)
	if junk_ability.health_cost > 0:
		e.lose_health(junk_ability.health_cost)
		e.damage_taken.emit(junk_ability.health_cost)

func physics_update(delta: float) -> void:
	if e.is_dead:
		state_machine.transition_to(e.death_state)
		return
	phase_timer -= delta
	if phase_timer <= 0.0:
		_end_move()

# Never hits, but doesn't count as a miss
func exit() -> void:
	pass
