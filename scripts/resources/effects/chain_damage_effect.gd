class_name ChainDamageEffect
extends AbilityEffect

@export var damage := 1

func get_text() -> String:
	return "+%d damage to every move in the chain, each time it's used" % damage

func get_preview_text() -> String:
	return "chain +%d dmg" % damage

func get_stats_text(stats: MoveStats) -> String:
	return "Chain damage: +%d" % (damage * stats.uses)

func chain_damage() -> int:
	return damage
