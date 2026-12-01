class_name Fragile
extends Status

const MAX_BLOCK_PER_STACK := -5.0

func _init() -> void:
	status_name = "Fragile"
	color = Color(0.55, 0.75, 1)
	icon = preload("res://sprites/statuses/fragile.png")

func max_block_bonus() -> float:
	return stacks * MAX_BLOCK_PER_STACK

func get_description() -> String:
	return "%s: Lose %d max block per stack." % [status_name, roundi(-MAX_BLOCK_PER_STACK)]
