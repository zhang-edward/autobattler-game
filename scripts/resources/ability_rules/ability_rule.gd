class_name AbilityRule
extends Resource

## Where in the player's sequence a move can go. The sequence loops, so the
## last move is right before the first.

func is_met(_sequence: Array[Ability], _index: int) -> bool:
	return true

func get_description() -> String:
	return ""

func _attack_type_at(sequence: Array[Ability], index: int) -> Ability.AttackType:
	return sequence[posmod(index, sequence.size())].attack_type

func _name(attack_type: Ability.AttackType) -> String:
	return Ability.attack_type_name(attack_type).to_lower()

func _a(attack_type: Ability.AttackType) -> String:
	return ("an " if attack_type == Ability.AttackType.AERIAL else "a ") + _name(attack_type)
