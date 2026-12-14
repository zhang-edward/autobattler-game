class_name StatTooltip
extends PanelContainer

## The hover card for a stat (see StatTip): what it does in a fight, and
## what a value works out to now and after a level-up pick.

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/stat_tooltip.tscn"


## `value` and `next_value` are -1 to leave that row out.
static func create(stat: Hero.Stat, value := -1, next_value := -1) -> StatTooltip:
	var tip := (load(SCENE) as PackedScene).instantiate() as StatTooltip
	(tip.get_node("%Name") as Label).text = Hero.stat_name(stat)
	(tip.get_node("%Description") as Label).text = CombatStats.stat_description(stat)
	_fill_row(tip.get_node("%Now"), stat, value)
	_fill_row(tip.get_node("%Next"), stat, next_value)
	return tip


static func _fill_row(row: Control, stat: Hero.Stat, value: int) -> void:
	row.visible = value >= 0 and CombatStats.stat_effect(stat, value) != ""
	if not row.visible:
		return
	(row.get_node("Title") as Label).text = "At %d" % value
	(row.get_node("Effect") as Label).text = CombatStats.stat_effect(stat, value)
