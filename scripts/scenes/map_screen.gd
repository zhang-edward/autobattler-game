class_name MapScreen
extends Control

const SETUP_SCENE := "res://scenes/sequence_setup.tscn"
const CAMPFIRE_SCENE := "res://scenes/campfire.tscn"
const EVENT_SCENE := "res://scenes/random_event.tscn"

@onready var _area: MapArea = %MapArea

func _ready() -> void:
	_area.node_chosen.connect(_open)

func _open(node: MapNode) -> void:
	Run.current().node = node
	var scene := SETUP_SCENE
	if node.is_campfire:
		scene = CAMPFIRE_SCENE
	elif node.is_event:
		scene = EVENT_SCENE
	get_tree().change_scene_to_file(scene)
