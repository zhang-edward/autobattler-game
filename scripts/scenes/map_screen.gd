class_name MapScreen
extends Control

const SETUP_SCENE := "res://scenes/sequence_setup.tscn"
const CAMPFIRE_SCENE := "res://scenes/campfire.tscn"

@onready var _area: MapArea = %MapArea

func _ready() -> void:
	_area.node_chosen.connect(_open)

func _open(node: MapNode) -> void:
	Run.current().node = node
	get_tree().change_scene_to_file(CAMPFIRE_SCENE if node.is_campfire else SETUP_SCENE)
