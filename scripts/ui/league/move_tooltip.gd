class_name MoveTooltip
extends PanelContainer

## The hover card for a move (see MoveRow): its tag and name, what it does,
## and its power.

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/move_tooltip.tscn"


static func create(info: MoveInfo) -> MoveTooltip:
	var tip := (load(SCENE) as PackedScene).instantiate() as MoveTooltip
	(tip.get_node("%Tag") as Pill).text = MoveInfo.tag(info.kind)
	(tip.get_node("%Tag") as Pill).color = MoveInfo.color(info.kind)
	(tip.get_node("%Name") as Label).text = info.move_name
	(tip.get_node("%Description") as Label).text = info.description
	(tip.get_node("%Power") as Label).text = info.power
	(tip.get_node("%PowerRow") as Control).visible = info.power != ""
	return tip
