class_name StatCompareRow
extends StatTip

## One stat on the match preview: the player's lead's value left in orange,
## the opponent's right in blue, the lower of the two dimmed and the higher
## bold. Hovering explains the stat (StatTip).

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/match_preview/stat_compare_row.tscn"


static func create(stat_: Hero.Stat, mine: int, theirs: int) -> StatCompareRow:
	var row := (load(SCENE) as PackedScene).instantiate() as StatCompareRow
	row.setup(stat_)
	(row.get_node("%StatName") as Label).text = Hero.stat_name(stat_)
	_show(row.get_node("%Mine"), mine, theirs, UIStyle.PLAYER)
	_show(row.get_node("%Theirs"), theirs, mine, UIStyle.OPPONENT)
	return row


static func _show(label: Label, value: int, other: int, color: Color) -> void:
	label.text = str(value)
	label.add_theme_color_override("font_color", color if value >= other else color.darkened(0.35))
	label.theme_type_variation = &"BoldLabel" if value > other else &""
