class_name FollowUpBrainState
extends BrainState

@export var attack_state: BrainState
@export var idle_state: BrainState

func get_intent(_delta: float) -> Intent:
	var target := brain.nearest_opponent()
	if target == null:
		return null

	var to_target := target.global_position - brain.entity.global_position
	var facing := _facing(to_target)
	var ability_state := brain.entity.state_machine.state as AbilityState
	if ability_state != null and _target_is_hittable(target):
		var follow_up := _draw_follow_up(ability_state, target)
		if follow_up == null:
			return null
		var intent := _action(follow_up, facing)
		intent.target = target
		return intent

	if _target_is_open(target):
		state_machine.transition_to(attack_state, {"ability": brain.draw_opener(target)})
	else:
		state_machine.transition_to(idle_state)
	return _movement(Vector2.ZERO, facing)

# Combo moves first. Finishers only once no combo move can follow.
func _draw_follow_up(ability_state: AbilityState, target: SkirmishEntity) -> Ability:
	var combos: Array[Ability] = []
	var finishers: Array[Ability] = []
	for ability in brain.ready_abilities():
		if not ability_state.can_cancel_into(ability) or not MagnetState.can_reach(brain.entity, target, ability):
			continue
		if ability.roles.has(Ability.Role.COMBO):
			combos.append(ability)
		else:
			finishers.append(ability)
	var candidates := combos if not combos.is_empty() else finishers
	return null if candidates.is_empty() else candidates.pick_random()
