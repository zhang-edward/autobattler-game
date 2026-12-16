class_name FatigueBar
extends RefCounted

## A fighter's fatigue. Grounded hits on a fighter who can block fill it
## instead of their health. A full bar can still block, but the next blocked
## hit exhausts the fighter: they can't block until the bar has drained back
## to empty, which takes their exhausted time. Otherwise it drains a while
## after the last blocked hit, but only down to the bottom of its current
## segment: a full segment stays full.

# TUNE
const SEGMENTS := 3

var max_value := 0.0
var value := 0.0
## Fatigue drained per second once DRAIN_DELAY has passed.
var drain_per_second := 0.0
## True from the break until the bar is empty again.
var is_broken := false
var _since_last_block := 0.0
var _break_left := 0.0
var _break_total := 0.0


static func create(max_value_: float, drain_per_second_: float) -> FatigueBar:
	var bar := FatigueBar.new()
	bar.max_value = max_value_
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


## Breaks for `seconds`: no blocking, and the bar drains evenly until it's
## empty again.
func break_for(seconds: float) -> void:
	is_broken = true
	value = max_value
	_break_total = maxf(seconds, 0.01)
	_break_left = _break_total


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
	var segment_size := max_value / SEGMENTS
	var segment_floor := floorf(value / segment_size + 0.001) * segment_size
	if _since_last_block < SkirmishEntity.FATIGUE_DRAIN_DELAY or value <= segment_floor:
		return
	value = maxf(value - drain_per_second * delta, segment_floor)
