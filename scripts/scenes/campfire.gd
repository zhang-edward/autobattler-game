class_name Campfire
extends Control

const MAP_SCENE := "res://scenes/map.tscn"

@export var card_scene: PackedScene

@onready var _heal_button: Button = %HealButton
@onready var _upgrades: Control = %Upgrades
@onready var _upgrade_list: Container = %UpgradeList

func _ready() -> void:
	_heal_button.text = "+%d health" % Run.CAMPFIRE_HEAL
	_heal_button.pressed.connect(_heal)
	var moves := Run.current().upgradable_moves()
	_upgrades.visible = not moves.is_empty()
	for ability in moves:
		var card := card_scene.instantiate() as AbilityCard
		card.is_draggable = false
		_upgrade_list.add_child(card)
		card.configure(ability)
		card.show_upgrade()
		card.pressed.connect(_upgrade.bind(ability))

func _heal() -> void:
	var run := Run.current()
	_leave(mini(run.health + Run.CAMPFIRE_HEAL, Run.MAX_HEALTH))

func _upgrade(ability: Ability) -> void:
	Run.current().upgrade_move(ability)
	_leave(Run.current().health)

func _leave(health: int) -> void:
	Run.current().clear_node(health)
	get_tree().change_scene_to_file(MAP_SCENE)
