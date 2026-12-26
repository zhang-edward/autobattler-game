class_name MapNode
extends RefCounted

## One encounter or campfire on the run's map.

var floor_index: int
## Which row it's drawn on. The final node sits between rows.
var lane: float
var next: Array[MapNode] = []
## Null for a campfire
var enemy: EnemyType
var is_cleared := false
## Heals or removes a move, instead of being a fight
var is_campfire := false

func _init(floor_index_: int, lane_: float) -> void:
	floor_index = floor_index_
	lane = lane_

func is_elite() -> bool:
	return enemy != null and enemy.tier == EnemyType.Tier.ELITE
