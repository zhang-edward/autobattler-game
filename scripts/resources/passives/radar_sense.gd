class_name RadarSense
extends Passive

func _init() -> void:
	passive_name = "Radar Sense"

func counters_aerial() -> bool:
	return true

func get_description() -> String:
	return "%s: Your counters can answer attacks from the air." % passive_name
