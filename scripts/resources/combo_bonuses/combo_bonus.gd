class_name ComboBonus
extends Resource

## Something extra a move does when the moves landed right before it were all
## of one type. A move that isn't charged works as normal.
## Projectile moves only get damage_scale, since they hit after the move is over.

@export var attack_type: Ability.AttackType
@export var count := 2

## How many of the last landed moves count toward it, up to `count`
func progress(landed: Array[Ability.AttackType]) -> int:
	var run := 0
	while run < mini(count, landed.size()) and landed[-1 - run] == attack_type:
		run += 1
	return run

## Whether the move at `index` is charged if every move before it lands. The
## sequence loops, and a move can't charge itself.
func is_charged_at(sequence: Array[Ability], index: int) -> bool:
	if sequence.size() <= count:
		return false
	for i in range(1, count + 1):
		if sequence[posmod(index - i, sequence.size())].attack_type != attack_type:
			return false
	return true

func get_description() -> String:
	return "%d %ss → %s" % [count, Ability.attack_type_name(attack_type).to_lower(), get_effect_text()]

func get_effect_text() -> String:
	return ""

## A BoostIcon style
func get_icon() -> String:
	return ""

func damage_scale() -> float:
	return 1.0

## Every hit. `damage_before` is what the move had already dealt.
func on_hit(_user: SkirmishEntity, _target: SkirmishEntity, _damage: int, _damage_before: int) -> void:
	pass

## Once per use, on the first hit
func on_landed(_user: SkirmishEntity, _target: SkirmishEntity) -> void:
	pass
