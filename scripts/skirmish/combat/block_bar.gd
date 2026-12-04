class_name BlockBar
extends RefCounted

## A team's shared block bar. Grounded hits on a fighter who can block drain
## it instead of health. When it empties, the guard breaks: the fighter on
## the field is exhausted, and the whole team can't block until the bar has
## refilled, which takes that fighter's guard break time (shorter with more
## Recovery). Otherwise it refills a while after the last blocked hit.

# TUNE: seconds after the last blocked hit before the bar starts refilling.
const REGEN_DELAY := SkirmishEntity.BLOCK_REFILL_DELAY

## The bar's size before statuses (Fragile shrinks it).
var base_max := 0.0
var max_value := 0.0
var value := 0.0
## Block points refilled per second once REGEN_DELAY has passed.
var regen_per_second := 0.0
## True from the guard break until the bar is full again.
var is_broken := false
var _since_last_block := 0.0
var _break_left := 0.0
var _break_total := 0.0


static func create(max_value_: float, regen_per_second_: float) -> BlockBar:
	var bar := BlockBar.new()
	bar.base_max = max_value_
	bar.max_value = max_value_
	bar.value = max_value_
	bar.regen_per_second = regen_per_second_
	return bar


func can_block() -> bool:
	return not is_broken


## Drains `amount` for a blocked hit. Returns true if that emptied the bar;
## the caller then breaks the guard with break_for().
func absorb(amount: float) -> bool:
	_since_last_block = 0.0
	value = maxf(value - amount, 0.0)
	return value <= 0.0 and not is_broken


## Breaks the guard for `seconds`: no blocking, and the bar refills evenly
## until it's full again.
func break_for(seconds: float) -> void:
	is_broken = true
	value = 0.0
	_break_total = maxf(seconds, 0.01)
	_break_left = _break_total


## Adds `bonus` (from statuses, usually negative) to the bar's size.
func set_bonus(bonus: float) -> void:
	max_value = maxf(base_max + bonus, 0.0)
	value = minf(value, max_value)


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
	if _since_last_block < REGEN_DELAY or value >= max_value:
		return
	value = minf(value + regen_per_second * delta, max_value)
