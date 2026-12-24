class_name SequenceSetup
extends Control

const FIGHT_SCENE := "res://scenes/fight.tscn"
const MAX_MOVES := 6

## The sequence for the next fight. Kept between fights.
static var sequence: Array[Ability] = []

@export var inventory: Array[Ability] = []
@export var card_scene: PackedScene

@onready var _wheel: SequenceWheel = %Wheel
@onready var _count_label: Label = %CountLabel
@onready var _wheel_card: AbilityCard = %WheelCard
@onready var _remove_button: Button = %RemoveButton
@onready var _inventory_section: Control = %InventoryCard
@onready var _inventory_list: Container = %InventoryList
@onready var _fight_button: Button = %FightButton

func _ready() -> void:
	for ability in inventory:
		var card := card_scene.instantiate() as AbilityCard
		_inventory_list.add_child(card)
		card.configure(ability)
		card.pressed.connect(func() -> void: _wheel.add(ability))
	_inventory_section.set_drag_forwarding(Callable(), _can_drop_in_inventory, _drop_in_inventory)
	_wheel.changed.connect(_set_sequence)
	_wheel.selection_changed.connect(_update_wheel_card)
	_remove_button.pressed.connect(func() -> void: _wheel.remove(_wheel.selected))
	_fight_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(FIGHT_SCENE))
	UIStyle.ignore_mouse(_wheel_card)
	_set_sequence(sequence)

# Dragging a move off the wheel removes it
func _can_drop_in_inventory(_at_position: Vector2, data: Variant) -> bool:
	return data is SequenceSlot

func _drop_in_inventory(_at_position: Vector2, data: Variant) -> void:
	_wheel.remove(data as SequenceSlot)

func _set_sequence(new_sequence: Array[Ability]) -> void:
	sequence = new_sequence.duplicate()
	_wheel.set_abilities(sequence)
	for i in sequence.size():
		_wheel.slots[i].set_broken(not sequence[i].meets_rules(sequence, i))
	for card: AbilityCard in _inventory_list.get_children():
		card.visible = not sequence.has(card.ability)
		card.set_available(sequence.size() < MAX_MOVES)
	_count_label.text = "%d / %d" % [sequence.size(), MAX_MOVES]
	_fight_button.disabled = sequence.is_empty() or _first_broken() != null
	_update_wheel_card()

func _first_broken() -> Ability:
	for i in sequence.size():
		if not sequence[i].meets_rules(sequence, i):
			return sequence[i]
	return null

# The middle of the wheel shows the selected move, or one that needs fixing
func _update_wheel_card() -> void:
	_remove_button.visible = _wheel.selected != null
	var ability := _wheel.selected.ability if _wheel.selected != null else _first_broken()
	_wheel_card.visible = ability != null
	var index := sequence.find(ability)
	if index < 0:
		return
	_wheel_card.configure(ability)
	_wheel_card.set_broken(not ability.meets_rules(sequence, index))
	_wheel_card.set_charged(ability.combo_bonus != null and ability.combo_bonus.is_charged_at(sequence, index))
