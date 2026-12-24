class_name TypeEarlierRule
extends AbilityRule

@export var attack_type: Ability.AttackType
@export var count := 2

func is_met(sequence: Array[Ability], index: int) -> bool:
	return sequence.slice(0, index).filter(func(a: Ability) -> bool: return a.attack_type == attack_type).size() >= count

func get_description() -> String:
	return "%d %ss anywhere earlier" % [count, _name(attack_type)]
