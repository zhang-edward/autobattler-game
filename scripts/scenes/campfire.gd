class_name Campfire
extends Control

const MAP_SCENE := "res://scenes/run_map.tscn"

@onready var _heal_button: Button = %HealButton

func _ready() -> void:
	_heal_button.text = "+%d health" % Run.CAMPFIRE_HEAL
	_heal_button.pressed.connect(_heal)

func _heal() -> void:
	var run := Run.current()
	run.clear_node(mini(run.health + Run.CAMPFIRE_HEAL, Run.MAX_HEALTH))
	get_tree().change_scene_to_file(MAP_SCENE)
