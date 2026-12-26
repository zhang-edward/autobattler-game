class_name FightStatsPanel
extends Control

## What each move did, after a fight.

@export var row_scene: PackedScene

@onready var _rows: Container = %Rows
@onready var _fatigue_header: Label = %FatigueHeader
@onready var _continue_button: Button = %ContinueButton

func _ready() -> void:
	hide()

## Until the player continues
func open(abilities: Array[Ability], stats: Dictionary[Ability, MoveStats]) -> void:
	var most := 1
	var has_fatigue := false
	for move: MoveStats in stats.values():
		most = maxi(most, move.damage)
		has_fatigue = has_fatigue or move.fatigue > 0
	_fatigue_header.visible = has_fatigue
	for ability in abilities:
		var row := row_scene.instantiate() as MoveStatsRow
		_rows.add_child(row)
		row.configure(ability, stats.get(ability, MoveStats.new()), most, has_fatigue)
	show()
	await _continue_button.pressed
