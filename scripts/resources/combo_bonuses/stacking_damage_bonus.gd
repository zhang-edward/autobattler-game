class_name StackingDamageBonus
extends ComboBonus

## More damage for every move in a row that charged it, starting from one.

@export var damage_per_move := 8

func is_charged(progress_: int, _sequence_size: int) -> bool:
	return progress_ > 0

func is_charged_at(sequence: Array[Ability], index: int) -> bool:
	return _run_before(sequence, index) > 0

func marked_moves(sequence: Array[Ability], index: int) -> int:
	var attacks := _attacks_before(sequence, index)
	return 0 if attacks.is_empty() else attacks[maxi(_run_before(sequence, index) - 1, 0)]

func _run_before(sequence: Array[Ability], index: int) -> int:
	var attacks := _attacks_before(sequence, index)
	var run := 0
	while run < mini(count, attacks.size()) and sequence[index - attacks[run]].attack_type == attack_type:
		run += 1
	return run

func extra_damage(progress_: int) -> int:
	return damage_per_move * progress_

func get_description() -> String:
	return "+%d damage per %s in a row before it" % [damage_per_move, Ability.attack_type_name(attack_type).to_lower()]

func get_icon() -> String:
	return "damage_boost"
