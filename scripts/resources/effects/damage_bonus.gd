class_name DamageBonus
extends ComboBonus

@export var scale := 2.0

func get_effect_text() -> String:
	return "%s× damage" % String.num(scale).trim_suffix(".0")

func get_icon() -> String:
	return "damage_boost"

func damage_scale(_brain: ChainBrain) -> float:
	return scale
