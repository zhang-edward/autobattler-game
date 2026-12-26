class_name Campfire
extends Control

## Heal, or take a move out of the sequence.

const MAP_SCENE := "res://scenes/run_map.tscn"

@export var card_scene: PackedScene

@onready var _title: Label = %Title
@onready var _health_bar: Control = %HealthBar
@onready var _heal_button: Button = %HealButton
@onready var _remove_button: Button = %RemoveButton
@onready var _moves: Container = %Moves
@onready var _back_button: Button = %BackButton

func _ready() -> void:
	var run := Run.current()
	_heal_button.text = "+%d health" % Run.CAMPFIRE_HEAL
	# There has to be something left to fight with
	_remove_button.disabled = run.sequence.size() < 2
	for ability in run.sequence:
		var card := card_scene.instantiate() as AbilityCard
		card.is_draggable = false
		_moves.add_child(card)
		card.configure(ability)
		card.pressed.connect(_remove.bind(ability))
	_heal_button.pressed.connect(func() -> void: _leave(mini(run.health + Run.CAMPFIRE_HEAL, Run.MAX_HEALTH)))
	_remove_button.pressed.connect(_show_moves.bind(true))
	_back_button.pressed.connect(_show_moves.bind(false))
	_show_moves(false)

func _show_moves(is_removing: bool) -> void:
	_title.text = "Remove a move" if is_removing else "Campfire"
	_health_bar.visible = not is_removing
	_heal_button.visible = not is_removing
	_remove_button.visible = not is_removing
	_moves.visible = is_removing
	_back_button.visible = is_removing

func _remove(ability: Ability) -> void:
	Run.current().sequence.erase(ability)
	_leave(Run.current().health)

func _leave(health: int) -> void:
	Run.current().clear_node(health)
	get_tree().change_scene_to_file(MAP_SCENE)
