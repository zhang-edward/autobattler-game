class_name Run
extends RefCounted

## Everything that lasts from one encounter to the next. Gone when the player
## loses or wins.

# TUNE
const MAX_HEALTH := 200
const LIBRARY_LIMIT := 20
const REWARD_OPTIONS := 3
const ELITE_HEAL := 40
const CAMPFIRE_HEAL := 80
const ABILITIES_PATH := "res://abilities/"
const STARTING_MOVES: Array[String] = ["armored_jab", "light_kick", "uppercut"]

static var _current: Run

var health := MAX_HEALTH
## The moves the player owns, one copy of each
var library: Array[Ability] = []
## The moves they take into the next fight, in order. Kept between fights.
var sequence: Array[Ability] = []
var map := RunMap.new()
## The encounter being set up or fought
var node: MapNode
## The last node finished, or null at the start
var last_cleared: MapNode
var fights_won := 0
## Set when it's not a real run but a test (see BossTest): the scene fights go back to.
var debug_scene := ""
## How the test fights went, newest first
var debug_results: Array[Dictionary] = []

func _init() -> void:
	for move_name in STARTING_MOVES:
		library.append(load(ABILITIES_PATH + move_name + ".tres"))

static func current() -> Run:
	if _current == null:
		_current = Run.new()
	return _current

static func start_new() -> void:
	_current = Run.new()

## Owns every move, for trying out fights
static func start_debug(scene: String) -> void:
	_current = Run.new()
	_current.debug_scene = scene
	_current.library = all_moves()

static func all_moves() -> Array[Ability]:
	var moves: Array[Ability] = []
	for file in ResourceLoader.list_directory(ABILITIES_PATH):
		if file.ends_with(".tres"):
			moves.append(load(ABILITIES_PATH + file) as Ability)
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
		health = mini(health + ELITE_HEAL, MAX_HEALTH)
	node.is_cleared = true
	last_cleared = node
	if not node.is_campfire:
		fights_won += 1

func rest(campfire: MapNode) -> void:
	node = campfire
	clear_node(mini(health + CAMPFIRE_HEAL, MAX_HEALTH))

func is_won() -> bool:
	return last_cleared != null and last_cleared.next.is_empty()

## Moves the player doesn't own yet
func reward_options() -> Array[Ability]:
	var options := all_moves().filter(func(a: Ability) -> bool: return not library.has(a))
	options.shuffle()
	return options.slice(0, REWARD_OPTIONS)

func is_library_full() -> bool:
	return library.size() >= LIBRARY_LIMIT

## `replaced` leaves the library, and the sequence if it's in there
func add_move(ability: Ability, replaced: Ability = null) -> void:
	if replaced != null:
		library.erase(replaced)
		sequence.erase(replaced)
	library.append(ability)
