class_name MapArea
extends Control

signal node_chosen(node: MapNode)

const LINE_WIDTH := 5.0

@export var node_scene: PackedScene
## Off: it's only for looking at, but hovering an enemy still shows what it is
@export var can_choose := true

var _buttons: Dictionary[MapNode, MapNodeButton] = {}

func _ready() -> void:
	var run := Run.current()
	var available := run.next_nodes()
	for floor_nodes in run.map.floors:
		for node: MapNode in floor_nodes:
			var button := node_scene.instantiate() as MapNodeButton
			add_child(button)
			button.configure(node, available.has(node))
			button.disabled = button.disabled or not can_choose
			button.pressed.connect(node_chosen.emit.bind(node))
			_buttons[node] = button
	_layout()

# Resizing also redraws it
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	for node in _buttons:
		_buttons[node].position = _center(node) - _buttons[node].custom_minimum_size * 0.5

func _center(node: MapNode) -> Vector2:
	return Vector2((node.floor_index + 0.5) / Map.FLOORS, (node.lane + 0.5) / Map.LANES) * size

func _draw() -> void:
	var last := Run.current().last_cleared
	for node in _buttons:
		for following in node.next:
			var color := UIStyle.BORDER
			if node.is_cleared and following.is_cleared:
				color = UIStyle.WIN
			elif node == last:
				color = UIStyle.PLAYER
			draw_line(_center(node), _center(following), color, LINE_WIDTH, true)
