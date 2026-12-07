class_name PressureBar
extends RefCounted

## A team's shared pressure bar. Grounded hits on a fighter who can block fill
## it instead of their health. A full bar can still block, but the next blocked
## hit is a Pressure Break: the fighter on the field is exhausted, and the whole
## team can't block until the bar has drained back to empty, which takes that
## fighter's break time (shorter with more Recovery). Otherwise it drains a
## while after the last blocked hit, but only down to the bottom of its current
## segment: a full segment stays full. Overload moves add segments.

# TUNE: seconds after the last blocked hit before the bar starts draining.
const DRAIN_DELAY := SkirmishEntity.PRESSURE_DRAIN_DELAY
const SEGMENT_SIZE := 50.0

var segments := 0
var max_value := 0.0
var value := 0.0
## Pressure drained per second once DRAIN_DELAY has passed.
var drain_per_second := 0.0
## True from the Pressure Break until the bar is empty again.
var is_broken := false
var _since_last_block := 0.0
var _break_left := 0.0
var _break_total := 0.0


static func create(segments_: int, drain_per_second_: float) -> PressureBar:
	var bar := PressureBar.new()
	bar.segments = segments_
	bar.max_value = segments_ * SEGMENT_SIZE
	bar.drain_per_second = drain_per_second_
	return bar


func can_block() -> bool:
	return not is_broken


## Fills `amount` for a blocked hit, up to the max. Returns true if the bar
## was already full, so this hit breaks it; the caller then calls break_for().
func absorb(amount: float) -> bool:
	_since_last_block = 0.0
	var was_full := value >= max_value
	value = minf(value + amount, max_value)
	return was_full and not is_broken


## Pressure Break for `seconds`: no blocking, and the bar drains evenly
## until it's empty again.
func break_for(seconds: float) -> void:
	is_broken = true
	value = max_value
	_break_total = maxf(seconds, 0.01)
	_break_left = _break_total


## Whether `count` more segments fit without going over the max.
func has_room(count: int) -> bool:
	return not is_broken and value + count * SEGMENT_SIZE <= max_value


func add_segments(count: int) -> void:
	value = minf(value + count * SEGMENT_SIZE, max_value)


## How full the bar is, 0 to 1.
func fraction() -> float:
	return value / max_value if max_value > 0.0 else 0.0


func tick(delta: float) -> void:
	if is_broken:
		_break_left = maxf(_break_left - delta, 0.0)
		value = max_value * _break_left / _break_total
		if _break_left <= 0.0:
			is_broken = false
			value = 0.0
		return
	_since_last_block += delta
	# Small nudge so float error doesn't drop a full segment's floor by one
	var segment_floor := floorf(value / SEGMENT_SIZE + 0.001) * SEGMENT_SIZE
	if _since_last_block < DRAIN_DELAY or value <= segment_floor:
		return
	value = maxf(value - drain_per_second * delta, segment_floor)
