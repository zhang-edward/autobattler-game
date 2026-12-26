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

## Whether landing `progress_` moves in a row is enough. A move can't charge
## itself, so the sequence has to be longer than `count`.
func is_charged(progress_: int, sequence_size: int) -> bool:
	return progress_ >= count and sequence_size > count

## How many moves before the one at `index` the wheel marks as charging it
func marked_moves(sequence: Array[Ability], index: int) -> int:
	var attacks := _attacks_before(sequence, index)
	return 0 if attacks.is_empty() else attacks[mini(count, attacks.size()) - 1]

## Whether the move at `index` is charged if every move before it lands. The
## sequence loops, and a move can't charge itself.
func is_charged_at(sequence: Array[Ability], index: int) -> bool:
	var attacks := _attacks_before(sequence, index)
	if attacks.size() < count:
		return false
	return attacks.slice(0, count).all(func(steps: int) -> bool: return sequence[index - steps].attack_type == attack_type)

# How many steps back from `index` each of the other moves is, nearest first.
# Moves that don't attack are left out, as they don't break a chain.
func _attacks_before(sequence: Array[Ability], index: int) -> Array[int]:
	var steps: Array[int] = []
	for i in range(1, sequence.size()):
		if sequence[index - i].attack_type != Ability.AttackType.NONE:
			steps.append(i)
	return steps

func get_description() -> String:
	return "%d %ss → %s" % [count, Ability.attack_type_name(attack_type).to_lower(), get_effect_text()]

func get_effect_text() -> String:
	return ""

## A BoostIcon style
func get_icon() -> String:
	return ""

func damage_scale() -> float:
	return 1.0

## Added to every hit
func extra_damage(_progress: int) -> int:
	return 0

## Every hit. `damage_before` is what the move had already dealt.
func on_hit(_user: SkirmishEntity, _target: SkirmishEntity, _damage: int, _damage_before: int) -> void:
	pass

## Once per use, on the first hit
func on_landed(_user: SkirmishEntity, _target: SkirmishEntity) -> void:
	pass
