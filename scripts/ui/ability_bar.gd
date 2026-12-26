class_name AbilityBar
extends HBoxContainer

const MAX_WIDTH := 1840.0
const MAX_SLOT_WIDTH := 200.0

@export var slot_scene: PackedScene

var _brain: PlayerBrain

func configure(brain: PlayerBrain) -> void:
	_brain = brain
	for ability in brain.entity.entity_config.abilities:
		add_child(slot_scene.instantiate())
	_fit_slots()

# A move can leave the sequence
func _fit_slots() -> void:
	var gaps := get_theme_constant("separation") * (get_child_count() - 1)
	for slot: AbilitySlot in get_children():
		slot.set_width(minf((MAX_WIDTH - gaps) / get_child_count(), MAX_SLOT_WIDTH))

func _process(_delta: float) -> void:
	var abilities := _brain.entity.entity_config.abilities
	if get_child_count() > abilities.size():
		while get_child_count() > abilities.size():
			get_child(-1).free()
		_fit_slots()
	for i in abilities.size():
		var slot := get_child(i) as AbilitySlot
		var is_next := i == _brain.ability_index
		slot.configure(abilities[i])
		slot.set_uses_left(_brain.uses_left(i))
		slot.set_next(is_next)
		slot.set_empowered(is_next and _brain.is_next_empowered())
		slot.set_progress(_brain.bonus_progress(abilities[i]))
