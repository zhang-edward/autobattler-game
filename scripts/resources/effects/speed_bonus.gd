class_name SpeedBonus
extends ComboBonus

## Moves and attacks faster for a while.

@export var scale := 1.5
@export var seconds := 4.0

func get_effect_text() -> String:
	return "speed boost"

func get_icon() -> String:
	return "speed_boost"

func get_stats_text(stats: MoveStats) -> String:
	return "Speed boosts: %d" % stats.bonuses

func on_landed(user: SkirmishEntity, _ability: Ability) -> void:
	user.entity_config.add_boost("speed_boost", seconds, scale)
