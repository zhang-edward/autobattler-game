class_name RunMapScreen
extends Control

const SETUP_SCENE := "res://scenes/sequence_setup.tscn"
const LINE_WIDTH := 5.0

@export var node_scene: PackedScene

var _buttons: Dictionary[MapNode, MapNodeButton] = {}

@onready var _area: Control = %MapArea

func _ready() -> void:
	var run := Run.current()
	var available := run.next_nodes()
	for floor_nodes in run.map.floors:
		for node: MapNode in floor_nodes:
			var button := node_scene.instantiate() as MapNodeButton
			_area.add_child(button)
			button.configure(node, available.has(node))
			button.pressed.connect(_choose.bind(node))
			_buttons[node] = button
	_area.draw.connect(_draw_paths)
	_area.resized.connect(_layout)
	_layout()

func _choose(node: MapNode) -> void:
	if node.is_campfire:
		Run.current().rest(node)
		get_tree().reload_current_scene()
		return
	Run.current().node = node
	get_tree().change_scene_to_file(SETUP_SCENE)

func _layout() -> void:
	for node in _buttons:
		_buttons[node].position = _center(node) - _buttons[node].custom_minimum_size * 0.5
	_area.queue_redraw()

func _center(node: MapNode) -> Vector2:
	return Vector2((node.floor_index + 0.5) / RunMap.FLOORS, (node.lane + 0.5) / RunMap.LANES) * _area.size

func _draw_paths() -> void:
	var last := Run.current().last_cleared
	for node in _buttons:
		for following in node.next:
			var color := UIStyle.BORDER
			if node.is_cleared and following.is_cleared:
				color = UIStyle.WIN
			elif node == last:
				color = UIStyle.PLAYER
			_area.draw_line(_center(node), _center(following), color, LINE_WIDTH, true)
