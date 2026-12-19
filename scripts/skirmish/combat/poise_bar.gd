class_name PoiseBar
extends RefCounted

## A fighter's poise. It starts full, and grounded hits on a fighter who can
## block drain it instead of their health. An empty bar can still block, but
## the next blocked hit exhausts the fighter: they can't block until the bar
## has refilled completely, which takes their exhausted time. Otherwise it
## recovers a while after the last blocked hit, but only up to the top of its
## current segment: an emptied segment stays empty, except that an empty bar
## recovers its first one.

# TUNE
const SEGMENTS := 3

var max_value := 0.0
var value := 0.0
## Poise recovered per second once POISE_RECOVERY_DELAY has passed.
var recovery_per_second := 0.0
## True from the break until the bar is full again.
var is_broken := false
var _since_last_block := 0.0
var _break_left := 0.0
var _break_total := 0.0


static func create(max_value_: float, recovery_per_second_: float) -> PoiseBar:
	var bar := PoiseBar.new()
	bar.max_value = max_value_
	bar.value = max_value_
	bar.recovery_per_second = recovery_per_second_
	return bar


func can_block() -> bool:
	return not is_broken


## Drains `amount` for a blocked hit, down to 0. Returns true if the bar was
## already empty, so this hit breaks it; the caller then calls break_for().
func absorb(amount: float) -> bool:
	_since_last_block = 0.0
	var was_empty := value <= 0.0
	value = maxf(value - amount, 0.0)
	return was_empty and not is_broken


## Breaks for `seconds`: no blocking, and the bar refills evenly until it's
## full again.
func break_for(seconds: float) -> void:
	is_broken = true
	value = 0.0
	_break_total = maxf(seconds, 0.01)
	_break_left = _break_total


## How full the bar is, 0 to 1.
func fraction() -> float:
	return value / max_value if max_value > 0.0 else 0.0


func tick(delta: float) -> void:
	if is_broken:
		_break_left = maxf(_break_left - delta, 0.0)
		value = max_value * (1.0 - _break_left / _break_total)
		if _break_left <= 0.0:
			is_broken = false
			value = max_value
		return
	_since_last_block += delta
	# Small nudge so float error doesn't raise an emptied segment's ceiling by one
	var segment_size := max_value / SEGMENTS
	var segment := maxf(ceilf(value / segment_size - 0.001), 1.0)
	var segment_ceiling := minf(segment * segment_size, max_value)
	if _since_last_block < SkirmishEntity.POISE_RECOVERY_DELAY or value >= segment_ceiling:
		return
	value = minf(value + recovery_per_second * delta, segment_ceiling)
