class_name Run
extends RefCounted

# TUNE
const MAX_HEALTH := 200
const MAX_FATIGUE := 40
const REWARD_OPTIONS := 3
## The player gets another chain after winning this many fights
const CHAIN_FIGHTS: Array[int] = [2, 5]
const STARTING_CHAINS := 2
const ELITE_HEAL := 40
const CAMPFIRE_HEAL := 80
const ABILITIES_PATH := "res://abilities/"
const REWARD_FOLDERS: Array[String] = ["", "sequence/"]
## A run starts with some of these, at random
const BASIC_MOVES: Array[String] = ["jab", "sequence/one_two", "sequence/lead_jab", "sequence/warm_up", "uppercut", "air_jab", "sequence/breather"]
const STARTING_BASICS := 3
## Only enemies use these.
const CUT_MOVES: Array[String] = [
	"light_kick", "body_blow", "drop_kick", "repulse", "fireball", "triple_shot", "energy_blast_default",
	"enemy_grab",
]
const STARTING_SPECIALS: Array[String] = ["big_punch", "dash_kick", "sequence/haymaker", "sequence/piledriver"]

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
	for i in CHAIN_FIGHTS.size():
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
		health = mini(health + ELITE_HEAL, MAX_HEALTH)
	node.is_cleared = true
	last_cleared = node
	if not node.is_campfire:
		fights_won += 1
		if CHAIN_FIGHTS.has(fights_won):
			chains.append(Chain.new())

func is_won() -> bool:
	return last_cleared != null and last_cleared.next.is_empty()

## Different moves, which the player may already own
func reward_options() -> Array[Ability]:
	var options := all_moves()
	options.shuffle()
	return options.slice(0, REWARD_OPTIONS)

func add_move(ability: Ability) -> void:
	inventory.append(ability.duplicate())

func upgradable_moves() -> Array[Ability]:
	return (chain_moves() + inventory).filter(func(a: Ability) -> bool: return a.can_upgrade())

## Puts the upgraded move where the old one was
func upgrade_move(ability: Ability) -> void:
	var lists: Array = chains.map(func(chain: Chain) -> Array: return chain.abilities) + [inventory]
	for list: Array in lists:
		var index := list.find(ability)
		if index != -1:
			list[index] = ability.upgraded()

func chain_moves() -> Array[Ability]:
	var moves: Array[Ability] = []
	for chain in chains:
		moves.append_array(chain.abilities)
	return moves
