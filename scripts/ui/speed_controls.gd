class_name SpeedControls
extends HBoxContainer

const SPEED_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]

var skirmish: Skirmish

@onready var _pause_button: Button = %PauseButton
@onready var _speed_buttons: Array[Button] = [%Speed1, %Speed2, %Speed4]
@onready var _auto_button: Button = %AutoButton


func _ready() -> void:
	_pause_button.pressed.connect(_toggle_pause)
	for i in _speed_buttons.size():
		_speed_buttons[i].pressed.connect(func() -> void: skirmish.set_game_speed(Skirmish.SPEEDS[i]))
	_auto_button.toggled.connect(skirmish.set_auto_play)
	# The AI always plays both sides in the Skirmish Runner
	_auto_button.visible = not skirmish.ai_side_a


func _process(_delta: float) -> void:
	_pause_button.set_pressed_no_signal(skirmish.is_paused)
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(not skirmish.is_paused and Skirmish.game_speed == Skirmish.SPEEDS[i])
	_auto_button.set_pressed_no_signal(Skirmish.auto_play)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var speed_index := SPEED_KEYS.find(key.keycode)
	if key.keycode == KEY_SPACE:
		_toggle_pause()
	elif speed_index >= 0:
		skirmish.set_game_speed(Skirmish.SPEEDS[speed_index])
	else:
		return
	get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	skirmish.set_paused(not skirmish.is_paused)
