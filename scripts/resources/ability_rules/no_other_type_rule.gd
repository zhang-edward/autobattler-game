class_name NoOtherTypeRule
extends AbilityRule

@export var attack_type: Ability.AttackType

func is_met(sequence: Array[Ability], index: int) -> bool:
	for i in sequence.size():
		if i != index and sequence[i].attack_type == attack_type:
			return false
	return true

func get_description() -> String:
	return "No other %ss" % _name(attack_type)
