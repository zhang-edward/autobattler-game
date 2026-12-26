class_name State
extends Node

var state_machine = null

@onready var entity = get_parent().get_parent()

func update(_delta: float) -> void:
	pass

func physics_update(_delta: float) -> void:
	pass

func enter(_msg := {}) -> void:
	pass

func exit() -> void:
	pass
