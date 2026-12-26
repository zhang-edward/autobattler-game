class_name Chain
extends Resource

## Moves a fighter does in a row. After the last one, the chain is on cooldown.

@export var abilities: Array[Ability] = []
## Only in a fight
var cooldown_left := 0.0
## Added to every hit of its moves. Only in a fight.
var extra_damage := 0

## The slowest move's
func cooldown() -> float:
	var slowest := 0.0
	for ability in abilities:
		slowest = maxf(slowest, ability.cooldown)
	return slowest
