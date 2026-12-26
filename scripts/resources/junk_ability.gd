class_name JunkAbility
extends Ability

## A move that hurts the player. Moves with limited uses turn into these.

@export var health_cost := 0

func get_description() -> String:
	return "Lose %d health" % health_cost if health_cost > 0 else "Does nothing"
