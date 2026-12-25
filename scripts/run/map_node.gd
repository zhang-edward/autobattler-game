class_name MapNode
extends RefCounted

## One encounter on the run's map.

var floor_index: int
## Which row it's drawn on. The final node sits between rows.
var lane: float
var next: Array[MapNode] = []
var enemies: Array[EnemyType] = []
var is_cleared := false

func _init(floor_index_: int, lane_: float) -> void:
	floor_index = floor_index_
	lane = lane_

## Each type once, with how many there are
func enemy_counts() -> Dictionary[EnemyType, int]:
	var counts: Dictionary[EnemyType, int] = {}
	for enemy in enemies:
		counts[enemy] = counts.get(enemy, 0) + 1
	return counts
