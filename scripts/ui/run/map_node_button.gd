class_name MapNodeButton
extends Button

const ICON_SIZE := 48.0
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
	# Only the enemies fade, or the paths would show through the box
	_enemies.modulate.a = 1.0 if is_available else UNREACHABLE_ALPHA
	var counts := node.enemy_counts()
	for type in counts:
		var column := VBoxContainer.new()
		column.mouse_filter = MOUSE_FILTER_IGNORE
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 2)
		var icon := EnemyIcon.create(type, ICON_SIZE)
		icon.enable_tooltip()
		column.add_child(icon)
		var count := UIStyle.label("×%d" % counts[type], 16, UIStyle.TEXT, 700)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(count)
		_enemies.add_child(column)
