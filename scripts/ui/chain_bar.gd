class_name ChainBar
extends VBoxContainer

## One of the player's chains in a fight. The line on top fills up as it recharges.

const RECHARGING_ALPHA := 0.45

@export var slot_scene: PackedScene

var _brain: PlayerBrain
var _chain: Chain

@onready var _cooldown_bar: ProgressBar = %CooldownBar
@onready var _slots: HBoxContainer = %Slots

func configure(brain: PlayerBrain, chain: Chain) -> void:
	_brain = brain
	_chain = chain
	for ability in chain.abilities:
		_slots.add_child(slot_scene.instantiate())
	_update()

func slot_count() -> int:
	return _slots.get_child_count()

func gaps() -> int:
	return _slots.get_theme_constant("separation") * (slot_count() - 1)

func set_slot_width(width: float) -> void:
	for slot: AbilitySlot in _slots.get_children():
		slot.set_width(width)

func _process(_delta: float) -> void:
	_update()

func _update() -> void:
	while slot_count() > _chain.abilities.size():
		_slots.get_child(-1).free()
	visible = slot_count() > 0
	var is_recharging := _chain.cooldown_left > 0.0
	_cooldown_bar.value = 1.0 - _chain.cooldown_left / _chain.cooldown() if is_recharging else 1.0
	_slots.modulate.a = RECHARGING_ALPHA if is_recharging else 1.0
	var is_current := _brain.next_chain() == _chain
	for i in slot_count():
		var ability := _chain.abilities[i]
		var slot := _slots.get_child(i) as AbilitySlot
		var is_next := is_current and i == _brain.ability_index
		slot.configure(ability)
		slot.set_uses_left(_brain.uses_left(ability))
		slot.set_next(is_next)
		slot.set_empowered(is_next and _brain.is_next_empowered())
		var bonus := ability.get_combo_bonus()
		slot.set_progress(bonus.progress(_brain.landed_types) if is_current and bonus != null else 0)
