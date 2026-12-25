class_name RunEnd
extends Control

const MAP_SCENE := "res://scenes/run_map.tscn"

func _ready() -> void:
	var run := Run.current()
	%Title.text = "Run won" if run.is_won() else "Run over"
	%Title.add_theme_color_override("font_color", UIStyle.WIN if run.is_won() else UIStyle.LOSS)
	%Cleared.text = "%d fights won" % run.fights_won if run.fights_won != 1 else "1 fight won"
	%NewRunButton.pressed.connect(_start_new_run)

func _start_new_run() -> void:
	Run.start_new()
	get_tree().change_scene_to_file(MAP_SCENE)
