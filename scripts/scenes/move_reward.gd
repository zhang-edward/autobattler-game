class_name MoveReward
extends Control

## After a won fight: take one of the moves on offer. With a full library, the
## player then picks a move to give up for it.

const MAP_SCENE := "res://scenes/run_map.tscn"

@export var card_scene: PackedScene

var _chosen: Ability

@onready var _heal_label: Label = %HealLabel
@onready var _options: Container = %Options
@onready var _replace: Control = %Replace
@onready var _library: Container = %Library
@onready var _skip_button: Button = %SkipButton
@onready var _back_button: Button = %BackButton

func _ready() -> void:
	var beaten := Run.current().last_cleared
	_heal_label.visible = beaten != null and beaten.is_elite()
	_heal_label.text = "+%d health" % Run.ELITE_HEAL
	var options := Run.current().reward_options()
	if options.is_empty():
		_leave.call_deferred()
	for ability in options:
		_add_card(_options, ability, _choose)
	for ability in Run.current().library:
		_add_card(_library, ability, _give_up)
	_skip_button.pressed.connect(_leave)
	_back_button.pressed.connect(_show_replace.bind(null))
	_show_replace(null)

func _add_card(parent: Container, ability: Ability, on_pressed: Callable) -> void:
	var card := card_scene.instantiate() as AbilityCard
	card.is_draggable = false
	parent.add_child(card)
	card.configure(ability)
	card.pressed.connect(on_pressed.bind(ability))

func _choose(ability: Ability) -> void:
	if Run.current().is_library_full():
		_show_replace(ability)
		return
	Run.current().add_move(ability)
	_leave()

func _give_up(ability: Ability) -> void:
	Run.current().add_move(_chosen, ability)
	_leave()

func _show_replace(ability: Ability) -> void:
	_chosen = ability
	_replace.visible = ability != null
	_back_button.visible = ability != null
	_skip_button.visible = ability == null
	for card: AbilityCard in _options.get_children():
		card.visible = ability == null or card.ability == ability

func _leave() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)
