class_name NextDamageEffect
extends AbilityEffect

@export var damage := 4

func get_text() -> String:
	return "+%d damage per hit to the next move" % damage

func next_damage() -> int:
	return damage
