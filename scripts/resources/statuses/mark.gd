class_name Mark
extends Status

const DAMAGE_TAKEN_SCALE := 1.5

func _init() -> void:
	status_name = "Mark"
	color = Color(1, 0.3, 0.6)
	icon = preload("res://sprites/statuses/mark.png")

func damage_taken_scale() -> float:
	return DAMAGE_TAKEN_SCALE

func on_hit_taken(_entity: SkirmishEntity) -> void:
	stacks -= 1

func get_description() -> String:
	return "%s: Hits taken deal %s× damage. Each hit taken uses 1 stack." % [status_name, String.num(DAMAGE_TAKEN_SCALE)]
