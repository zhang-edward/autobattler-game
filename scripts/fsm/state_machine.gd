class_name StateMachine
extends Node

signal transitioned(state_name)

@export var initial_state := NodePath()

var _stopped := false
# 0 holds the state in place. Collision shapes stay live.
var time_scale := 1.0

@onready var state: State = get_node(initial_state)

func _ready() -> void:
	await owner.ready
	for child in get_children():
		child.state_machine = self
	state.enter()

func _process(delta: float) -> void:
	if time_scale == 0.0:
		return
	state.update(delta * time_scale)

func _physics_process(delta: float) -> void:
	if time_scale == 0.0:
		return
	state.physics_update(delta * time_scale)

func transition_to(target_state: State, msg: Dictionary = {}) -> void:
	if _stopped:
		return
	state.exit()
	state = target_state
	state.enter(msg)
	transitioned.emit(state.name)

# Halts for good, when the fighter dies
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	set_process(false)
	set_physics_process(false)
	if state:
		state.exit()
