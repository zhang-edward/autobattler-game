class_name StaminaBar
extends ProgressBar

var _brain: PlayerBrain

func configure(brain: PlayerBrain) -> void:
	_brain = brain
	max_value = PlayerBrain.MAX_STAMINA

func _process(_delta: float) -> void:
	value = _brain.stamina
