class_name LifestealBonus
extends ComboBonus

## Share of the damage dealt that heals the user
@export var share := 0.5

func get_effect_text() -> String:
	return "%d%% lifesteal" % roundi(share * 100.0)

func get_icon() -> String:
	return "heal"

func on_hit(user: SkirmishEntity, _target: SkirmishEntity, damage: int, damage_before: int) -> void:
	# From the running total, so small hits don't lose out to rounding
	user.heal(floori((damage_before + damage) * share) - floori(damage_before * share))
