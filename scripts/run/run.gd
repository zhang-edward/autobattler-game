class_name Run
extends RefCounted

## Everything that lasts from one encounter to the next. Gone when the player
## loses or wins.

# TUNE
const MAX_HEALTH := 200
const LIBRARY_LIMIT := 20
const REWARD_OPTIONS := 3
const ABILITIES_PATH := "res://abilities/"
const STARTING_MOVES: Array[String] = ["jab", "light_kick", "dash_kick", "uppercut", "air_jab_2", "dive_kick"]

static var _current: Run

var health := MAX_HEALTH
## The moves the player owns, one copy of each
var library: Array[Ability] = []
## The moves they take into the next fight, in order. Kept between fights.
var sequence: Array[Ability] = []
var map := RunMap.new()
## The encounter being set up or fought
var node: MapNode
## The last encounter beaten, or null at the start
var last_cleared: MapNode

func _init() -> void:
	for move_name in STARTING_MOVES:
		library.append(load(ABILITIES_PATH + move_name + ".tres"))

static func current() -> Run:
	if _current == null:
		_current = Run.new()
	return _current

static func start_new() -> void:
	_current = Run.new()

func next_nodes() -> Array[MapNode]:
	if last_cleared != null:
		return last_cleared.next
	var starts: Array[MapNode] = []
	starts.assign(map.floors[0])
	return starts

func clear_node(health_left: int) -> void:
	health = health_left
	node.is_cleared = true
	last_cleared = node

func is_won() -> bool:
	return last_cleared != null and last_cleared.next.is_empty()

func encounters_cleared() -> int:
	return 0 if last_cleared == null else last_cleared.floor_index + 1

## Moves the player doesn't own yet
func reward_options() -> Array[Ability]:
	var options: Array[Ability] = []
	for file in ResourceLoader.list_directory(ABILITIES_PATH):
		if file.ends_with(".tres"):
			var ability := load(ABILITIES_PATH + file) as Ability
			if not library.has(ability):
				options.append(ability)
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
