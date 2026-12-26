class_name SpentDamageEffect
extends AbilityEffect

func get_text() -> String:
	return "Doubles its damage for each move you've spent"

func is_active(brain: ChainBrain) -> bool:
	return brain.spent > 0

func burns() -> bool:
	return true

func damage_scale(brain: ChainBrain) -> float:
	return pow(2.0, brain.spent)
