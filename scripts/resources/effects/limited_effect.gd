class_name LimitedEffect
extends AbilityEffect

## The move is spent after a number of uses.

@export var uses := 1

func get_uses_text() -> String:
	return "Limited %d" % uses

func uses_left(brain: ChainBrain, ability: Ability) -> int:
	return uses - brain.times_used.get(ability, 0)

func on_used(brain: ChainBrain, ability: Ability) -> void:
	_count_use(brain, ability)

func _count_use(brain: ChainBrain, ability: Ability) -> void:
	brain.times_used[ability] = brain.times_used.get(ability, 0) + 1
	if brain.times_used[ability] >= uses:
		brain.spend(ability)
