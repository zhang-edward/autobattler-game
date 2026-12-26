class_name FullFatigueDamageEffect
extends AbilityEffect

@export var damage := 45

func get_text() -> String:
	return "+%d damage while your fatigue is full" % damage

func is_active(brain: ChainBrain) -> bool:
	return brain.entity.is_fatigue_full()

func burns() -> bool:
	return true

func extra_damage(_brain: ChainBrain) -> int:
	return damage
