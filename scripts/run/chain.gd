class_name Chain
extends Resource

## Moves a fighter does in a row. After the last one, the chain is on cooldown.

@export var abilities: Array[Ability] = []
## Only in a fight
var cooldown_left := 0.0
## Added to every hit of its moves. Only in a fight.
var extra_damage := 0

## Every move's, added up
func cooldown() -> float:
	var total := 0.0
	for ability in abilities:
		total += ability.chain_cooldown
	return total

## Added to every hit of the move at `index` by the ones next to it
func neighbor_damage(index: int) -> int:
	var total := 0
	if index > 0:
		total += abilities[index - 1].neighbor_damage()
	if index < abilities.size() - 1:
		total += abilities[index + 1].neighbor_damage()
	return total
