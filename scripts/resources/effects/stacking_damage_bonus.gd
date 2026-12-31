class_name StackingDamageBonus
extends ComboBonus

@export var damage_per_move := 8

func is_charged(progress_: int) -> bool:
	return progress_ > 0

func extra_damage(brain: ChainBrain) -> int:
	return damage_after(brain.landed_types)

func damage_after(landed: Array[int]) -> int:
	return damage_per_move * progress(landed)

func get_text() -> String:
	return "+%d damage per %s move in a row before it" % [damage_per_move, Ability.types_name(type).to_lower()]

func get_icon() -> String:
	return "damage_boost"
