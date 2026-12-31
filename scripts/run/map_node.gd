class_name MapNode
extends RefCounted

var floor_index: int
## Which row it's drawn on. The final node sits between rows.
var lane: float
var next: Array[MapNode] = []
## Null for a campfire or a random event
var enemy: EnemyType
var is_cleared := false
var is_campfire := false
var is_event := false

func _init(floor_index_: int, lane_: float) -> void:
	floor_index = floor_index_
	lane = lane_

func is_elite() -> bool:
	return enemy != null and enemy.tier == EnemyType.Tier.ELITE
