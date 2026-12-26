class_name MapNode
extends RefCounted

## One encounter or campfire on the run's map.

var floor_index: int
## Which row it's drawn on. The final node sits between rows.
var lane: float
var next: Array[MapNode] = []
## The EnemyTypes that come at once, for each wave
var waves: Array[Array] = []
var is_cleared := false
## Heals or removes a move, instead of being a fight
var is_campfire := false

func _init(floor_index_: int, lane_: float) -> void:
	floor_index = floor_index_
	lane = lane_

func is_elite() -> bool:
	return all_enemies().any(func(enemy: EnemyType) -> bool: return enemy.tier == EnemyType.Tier.ELITE)

func all_enemies() -> Array[EnemyType]:
	var all: Array[EnemyType] = []
	for wave in waves:
		all.append_array(wave)
	return all

## Each type once, with how many there are
static func count(enemies: Array) -> Dictionary[EnemyType, int]:
	var counts: Dictionary[EnemyType, int] = {}
	for enemy in enemies:
		counts[enemy] = counts.get(enemy, 0) + 1
	return counts
