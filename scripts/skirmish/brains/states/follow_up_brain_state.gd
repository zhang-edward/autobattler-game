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

func _draw_follow_up(ability_state: AbilityState, target: SkirmishEntity) -> Ability:
	var candidates: Array[Ability] = []
	for ability in brain.ready_abilities():
		if not ability_state.can_cancel_into(ability) or not ability.can_target(target):
			continue
		if ability.can_use_from(brain.entity) and ability.in_reach(brain.entity, target):
			candidates.append(ability)
			continue
		if ability.user_state == Ability.UserState.GROUNDED and brain.entity.is_airborne():
			continue
		var offset := MagnetState.travel(brain.entity, target, ability)
		if ability.user_state == Ability.UserState.AERIAL and brain.entity.z + offset.z >= 0.0:
			continue
		if offset.length() <= MagnetState.max_travel(brain.entity):
			candidates.append(ability)
	return null if candidates.is_empty() else candidates.pick_random()
