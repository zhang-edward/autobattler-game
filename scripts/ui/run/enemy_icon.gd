class_name EnemyIcon
extends TextureRect

## The same monster for every enemy, in its type's colour.

const MONSTER := preload("res://assets/icons/monster.svg")

var type: EnemyType

## Hovering the icon shows the enemy's name and what's special about it.
func enable_tooltip() -> void:
	# Passes clicks on to the map node
	mouse_filter = MOUSE_FILTER_PASS
	tooltip_text = type.enemy_name

func _make_custom_tooltip(_for_text: String) -> Object:
	var rows := VBoxContainer.new()
	rows.add_child(UIStyle.label(type.enemy_name, 20, UIStyle.TEXT, 700))
	if type.trait_text != "":
		rows.add_child(UIStyle.label(type.trait_text, 16, UIStyle.GOLD))
	return rows

static func create(type_: EnemyType, icon_size: float) -> EnemyIcon:
	var icon := EnemyIcon.new()
	icon.type = type_
	icon.texture = MONSTER
	icon.expand_mode = EXPAND_IGNORE_SIZE
	icon.stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * icon_size
	icon.modulate = type_.tint
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon
