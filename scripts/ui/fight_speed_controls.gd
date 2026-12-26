class_name FightSpeedControls
extends HBoxContainer

## Pause and speed for a Fight: Space, and 1 to 3. The speed is kept between fights.

const SPEED_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3]
const SPEEDS: Array[float] = [1.0, 2.0, 3.0]

static var game_speed := 1.0

@onready var _pause_button: Button = %PauseButton
@onready var _speed_buttons: Array[Button] = [%Speed1, %Speed2, %Speed4]

func _ready() -> void:
	_pause_button.pressed.connect(_toggle_pause)
	for i in SPEEDS.size():
		_speed_buttons[i].pressed.connect(_set_speed.bind(SPEEDS[i]))
	_set_paused(false)

func _exit_tree() -> void:
	get_tree().paused = false
	_run_engine_at(1.0)

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var speed_index := SPEED_KEYS.find(key.keycode)
	if key.keycode == KEY_SPACE:
		_toggle_pause()
	elif speed_index >= 0:
		_set_speed(SPEEDS[speed_index])
	else:
		return
	get_viewport().set_input_as_handled()

func _set_speed(speed: float) -> void:
	game_speed = speed
	_set_paused(false)

func _toggle_pause() -> void:
	_set_paused(not get_tree().paused)

func _set_paused(paused: bool) -> void:
	_run_engine_at(game_speed)
	# Hitstop timers run while the tree is paused, so a time scale of 0 is what holds them
	if paused:
		Engine.time_scale = 0.0
	get_tree().paused = paused
	_pause_button.set_pressed_no_signal(paused)
	for i in SPEEDS.size():
		_speed_buttons[i].set_pressed_no_signal(not paused and game_speed == SPEEDS[i])

# More physics ticks a second, so a fight plays the same at any speed
func _run_engine_at(speed: float) -> void:
	Engine.time_scale = speed
	Engine.physics_ticks_per_second = roundi(60 * speed)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(speed * 8.0))
