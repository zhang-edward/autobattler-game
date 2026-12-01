class_name Rage
extends Status

const DAMAGE_DEALT_PER_STACK := 0.05

func _init() -> void:
	status_name = "Rage"
	color = Color(0.9, 0.12, 0.12)
	icon = preload("res://sprites/statuses/rage.png")
	side = StatusType.BUFF
	bench_rule = BenchRule.CLEARED

func damage_dealt_bonus() -> float:
	return stacks * DAMAGE_DEALT_PER_STACK

func on_hit_taken(_entity: SkirmishEntity) -> void:
	stacks += 1

func get_description() -> String:
	return "%s: Deal %d%% more damage per stack. Gain 1 per hit taken. Removed on tag-out." % [status_name, roundi(DAMAGE_DEALT_PER_STACK * 100.0)]
