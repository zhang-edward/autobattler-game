class_name TypeAfterRule
extends AbilityRule

@export var attack_type: Ability.AttackType

func is_met(sequence: Array[Ability], index: int) -> bool:
	return sequence.size() > 1 and _attack_type_at(sequence, index + 1) == attack_type

func get_description() -> String:
	return "Right before %s" % _a(attack_type)
