class_name MoveReward
extends Control

## After some fights: take one of the moves on offer. It goes to the end of the sequence.

const MAP_SCENE := "res://scenes/run_map.tscn"

@export var card_scene: PackedScene

@onready var _heal_label: Label = %HealLabel
@onready var _options: Container = %Options
@onready var _skip_button: Button = %SkipButton

func _ready() -> void:
	var beaten := Run.current().last_cleared
	_heal_label.visible = beaten != null and beaten.is_elite()
	_heal_label.text = "+%d health" % Run.ELITE_HEAL
	for ability in Run.current().reward_options():
		var card := card_scene.instantiate() as AbilityCard
		card.is_draggable = false
		_options.add_child(card)
		card.configure(ability)
		card.pressed.connect(_take.bind(ability))
	_skip_button.pressed.connect(_leave)

func _take(ability: Ability) -> void:
	Run.current().add_move(ability)
	_leave()

func _leave() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)
