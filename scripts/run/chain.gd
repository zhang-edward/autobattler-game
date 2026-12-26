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

func neighbor_damage(index: int) -> int:
	var total := 0
	if index > 0:
		total += abilities[index - 1].neighbor_damage()
	if index < abilities.size() - 1:
		total += abilities[index + 1].neighbor_damage()
	return total
