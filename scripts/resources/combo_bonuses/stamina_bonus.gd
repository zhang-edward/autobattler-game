class_name StaminaBonus
extends ComboBonus

@export var amount := 40.0

func get_effect_text() -> String:
	return "+%d stamina" % roundi(amount)

func get_icon() -> String:
	return "stamina"

func on_landed(user: SkirmishEntity, _target: SkirmishEntity) -> void:
	var brain := user.brain as PlayerBrain
	if brain != null:
		brain.stamina = minf(brain.stamina + amount, PlayerBrain.MAX_STAMINA)
