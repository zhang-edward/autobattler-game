class_name TagDirector
extends Node

## Plays tag-ins: the incoming fighter runs on (leading with their tag-in
## move if they have one) and the outgoing one runs off (after their tag-out
## move). Requests queue up and play one at a time.
##
## Sides in `auto_tag_sides` also tag on their own: every so often, the
## fighter who has been on the bench longest comes in. The opponent always
## does this; the player's side only does in the Skirmish Runner.

# TUNE: seconds between automatic tags, picked at random in this range.
const AUTO_TAG_INTERVAL := Vector2(10.0, 18.0)

@onready var skirmish: Skirmish = get_parent()
@export var cutscene: CutsceneManager

var is_playing := false
var auto_tag_sides: Array[Skirmish.Side] = []

## Each request is [side, incoming entity].
var _pending: Array = []
var _auto_tag_timers := {}
## When each fighter last went to the bench, in seconds of fight time.
var _benched_at := {}
var _clock := 0.0


## Turns on automatic tagging for `sides`.
func set_auto_tag_sides(sides: Array[Skirmish.Side]) -> void:
	auto_tag_sides = sides
	for side in sides:
		_auto_tag_timers[side] = _next_auto_tag_delay()


## Whether a tag is playing or waiting to play.
func is_busy() -> bool:
	return is_playing or not _pending.is_empty()


## A tag-in the player (or the AI) chose.
func request_manual_tag(side: Skirmish.Side, incoming_entity: SkirmishEntity) -> void:
	_pending.append([side, incoming_entity])


func _process(delta: float) -> void:
	if skirmish == null:
		return
	_clock += delta
	if not is_playing and not _pending.is_empty():
		var req: Array = _pending.pop_front()
		play_tag(req[0], req[1])
	if skirmish.is_finished():
		return
	for side: Skirmish.Side in auto_tag_sides:
		_tick_auto_tag(side, delta)


func _tick_auto_tag(side: Skirmish.Side, delta: float) -> void:
	if is_busy():
		return
	_auto_tag_timers[side] = maxf(_auto_tag_timers[side] - delta, 0.0)
	if _auto_tag_timers[side] > 0.0:
		return
	# Due: tag as soon as someone is rested and the fighter on the field is up.
	var incoming := _longest_benched(side)
	if incoming != null and skirmish.can_tag(side, incoming):
		request_manual_tag(side, incoming)
		_auto_tag_timers[side] = _next_auto_tag_delay()


## The benched fighter who's waited longest. Those who haven't played yet
## count as waiting since the start, in lineup order.
func _longest_benched(side: Skirmish.Side) -> SkirmishEntity:
	var best: SkirmishEntity = null
	var best_time := INF
	var team := skirmish.team_for(side)
	for i in team.size():
		var e := team[i]
		if e == null or not is_instance_valid(e) or e.is_dead or e.is_active:
			continue
		var since: float = _benched_at.get(e, -1000.0 + i)
		if since < best_time:
			best_time = since
			best = e
	return best


func _next_auto_tag_delay() -> float:
	return randf_range(AUTO_TAG_INTERVAL.x, AUTO_TAG_INTERVAL.y)


func play_tag(side: Skirmish.Side, incoming: SkirmishEntity) -> void:
	if is_playing:
		_pending.append([side, incoming])
		return
	if not skirmish.can_tag(side, incoming):
		return

	is_playing = true
	var outgoing := skirmish.active_for(side)
	skirmish.swap_refs(side, incoming)
	var destination := Skirmish.start_for(side)
	var entry_side := Skirmish.entry_direction(side)
	if outgoing != null and is_instance_valid(outgoing):
		destination = outgoing.position
		entry_side = - outgoing.facing()
		_benched_at[outgoing] = _clock
	var foe := skirmish.active_for(Skirmish.other_side(side))
	var tag_in_ability := incoming.entity_config.tag_in_ability
	if tag_in_ability != null and foe != null and is_instance_valid(foe) and not foe.is_dead and foe.is_active:
		incoming.position = destination
		var offset := MagnetState.travel(incoming, foe, tag_in_ability)
		destination += Vector2(offset.x, offset.y)
		entry_side = signf(destination.x - foe.position.x)
	else:
		foe = null
	destination = skirmish.clamp_to_arena(destination)
	incoming.begin_tag_in(destination, entry_side, foe)
	if outgoing != null and is_instance_valid(outgoing) and not outgoing.is_dead:
		skirmish.tag_out(outgoing, incoming)
	is_playing = false
