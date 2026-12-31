class_name AbilityEffect
extends Resource

## Something extra a move does. Each kind overrides only what it needs.
## Copies of a move share their effects, so what changes during a fight is kept in ChainBrain.

func get_text() -> String:
	return ""

func get_uses_text() -> String:
	return ""

func get_pill_text() -> String:
	return ""

## For an enemy's move that doesn't attack
func get_preview_text() -> String:
	return ""

## What it did in a fight
func get_stats_text(_stats: MoveStats) -> String:
	return ""

## Whether it does anything if the move is used now
func is_active(_brain: ChainBrain) -> bool:
	return true

## Whether the move burns while it's active
func burns() -> bool:
	return false

## Added to every hit of the move
func extra_damage(_brain: ChainBrain) -> int:
	return 0

func damage_scale(_brain: ChainBrain) -> float:
	return 1.0

## Added to every hit of the chain for the rest of the fight, each time the move is used
func chain_damage() -> int:
	return 0

## Added to every hit of the moves next to it
func neighbor_damage() -> int:
	return 0

## -1: no limit
func uses_left(_brain: ChainBrain, _ability: Ability) -> int:
	return -1

func on_used(_brain: ChainBrain, _ability: Ability) -> void:
	pass

## Once per use, on the first hit. Not for projectiles, which hit after the move is over.
func on_landed(_user: SkirmishEntity, _ability: Ability) -> void:
	pass

## When the move's attack is over
func on_over(_user: SkirmishEntity) -> void:
	pass

## Returns whether the fighter gets up at once
func on_exhausted(_brain: ChainBrain, _ability: Ability) -> bool:
	return false

## When the move it's on is upgraded. This effect is only that move's by then.
func on_upgraded() -> void:
	pass
