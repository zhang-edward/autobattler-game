class_name EnemyIcon
extends TextureRect

## The same monster for every enemy, in its type's colour. Elites have more
## horns and bosses a crown.

const MONSTERS := {
	EnemyType.Tier.REGULAR: preload("res://assets/icons/monster.svg"),
	EnemyType.Tier.ELITE: preload("res://assets/icons/monster_elite.svg"),
	EnemyType.Tier.BOSS: preload("res://assets/icons/monster_boss.svg"),
}
const TIER_NAMES := {EnemyType.Tier.ELITE: "Elite", EnemyType.Tier.BOSS: "Boss"}

var type: EnemyType

## Hovering the icon shows the enemy's name and what's special about it.
func enable_tooltip() -> void:
	# Passes clicks on to the map node
	mouse_filter = MOUSE_FILTER_PASS
	tooltip_text = type.enemy_name

func _make_custom_tooltip(_for_text: String) -> Object:
	var rows := VBoxContainer.new()
	var title := UIStyle.hbox(10)
	title.add_child(UIStyle.label(type.enemy_name, 20, UIStyle.TEXT, 700))
	if type.tier != EnemyType.Tier.REGULAR:
		title.add_child(UIStyle.label(TIER_NAMES[type.tier], 20, UIStyle.MUTED))
	rows.add_child(title)
	if type.get_trait_text() != "":
		rows.add_child(UIStyle.label(type.get_trait_text(), 16, UIStyle.GOLD))
	if type.tier == EnemyType.Tier.ELITE:
		rows.add_child(UIStyle.label("Win for +%d health" % Run.ELITE_HEAL, 16, UIStyle.WIN))
	return rows

static func create(type_: EnemyType, icon_size: float) -> EnemyIcon:
	var icon := EnemyIcon.new()
	icon.type = type_
	icon.texture = MONSTERS[type_.tier]
	icon.expand_mode = EXPAND_IGNORE_SIZE
	icon.stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * icon_size
	icon.modulate = type_.tint
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	return icon
