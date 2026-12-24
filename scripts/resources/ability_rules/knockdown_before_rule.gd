class_name KnockdownBeforeRule
extends AbilityRule

func is_met(sequence: Array[Ability], index: int) -> bool:
	return sequence.size() > 1 and sequence[posmod(index - 1, sequence.size())].get_hit().knocks_down

func get_description() -> String:
	return "Right after a knockdown"
