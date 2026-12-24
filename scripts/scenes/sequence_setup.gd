class_name SequenceSetup
extends Control

const FIGHT_SCENE := "res://scenes/fight.tscn"

## The sequence for the next fight. Kept between fights.
static var sequence: Array[Ability] = []

@export var inventory: Array[Ability] = []
@export var card_scene: PackedScene

@onready var _sequence_list: AbilityCardList = %SequenceList
@onready var _inventory_list: AbilityCardList = %InventoryList
@onready var _fight_button: Button = %FightButton

func _ready() -> void:
	for ability in inventory:
		var card := card_scene.instantiate() as AbilityCard
		_inventory_list.add_card(card)
		card.configure(ability)
		card.pressed.connect(_on_card_pressed.bind(card))
	for ability in sequence:
		for card in _inventory_list.cards():
			if card.ability == ability:
				_sequence_list.add_card(card)
				break
	_sequence_list.changed.connect(_update)
	_inventory_list.changed.connect(_update)
	_fight_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(FIGHT_SCENE))
	_update()

func _on_card_pressed(card: AbilityCard) -> void:
	(_inventory_list if card.get_parent() == _sequence_list else _sequence_list).add_card(card)

func _update() -> void:
	sequence.assign(_sequence_list.cards().map(func(card: AbilityCard) -> Ability: return card.ability))
	var any_broken := false
	for card in _sequence_list.cards():
		var broken := not card.ability.meets_rules(sequence, card.get_index())
		card.set_broken(broken)
		card.set_charged(card.ability.combo_bonus != null and card.ability.combo_bonus.is_charged_at(sequence, card.get_index()))
		any_broken = any_broken or broken
	for card in _inventory_list.cards():
		card.set_broken(false)
		card.set_charged(false)
	_fight_button.disabled = any_broken or sequence.is_empty()
