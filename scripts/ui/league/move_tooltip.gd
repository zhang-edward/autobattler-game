class_name MoveTooltip
extends PanelContainer

## The hover card for a move (see MoveRow): its tag (if it has one) and
## name, what it does, its power and its cooldown. It has no panel of its
## own: Godot draws the theme's TooltipPanel around every tooltip.

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/move_tooltip.tscn"


static func create(info: MoveInfo) -> MoveTooltip:
	var tip := (load(SCENE) as PackedScene).instantiate() as MoveTooltip
	(tip.get_node("%Tag") as Pill).text = info.tag()
	(tip.get_node("%Tag") as Pill).color = info.tag_color()
	(tip.get_node("%Tag") as Pill).visible = info.tag() != ""
	(tip.get_node("%Name") as Label).text = info.display_name()
	(tip.get_node("%Description") as Label).text = info.description
	(tip.get_node("%Power") as Label).text = info.power
	(tip.get_node("%PowerRow") as Control).visible = info.power != ""
	(tip.get_node("%Cooldown") as Label).text = "%ds" % roundi(info.cooldown)
	(tip.get_node("%CooldownRow") as Control).visible = info.cooldown > 0.0
	return tip
