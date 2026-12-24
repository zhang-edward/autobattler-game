class_name NotAfterTypeRule
extends AbilityRule

@export var attack_type: Ability.AttackType

func is_met(sequence: Array[Ability], index: int) -> bool:
	return _attack_type_at(sequence, index - 1) != attack_type

func get_description() -> String:
	return "Not right after %s" % _a(attack_type)
