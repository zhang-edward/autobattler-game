class_name Momentum
extends Status

const DAMAGE_DEALT_PER_STACK := 0.05

func _init() -> void:
	status_name = "Momentum"
	color = Color(0.3, 1, 0.85)
	icon = preload("res://sprites/statuses/momentum.png")
	side = StatusType.BUFF
	bench_rule = BenchRule.CLEARED

func damage_dealt_bonus() -> float:
	return stacks * DAMAGE_DEALT_PER_STACK

func on_hit_landed(_entity: SkirmishEntity) -> void:
	stacks += 1

func on_hit_taken(_entity: SkirmishEntity) -> void:
	stacks = 0

func get_description() -> String:
	return "%s: Deal %d%% more damage per stack. Gain 1 per hit landed. Removed when hit. Removed on tag-out." % [status_name, roundi(DAMAGE_DEALT_PER_STACK * 100.0)]
