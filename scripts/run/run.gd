class_name Run
extends RefCounted

# TUNE
const MAX_HEALTH := 200
const MAX_FATIGUE := 40
const REWARD_OPTIONS := 3
## Out of 100, for each option. Only elites give rare moves.
const RARITY_ODDS: Dictionary[Ability.Rarity, int] = {
	Ability.Rarity.COMMON: 65,
	Ability.Rarity.UNCOMMON: 35,
}
const ELITE_RARITY_ODDS: Dictionary[Ability.Rarity, int] = {
	Ability.Rarity.COMMON: 35,
	Ability.Rarity.UNCOMMON: 40,
	Ability.Rarity.RARE: 25,
}
## Beating an elite gives another, and so can a random event
const STARTING_CHAINS := 1
const CAMPFIRE_HEAL := 80
const ABILITIES_PATH := "res://abilities/"
const REWARD_FOLDERS: Array[String] = ["", "sequence/"]
## A run starts with some of these, at random, and one of STARTING_SPECIALS. All of them are common.
const BASIC_MOVES: Array[String] = ["jab", "sequence/one_two", "uppercut", "air_jab", "sequence/breather"]
const STARTING_BASICS := 3
## Only enemies use these.
const CUT_MOVES: Array[String] = [
	"light_kick", "body_blow", "drop_kick", "repulse", "fireball", "triple_shot", "energy_blast_default",
	"enemy_grab",
]
const STARTING_SPECIALS: Array[String] = ["rapid_jab_default", "grab", "lightning_strike"]

static var _current: Run

var started_at := Time.get_datetime_string_from_system(false, true)
var health := MAX_HEALTH
## The first ready one goes first. Each copy of a move is its own resource.
var chains: Array[Chain] = []
var inventory: Array[Ability] = []
var map := Map.new()
var node: MapNode
## The last node finished, or null at the start
var last_cleared: MapNode
var fights_won := 0
## Titles of the random events so far
var seen_events: Array[String] = []
## Set when it's not a real run but a test (see BossTest): the scene fights go back to.
var debug_scene := ""
var debug_results: Array[Dictionary] = []

func _init() -> void:
	for i in STARTING_CHAINS:
		chains.append(Chain.new())
	var basics := BASIC_MOVES.duplicate()
	basics.shuffle()
	for move_name: String in basics.slice(0, STARTING_BASICS) + [STARTING_SPECIALS.pick_random()]:
		chains[0].abilities.append(_load_move(move_name).duplicate())

static func _load_move(move_name: String) -> Ability:
	return load(ABILITIES_PATH + move_name + ".tres")

static func current() -> Run:
	if _current == null:
		_current = Run.new()
	return _current

static func start_new() -> void:
	_current = Run.new()

## Owns every move and has every chain, for trying out fights
static func start_debug(scene: String) -> void:
	_current = Run.new()
	_current.debug_scene = scene
	_current.inventory = all_moves()
	for chain in _current.chains:
		chain.abilities.clear()
	for i in Map.MAX_ELITES:
		_current.chains.append(Chain.new())

static func all_moves() -> Array[Ability]:
	var moves: Array[Ability] = []
	for folder in REWARD_FOLDERS:
		for file in ResourceLoader.list_directory(ABILITIES_PATH + folder):
			if file.ends_with(".tres") and not CUT_MOVES.has(file.trim_suffix(".tres")):
				moves.append(_load_move(folder + file.trim_suffix(".tres")))
	return moves

func next_nodes() -> Array[MapNode]:
	if last_cleared != null:
		return last_cleared.next
	var starts: Array[MapNode] = []
	starts.assign(map.floors[0])
	return starts

func clear_node(health_left: int) -> void:
	health = health_left
	if node.is_elite():
		chains.append(Chain.new())
	node.is_cleared = true
	last_cleared = node
	if node.enemy != null:
		fights_won += 1

func is_won() -> bool:
	return last_cleared != null and last_cleared.next.is_empty()

## Different moves, which the player may already own
func reward_options() -> Array[Ability]:
	var odds := ELITE_RARITY_ODDS if last_cleared != null and last_cleared.is_elite() else RARITY_ODDS
	var moves := all_moves()
	var options: Array[Ability] = []
	while options.size() < REWARD_OPTIONS:
		var rarity := _roll_rarity(odds)
		var move: Ability = moves.filter(func(a: Ability) -> bool: return a.rarity == rarity).pick_random()
		# Null if every move of that rarity is already an option
		if move != null:
			moves.erase(move)
			options.append(move)
	return options

static func _roll_rarity(odds: Dictionary[Ability.Rarity, int]) -> Ability.Rarity:
	var roll := randi_range(1, 100)
	for rarity in odds:
		roll -= odds[rarity]
		if roll <= 0:
			return rarity
	return Ability.Rarity.COMMON

## One the player hasn't seen this run, while there are any
func next_event() -> RandomEvent:
	var options := RandomEvent.all().filter(func(e: RandomEvent) -> bool: return e.can_happen())
	var unseen := options.filter(func(e: RandomEvent) -> bool: return not seen_events.has(e.title))
	var event: RandomEvent = (options if unseen.is_empty() else unseen).pick_random()
	seen_events.append(event.title)
	return event

## Returns the player's own copy
func add_move(ability: Ability) -> Ability:
	var copy := ability.duplicate() as Ability
	inventory.append(copy)
	return copy

## What a move turns into. It's an attack if the player would have none without it, as they couldn't fight.
func random_other_move(ability: Ability) -> Ability:
	var base_name := ability.ability_name.trim_suffix("+")
	var is_attack := func(a: Ability) -> bool: return not a.is_passive()
	var has_attack := owned_moves().any(func(a: Ability) -> bool: return a != ability and is_attack.call(a))
	var options := all_moves().filter(func(a: Ability) -> bool: return a.ability_name != base_name and (has_attack or is_attack.call(a)))
	return (options.pick_random() as Ability).duplicate()

func upgradable_moves() -> Array[Ability]:
	return owned_moves().filter(func(a: Ability) -> bool: return a.can_upgrade())

func upgrade_move(ability: Ability) -> void:
	replace_move(ability, ability.upgraded())

## Puts the new move where the old one was
func replace_move(old: Ability, new: Ability) -> void:
	var lists: Array = chains.map(func(chain: Chain) -> Array: return chain.abilities) + [inventory]
	for list: Array in lists:
		var index := list.find(old)
		if index != -1:
			list[index] = new

func owned_moves() -> Array[Ability]:
	return chain_moves() + inventory

func chain_moves() -> Array[Ability]:
	var moves: Array[Ability] = []
	for chain in chains:
		moves.append_array(chain.abilities)
	return moves
