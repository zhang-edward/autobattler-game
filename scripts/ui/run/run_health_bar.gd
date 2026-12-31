class_name RunHealthBar
extends ProgressBar

@onready var _label: Label = %Label

func _ready() -> void:
	max_value = Run.MAX_HEALTH
	refresh()

func refresh() -> void:
	value = Run.current().health
	_label.text = "%d / %d" % [Run.current().health, Run.MAX_HEALTH]
