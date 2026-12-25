class_name BossAttackState
extends SkirmishState

## Runs a BossAttack. Hits still hurt the boss, but don't stop it.

var _attack: BossAttack

func enter(msg := {}) -> void:
	_attack = (msg["attack"] as BossAttack).duplicate()
	e.absolute_velocity = Vector2.ZERO
	e.is_committed = true
	e.is_interruptible = _attack.can_be_interrupted
	_attack.start(e)

func exit() -> void:
	_attack.stop()
	e.is_committed = false
	e.absolute_velocity = Vector2.ZERO

func physics_update(delta: float) -> void:
	if not _attack.update(delta):
		return
	e.is_committed = false
	if _attack.stun_seconds > 0.0:
		e.stagger(_attack.stun_seconds)
	# No stun, or it just broke out and can't be stunned
	if state_machine.state == self:
		state_machine.transition_to(e.move_state)
