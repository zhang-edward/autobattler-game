class_name AbilityBar
extends HFlowContainer

@export var slot_scene: PackedScene

var _brain: PlayerBrain

func configure(brain: PlayerBrain) -> void:
	_brain = brain
	for ability in brain.entity.entity_config.abilities:
		var slot := slot_scene.instantiate() as AbilitySlot
		add_child(slot)
		slot.configure(ability)

func _process(_delta: float) -> void:
	for i in get_child_count():
		var slot := get_child(i) as AbilitySlot
		var is_next := i == _brain.ability_index
		slot.set_next(is_next)
		slot.set_empowered(is_next and _brain.charged_bonus(_brain.next_ability()) != null)
		slot.set_progress(_brain.bonus_progress(_brain.entity.entity_config.abilities[i]))
