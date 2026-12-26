extends Node

## Shakes the active camera.

const FREQUENCY := 24.0
const DEFAULT_DECAY := 6.0
const DEFAULT_DURATION := 0.4

# Kept off the shared random numbers the fight logic uses
var _rng := RandomNumberGenerator.new()
var _amplitude := Vector2.ZERO
var _decay := DEFAULT_DECAY
var _duration := DEFAULT_DURATION
var _falloff_floor := 0.0
var _elapsed := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _roll_countdown := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

func shake_horizontal(strength: float, duration := DEFAULT_DURATION, decay := DEFAULT_DECAY) -> void:
	shake(Vector2(strength, 0.0), duration, decay)

func shake(strength: Vector2, duration := DEFAULT_DURATION, decay := DEFAULT_DECAY) -> void:
	# Don't let a weaker shake cut short a stronger one that's still playing.
	if is_processing() and strength.length() <= _current_peak():
		return
	_amplitude = strength.abs()
	_duration = maxf(duration, 0.001)
	_decay = maxf(decay, 0.001)
	_falloff_floor = exp(-_decay * _duration)
	_elapsed = 0.0
	_from = Vector2.ZERO
	_to = _random_offset()
	_roll_countdown = 1.0 / FREQUENCY
	set_process(true)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		_reset()
		return

	_roll_countdown -= delta
	if _roll_countdown <= 0.0:
		_roll_countdown += 1.0 / FREQUENCY
		_from = _to
		_to = _random_offset()

	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var blend := 1.0 - clampf(_roll_countdown * FREQUENCY, 0.0, 1.0)
	camera.offset = _from.lerp(_to, blend) * _falloff(_elapsed)

# Exactly 0 at `_duration`, so the shake eases out
func _falloff(t: float) -> float:
	return (exp(-_decay * t) - _falloff_floor) / (1.0 - _falloff_floor)

func _current_peak() -> float:
	return _amplitude.length() * _falloff(_elapsed)

func _random_offset() -> Vector2:
	return Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _amplitude

func _reset() -> void:
	set_process(false)
	_elapsed = 0.0
	_amplitude = Vector2.ZERO
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		camera.offset = Vector2.ZERO
