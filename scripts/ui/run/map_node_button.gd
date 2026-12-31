class_name MapNodeButton
extends Button

const ICON_SIZES := {EnemyType.Tier.REGULAR: 48.0, EnemyType.Tier.ELITE: 60.0, EnemyType.Tier.BOSS: 92.0}
const CAMPFIRE := preload("res://assets/icons/campfire.svg")
const CAMPFIRE_SIZE := 84.0
const EVENT_FONT_SIZE := 52
const UNREACHABLE_ALPHA := 0.45

@export var style: StyleBoxFlat
@export var available_style: StyleBoxFlat
@export var cleared_style: StyleBoxFlat

var node: MapNode

@onready var _content: HBoxContainer = %Content

func configure(node_: MapNode, is_available: bool) -> void:
	node = node_
	disabled = not is_available
	var box := cleared_style if node.is_cleared else (available_style if is_available else style)
	for state in ["normal", "pressed", "disabled"]:
		add_theme_stylebox_override(state, box)
	# Only the icon fades, or the paths would show through the box. The boss
	# never does, so the player can plan for it.
	_content.modulate.a = 1.0 if is_available or node.next.is_empty() else UNREACHABLE_ALPHA
	if node.is_campfire:
		var fire := TextureRect.new()
		fire.texture = CAMPFIRE
		fire.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fire.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fire.custom_minimum_size = Vector2.ONE * CAMPFIRE_SIZE
		fire.mouse_filter = MOUSE_FILTER_IGNORE
		_content.add_child(fire)
		tooltip_text = "+%d health, or upgrade a move" % Run.CAMPFIRE_HEAL
		return
	if node.is_event:
		_content.add_child(UIStyle.label("?", EVENT_FONT_SIZE, UIStyle.GOLD, 700))
		tooltip_text = "Random event"
		return
	var icon := EnemyIcon.create(node.enemy, ICON_SIZES[node.enemy.tier])
	icon.enable_tooltip()
	_content.add_child(icon)
