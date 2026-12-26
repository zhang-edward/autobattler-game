class_name NeighborDamageEffect
extends AbilityEffect

@export var damage := 4

func get_text() -> String:
	return "+%d damage per hit to the moves on both sides" % damage

func neighbor_damage() -> int:
	return damage
