class_name AIBrain
extends Brain

# This fighter only attacks while fewer teammates than this are attacking
var max_attackers := 1

@export var state_machine: StateMachine

var target: SkirmishEntity

func get_intent(delta: float) -> Intent:
	return (state_machine.state as BrainState).get_intent(delta)

func ability_started(ability: Ability) -> void:
	entity.ability_cooldowns[ability] = entity.entity_config.cooldown_of(ability)

func draw_opener(target: SkirmishEntity) -> Ability:
	var abilities: Array[Ability] = []
	for ability in ready_abilities():
		if ability.roles.has(Ability.Role.OPENER) and ability.can_target(target):
			abilities.append(ability)
	return null if abilities.is_empty() else abilities.pick_random()

func ready_abilities() -> Array[Ability]:
	var abilities: Array[Ability] = []
	for ability in entity.entity_config.abilities:
		if ability != null and entity.ability_cooldowns.get(ability, 0.0) <= 0.0:
			abilities.append(ability)
	return abilities

## How far to stay from the target between attacks, and how fast to get there
func keep_distance(distance: float, deadzone: float, speed: float) -> void:
	for state in state_machine.get_children():
		if state is IdleBrainState:
			state.preferred_distance = distance
			state.deadzone = deadzone
			state.speed = speed

func nearest_opponent() -> SkirmishEntity:
	if not is_instance_valid(target) or target.is_dead or not target.is_active:
		target = _closest_opponent()
	return target

func pick_target(target_range: float) -> void:
	var in_range := opponents().filter(func(other): return entity.global_position.distance_to(other.global_position) <= target_range)
	target = in_range.pick_random() if not in_range.is_empty() else null

func teammates() -> Array[SkirmishEntity]:
	var found: Array[SkirmishEntity] = []
	for node in entity.get_parent().get_children():
		var other := node as SkirmishEntity
		if other == null or other == entity or other.is_dead or not other.is_active or other.entity_type != entity.entity_type \
				or other.is_helping:
			continue
		found.append(other)
	return found

func can_attack() -> bool:
	return teammates().filter(func(other): return (other.brain as AIBrain).is_attacking()).size() < max_attackers

# A fighter who is staggered, knocked down or has a broken guard gives up their turn
func is_attacking() -> bool:
	if entity.state_machine.state == entity.hurt_state or entity.state_machine.state == entity.ragdoll_state or entity.is_poise_broken():
		return false
	return state_machine.state is AttackBrainState or state_machine.state is FollowUpBrainState

func _closest_opponent() -> SkirmishEntity:
	var nearest: SkirmishEntity = null
	var nearest_dist := INF
	for other in opponents():
		var dist := entity.global_position.distance_squared_to(other.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = other
	return nearest
