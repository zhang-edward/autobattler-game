class_name DifferentTypesBeforeRule
extends AbilityRule

func is_met(sequence: Array[Ability], index: int) -> bool:
	return sequence.size() > 2 and _attack_type_at(sequence, index - 1) != _attack_type_at(sequence, index - 2)

func get_description() -> String:
	return "Right after 2 different types"
