class_name MoveReward
extends Control

## After a fight: a choice of moves, or another chain for an elite.

const MAP_SCENE := "res://scenes/map.tscn"
const INVENTORY_DIAMETER := 88.0

@export var card_scene: PackedScene
@export var chain_scene: PackedScene
@export var slot_scene: PackedScene

@onready var _title: Label = %Title
@onready var _options: Container = %Options
@onready var _skip_button: Button = %SkipButton
@onready var _moves_button: Button = %MovesButton
@onready var _map_button: Button = %MapButton
@onready var _moves_popup: ScreenPopup = %MovesPopup
@onready var _map_popup: ScreenPopup = %MapPopup
@onready var _chains: Container = %Chains
@onready var _inventory_card: Control = %InventoryCard
@onready var _inventory_list: Container = %InventoryList
@onready var _hover_card: AbilityCard = %HoverCard

func _ready() -> void:
	var beaten := Run.current().last_cleared
	if beaten != null and beaten.is_elite():
		_title.text = "+1 chain"
		_options.hide()
		_skip_button.text = "Continue"
	else:
		_add_options()
	_skip_button.pressed.connect(_leave)
	_moves_button.pressed.connect(_moves_popup.show)
	_map_button.pressed.connect(_map_popup.show)
	_moves_popup.hidden.connect(_hover_card.hide)
	UIStyle.ignore_mouse(_hover_card)
	_show_moves()

func _add_options() -> void:
	for ability in Run.current().reward_options():
		var card := card_scene.instantiate() as AbilityCard
		card.is_draggable = false
		_options.add_child(card)
		card.configure(ability)
		card.pressed.connect(_take.bind(ability))

func _show_moves() -> void:
	var run := Run.current()
	for chain in run.chains:
		var row := chain_scene.instantiate() as ChainRow
		_chains.add_child(row)
		row.configure(chain)
		row.hovered.connect(_hover_card.show_next_to)
	_inventory_card.visible = not run.inventory.is_empty()
	for ability in run.inventory:
		var slot := slot_scene.instantiate() as SequenceSlot
		_inventory_list.add_child(slot)
		slot.configure(ability)
		slot.set_diameter(INVENTORY_DIAMETER)
		slot.mouse_entered.connect(_hover_card.show_next_to.bind(slot))
		slot.mouse_exited.connect(_hover_card.show_next_to.bind(null))

func _take(ability: Ability) -> void:
	Run.current().add_move(ability)
	_leave()

func _leave() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)
