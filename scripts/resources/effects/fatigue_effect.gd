class_name FatigueEffect
extends AbilityEffect

## Below 0, it takes fatigue away
@export var amount := 0

func get_pill_text() -> String:
	return "%+d Fatigue" % amount

func get_preview_text() -> String:
	return "%+d fatigue" % amount

func get_stats_text(stats: MoveStats) -> String:
	return "Fatigue recovered: %d in %d uses" % [stats.fatigue_recovered, stats.uses] if amount < 0 else ""

func on_over(user: SkirmishEntity) -> void:
	user.add_fatigue(amount)
