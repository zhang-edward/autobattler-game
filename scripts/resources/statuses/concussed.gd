class_name Concussed
extends Status

const WALL_SLAM_DAMAGE_SCALE := 2.0

func _init() -> void:
	status_name = "Concussed"
	color = Color(1, 0.85, 0.3)
	icon = preload("res://sprites/statuses/fragile.png")

func wall_slam_damage_scale() -> float:
	return WALL_SLAM_DAMAGE_SCALE

func on_wall_slam(_entity: SkirmishEntity) -> void:
	stacks -= 1

func get_description() -> String:
	return "%s: Wall slams deal %s× damage. Each wall slam uses 1 stack." % [status_name, String.num(WALL_SLAM_DAMAGE_SCALE)]
