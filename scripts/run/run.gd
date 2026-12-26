class_name Run
extends RefCounted

## Everything that lasts from one encounter to the next. Gone when the player
## loses or wins.

# TUNE
const MAX_HEALTH := 200
const MAX_FATIGUE := 40
const REWARD_OPTIONS := 3
## A reward after the first fight, then after every this many
const FIGHTS_PER_REWARD := 2
const ELITE_HEAL := 40
const CAMPFIRE_HEAL := 80
const ABILITIES_PATH := "res://abilities/"
const REWARD_FOLDERS: Array[String] = ["", "sequence/"]
## A run starts with some of these, at random
const BASIC_MOVES: Array[String] = ["jab", "sequence/breather", "uppercut", "air_jab", "dash_kick"]
const STARTING_BASICS := 3
## Only enemies and the league still use these.
const CUT_MOVES: Array[String] = [
	"light_kick", "air_jab_2", "body_blow", "overhead_throw", "hammer_throw", "web_line",
	"jab_kick", "dive_kick", "drop_kick", "side_kick", "repulse", "shield_toss", "fireball", "triple_shot", "energy_blast_default",
]
## A run also starts with one of these. One of the rewards is always a move that
## goes well with it.
const STARTING_SPECIALS := {
	"sequence/snowball": ["rapid_jab_default", "air_jab", "sequence/lead_jab"],
	"big_punch": ["rapid_jab_default", "dash_kick", "sequence/lead_jab", "sequence/snowball"],
}

static var _current: Run

var started_at := Time.get_datetime_string_from_system(false, true)
var health := MAX_HEALTH
## Every move the player has, in order. Each copy of a move is its own resource.
var sequence: Array[Ability] = []
## The moves to pick from in a test. Empty in a real run.
var library: Array[Ability] = []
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
var _good_rewards: Array[Ability] = []

func _init() -> void:
	var special: String = STARTING_SPECIALS.keys().pick_random()
	var basics := BASIC_MOVES.duplicate()
	basics.shuffle()
	for move_name: String in basics.slice(0, STARTING_BASICS) + [special]:
		add_move(_load_move(move_name))
	for move_name in STARTING_SPECIALS[special]:
		_good_rewards.append(_load_move(move_name))

static func _load_move(move_name: String) -> Ability:
	return load(ABILITIES_PATH + move_name + ".tres")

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
	_current.sequence.clear()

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
		health = mini(health + ELITE_HEAL, MAX_HEALTH)
	node.is_cleared = true
	last_cleared = node
	if not node.is_campfire:
		fights_won += 1

func has_reward() -> bool:
	return (fights_won - 1) % FIGHTS_PER_REWARD == 0

func is_won() -> bool:
	return last_cleared != null and last_cleared.next.is_empty()

## Different moves, which the player may already own
func reward_options() -> Array[Ability]:
	var options := all_moves()
	options.shuffle()
	var good := options.filter(func(a: Ability) -> bool: return _good_rewards.has(a))
	options.erase(good[0])
	options.push_front(good[0])
	options = options.slice(0, REWARD_OPTIONS)
	options.shuffle()
	return options

func add_move(ability: Ability) -> void:
	sequence.append(ability.duplicate())
