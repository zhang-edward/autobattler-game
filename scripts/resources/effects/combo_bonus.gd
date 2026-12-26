class_name ComboBonus
extends AbilityEffect

## Only works if the moves landed right before it were all of one type.

@export var attack_type: Ability.AttackType
@export var count := 2

## How many of the last landed moves count toward it, up to `count`
func progress(landed: Array[Ability.AttackType]) -> int:
	var run := 0
	while run < mini(count, landed.size()) and landed[-1 - run] == attack_type:
		run += 1
	return run

## Whether landing `progress_` moves in a row is enough
func is_charged(progress_: int) -> bool:
	return progress_ >= count

## The moves that charge the one at `index` if they all land, nearest first.
## Moves that don't attack are skipped, as they don't break a combo.
func charging_moves(abilities: Array[Ability], index: int) -> Array[int]:
	var moves: Array[int] = []
	for i in range(index - 1, -1, -1):
		if abilities[i].attack_type == attack_type and moves.size() < count:
			moves.append(i)
		elif abilities[i].attack_type != Ability.AttackType.NONE:
			break
	return moves

func get_text() -> String:
	return "%d %ss → %s" % [count, Ability.attack_type_name(attack_type).to_lower(), get_effect_text()]

func get_effect_text() -> String:
	return ""

## A BoostIcon style
func get_icon() -> String:
	return ""

func is_active(brain: ChainBrain) -> bool:
	return is_charged(progress(brain.landed_types))

func burns() -> bool:
	return true
