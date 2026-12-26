class_name Chain
extends RefCounted

## Moves the hero does in a row. After the last one, the chain is on cooldown.

var abilities: Array[Ability] = []
## Only in a fight
var cooldown_left := 0.0

## The slowest move's
func cooldown() -> float:
	var slowest := 0.0
	for ability in abilities:
		slowest = maxf(slowest, ability.cooldown)
	return slowest
