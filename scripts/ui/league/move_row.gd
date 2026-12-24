class_name MoveRow
extends PanelContainer

## One move in a moveset list (prefabs/ui/league/move_row.tscn): the name
## with a muted line under it (MoveInfo.subline) and an ⓘ. The super, the
## reactions and the assist attack also get a coloured tag. Hovering shows the move's description and
## power (MoveTooltip). Supers get a gold row, and the match preview's big
## gold super box (super_move_card.tscn) uses this script too.

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/move_row.tscn"
## Loaded on use: the scene uses this script, so a preload would be circular.
const SUPER_CARD_SCENE := "res://prefabs/ui/league/super_move_card.tscn"

var info: MoveInfo


## `show_power` puts the move's power on the right (the match preview), in
## place of the ⓘ.
static func create(info_: MoveInfo, compact := false, show_power := false) -> MoveRow:
	var row := (load(SCENE) as PackedScene).instantiate() as MoveRow
	row.info = info_
	var is_super := info_.kind == MoveInfo.Kind.SUPER
	row.theme_type_variation = ("MoveRowSuper" if is_super else "MoveRowPanel") + ("Compact" if compact else "")
	# Needs some tooltip text for the custom tooltip to show.
	row.tooltip_text = info_.move_name
	var tag := row.get_node("%Tag") as Pill
	tag.text = info_.tag()
	tag.color = info_.tag_color()
	tag.visible = info_.tag() != ""
	var name_label := row.get_node("%Name") as Label
	name_label.text = info_.display_name()
	var subline := row.get_node("%Subline") as Label
	subline.text = info_.subline
	subline.visible = info_.subline != ""
	if compact:
		name_label.add_theme_font_size_override("font_size", 15)
		subline.add_theme_font_size_override("font_size", 12)
	var power := row.get_node("%Power") as Label
	power.text = info_.short_power()
	power.visible = show_power
	(row.get_node("%Info") as Control).visible = not show_power
	return row


## The big gold super box at the top of a match preview lead card.
static func create_super_card(info_: MoveInfo) -> MoveRow:
	var card := (load(SUPER_CARD_SCENE) as PackedScene).instantiate() as MoveRow
	card.info = info_
	card.tooltip_text = info_.move_name
	(card.get_node("%Name") as Label).text = info_.display_name()
	(card.get_node("%Power") as Label).text = info_.short_power()
	return card


func _make_custom_tooltip(_for_text: String) -> Object:
	return MoveTooltip.create(info)
