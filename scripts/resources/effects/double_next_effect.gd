class_name DoubleNextEffect
extends AbilityEffect

func get_text() -> String:
	return "Next attack's first hit lands twice"

func get_stats_text(stats: MoveStats) -> String:
	return "Attacks doubled: %d" % stats.doubled

func on_landed(user: SkirmishEntity, ability: Ability) -> void:
	user.brain.double_next(ability)
