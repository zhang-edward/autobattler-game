class_name TypeBothSidesRule
extends AbilityRule

@export var attack_type: Ability.AttackType

func is_met(sequence: Array[Ability], index: int) -> bool:
	return sequence.size() > 2 and _attack_type_at(sequence, index - 1) == attack_type \
			and _attack_type_at(sequence, index + 1) == attack_type

func get_description() -> String:
	return "Between 2 %ss" % _name(attack_type)
