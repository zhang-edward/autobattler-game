class_name AIBrain
extends Brain

@export var state_machine: StateMachine
## Entered when a counter starts, so combo moves can follow it like an opener
@export var follow_up_state: BrainState

var target: SkirmishEntity

func get_intent(delta: float) -> Intent:
	return (state_machine.state as BrainState).get_intent(delta)

func draw_opener(target: SkirmishEntity) -> Ability:
	var abilities: Array[Ability] = []
	for ability in ready_abilities():
		if ability.roles.has(Ability.Role.OPENER) and ability.can_target(target) and ability.meets_condition(entity, target):
			abilities.append(ability)
	return null if abilities.is_empty() else abilities.pick_random()

func draw_counter(target: SkirmishEntity) -> Ability:
	var abilities: Array[Ability] = []
	for ability in ready_abilities():
		if not ability.roles.has(Ability.Role.COUNTER):
			continue
		if MagnetState.can_reach(entity, target, ability) or (target.is_airborne() and entity.counters_aerial() \
				and ability.meets_condition(entity, target) and absf(target.position.x - entity.position.x) <= ability.ability_range):
			abilities.append(ability)
	return null if abilities.is_empty() else abilities.pick_random()

func ready_abilities() -> Array[Ability]:
	var abilities: Array[Ability] = []
	for ability in entity.entity_config.abilities:
		if ability != null and entity.ability_cooldowns.get(ability, 0.0) <= 0.0:
			abilities.append(ability)
	return abilities

func nearest_opponent() -> SkirmishEntity:
	if not is_instance_valid(target) or target.is_dead or not target.is_active:
		target = _closest_opponent()
	return target

func pick_target(target_range: float) -> void:
	var in_range := opponents().filter(func(other): return entity.global_position.distance_to(other.global_position) <= target_range)
	target = in_range.pick_random() if not in_range.is_empty() else null

func opponents() -> Array[SkirmishEntity]:
	var found: Array[SkirmishEntity] = []
	for node in entity.get_parent().get_children():
		var other := node as SkirmishEntity
		if other == null or other == entity or other.is_dead or not other.is_active or other.entity_type == entity.entity_type:
			continue
		found.append(other)
	return found

func _closest_opponent() -> SkirmishEntity:
	var nearest: SkirmishEntity = null
	var nearest_dist := INF
	for other in opponents():
		var dist := entity.global_position.distance_squared_to(other.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = other
	return nearest
