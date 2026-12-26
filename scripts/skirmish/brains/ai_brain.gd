class_name AIBrain
extends Brain

## Fights in the league (see Skirmish). Enemies in a run use EnemyBrain.

@export var state_machine: StateMachine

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
