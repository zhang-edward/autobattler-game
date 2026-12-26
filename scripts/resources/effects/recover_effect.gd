class_name RecoverEffect
extends LimitedEffect

## Only recoveries count as uses, not attacks.

func get_text() -> String:
	return "When you're exhausted, you get up at once"

func get_stats_text(stats: MoveStats) -> String:
	return "Recoveries: %d" % stats.recoveries

func on_used(_brain: ChainBrain, _ability: Ability) -> void:
	pass

func on_exhausted(brain: ChainBrain, ability: Ability) -> bool:
	_count_use(brain, ability)
	return true
