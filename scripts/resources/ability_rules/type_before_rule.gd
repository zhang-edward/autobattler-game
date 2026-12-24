class_name TypeBeforeRule
extends AbilityRule

@export var attack_type: Ability.AttackType
@export var count := 1

func is_met(sequence: Array[Ability], index: int) -> bool:
	if sequence.size() <= count:
		return false
	for i in range(1, count + 1):
		if _attack_type_at(sequence, index - i) != attack_type:
			return false
	return true

func get_description() -> String:
	return "Right after %s" % (_a(attack_type) if count == 1 else "%d %ss" % [count, _name(attack_type)])
