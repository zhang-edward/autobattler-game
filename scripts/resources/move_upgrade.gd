class_name MoveUpgrade
extends Resource

## What a move gets from its one upgrade

## Added to every hit
@export var damage := 0
## Added to how long every hit's state lasts
@export var state_seconds := 0.0
@export var less_cooldown := 0.0

func apply(ability: Ability) -> void:
	for hit in ability.get_hits():
		hit.damage += damage
		hit.add_state_seconds(state_seconds)
	ability.chain_cooldown = maxf(ability.chain_cooldown - less_cooldown, 0.0)

## Each number it changes, before and after
func get_text(ability: Ability) -> String:
	var after := ability.upgraded()
	var lines: Array[String] = []
	if damage != 0:
		lines.append("%d → %d dmg" % [ability.get_hit().damage, after.get_hit().damage])
	if state_seconds > 0.0:
		lines.append("%s → %s" % [ability.get_hit().get_state_text(), AbilityCard.seconds(snappedf(after.get_hit().state_seconds(), 0.01))])
	if less_cooldown > 0.0:
		lines.append("%s → %s cooldown" % [AbilityCard.seconds(ability.chain_cooldown), AbilityCard.seconds(after.chain_cooldown)])
	return "\n".join(lines)
