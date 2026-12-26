class_name MapNodeButton
extends Button

const ICON_SIZES := {EnemyType.Tier.REGULAR: 48.0, EnemyType.Tier.ELITE: 60.0, EnemyType.Tier.BOSS: 92.0}
const CAMPFIRE := preload("res://assets/icons/campfire.svg")
const CAMPFIRE_SIZE := 84.0
const UNREACHABLE_ALPHA := 0.45

@export var style: StyleBoxFlat
@export var available_style: StyleBoxFlat
@export var cleared_style: StyleBoxFlat

var node: MapNode

@onready var _enemies: HBoxContainer = %Enemies

func configure(node_: MapNode, is_available: bool) -> void:
	node = node_
	disabled = not is_available
	var box := cleared_style if node.is_cleared else (available_style if is_available else style)
	for state in ["normal", "pressed", "disabled"]:
		add_theme_stylebox_override(state, box)
	# Only the enemies fade, or the paths would show through the box. The boss
	# never does, so the player can plan for it.
	_enemies.modulate.a = 1.0 if is_available or node.next.is_empty() else UNREACHABLE_ALPHA
	if node.is_campfire:
		var fire := TextureRect.new()
		fire.texture = CAMPFIRE
		fire.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fire.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fire.custom_minimum_size = Vector2.ONE * CAMPFIRE_SIZE
		fire.mouse_filter = MOUSE_FILTER_IGNORE
		_enemies.add_child(fire)
		tooltip_text = "+%d health, or remove a move" % Run.CAMPFIRE_HEAL
	var counts := MapNode.count(node.all_enemies())
	for type in counts:
		var column := VBoxContainer.new()
		column.mouse_filter = MOUSE_FILTER_IGNORE
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 2)
		var icon := EnemyIcon.create(type, ICON_SIZES[type.tier])
		icon.enable_tooltip()
		column.add_child(icon)
		_enemies.add_child(column)
		if type.tier != EnemyType.Tier.REGULAR:
			continue
		var count := UIStyle.label("×%d" % counts[type], 16, UIStyle.TEXT, 700)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(count)
