class_name Chain
extends Resource

@export var abilities: Array[Ability] = []
## Only in a fight
var cooldown_left := 0.0
## Added to every hit of its moves. Only in a fight.
var extra_damage := 0

func cooldown() -> float:
	var total := 0.0
	for ability in abilities:
		total += ability.chain_cooldown
	return total

## What the move right before it adds to its hits
func damage_from_previous(index: int) -> int:
	return abilities[index - 1].next_damage() if index > 0 else 0
