class_name EventOption
extends RefCounted

## One of the choices in a random event. It changes some of the player's moves or gives a chain, and can cost health.

enum Change {UPGRADE, COPY, TRANSFORM, TRANSFORM_UPGRADED, ADD_CHAIN}
const ALL_MOVES := 0

var text: String
var change: Change
## How many moves it changes
var count: int
## Off: the player chooses the moves
var is_random: bool
var health_cost: int

func _init(text_: String, change_: Change, count_: int, is_random_: bool, health_cost_ := 0) -> void:
	text = text_
	change = change_
	count = count_
	is_random = is_random_
	health_cost = health_cost_

func can_choose() -> bool:
	return Run.current().health > health_cost and (change == Change.ADD_CHAIN or not candidates().is_empty())

func needs_choice() -> bool:
	return change != Change.ADD_CHAIN and count != ALL_MOVES and not is_random

## The moves it could change
func candidates() -> Array[Ability]:
	if change == Change.ADD_CHAIN:
		return []
	return Run.current().upgradable_moves() if change == Change.UPGRADE else Run.current().owned_moves()

## How many the player has to choose
func choices() -> int:
	return mini(count, candidates().size())

## For an option without a choice
func pick_moves() -> Array[Ability]:
	var moves := candidates()
	if count == ALL_MOVES:
		return moves
	moves.shuffle()
	return moves.slice(0, count)

## Returns the new moves
func apply(moves: Array[Ability]) -> Array[Ability]:
	var run := Run.current()
	run.health -= health_cost
	if change == Change.ADD_CHAIN:
		run.chains.append(Chain.new())
	var results: Array[Ability] = []
	for move in moves:
		results.append(_change_move(run, move))
	return results

func _change_move(run: Run, move: Ability) -> Ability:
	if change == Change.COPY:
		return run.add_move(move)
	var result := move.upgraded() if change == Change.UPGRADE else run.random_other_move(move)
	if change == Change.TRANSFORM_UPGRADED:
		result = result.upgraded()
	run.replace_move(move, result)
	return result
