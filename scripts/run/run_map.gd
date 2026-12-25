class_name RunMap
extends RefCounted

## Branching paths from the first floor to a campfire and then the act's boss.
## The rest are fights in waves, elites and more campfires. There's always a
## path around an elite.

const FLOORS := 9
const CAMPFIRE_FLOOR := FLOORS - 2
const LANES := 4
const PATHS := 5
const MIN_ELITES := 2
const MAX_ELITES := 3
# Besides the one before the boss
const CAMPFIRES := 2
const CAMPFIRE_FLOORS: Array[int] = [4, 5, 6]

# TUNE: [first floor, last floor, waves of enemies by file name in enemies/]
const ENCOUNTERS := [
	[1, 2, [{"brawler": 1}, {"brawler": 2}]],
	[1, 3, [{"swarm": 2}, {"swarm": 3}]],
	[1, 3, [{"brawler": 1}, {"thorns": 1, "brawler": 1}]],
	[1, 3, [{"swarm": 2}, {"armored": 1}]],
	[2, 3, [{"thorns": 1}, {"swarm": 2}]],
	[4, 5, [{"brawler": 2}, {"brawler": 2}, {"armored": 1}]],
	[4, 6, [{"swarm": 3}, {"swarm": 3}, {"armored": 1}]],
	[4, 6, [{"thorns": 1}, {"brawler": 2}, {"thorns": 1, "brawler": 1}]],
	[4, 6, [{"armored": 1}, {"brawler": 2}, {"armored": 1}]],
	[4, 7, [{"swarm": 3}, {"swarm": 4}, {"swarm": 4}]],
	[5, 7, [{"brawler": 2}, {"thorns": 1}, {"armored": 1, "brawler": 1}]],
	[6, 7, [{"brawler": 2}, {"swarm": 3}, {"berserker": 1}]],
	[6, 7, [{"armored": 1}, {"brawler": 2}, {"warden": 1}]],
	[6, 7, [{"swarm": 3}, {"thorns": 1}, {"regenerator": 1, "swarm": 2}]],
]
const ELITE_ENCOUNTERS := [
	[3, 7, {"juggernaut": 1}],
	[3, 7, {"mirror": 1}],
	[3, 7, {"hive": 1}],
	[5, 7, {"champion": 1}],
]
const FIRST_ELITE_FLOOR := 3
const BOSSES: Array[String] = ["titan", "stormcaller", "warlord"]

var floors: Array[Array] = []

func _init() -> void:
	var elites: Array[MapNode] = []
	var campfires: Array[MapNode] = []
	while elites.size() < MIN_ELITES or campfires.size() < CAMPFIRES:
		floors.clear()
		for i in FLOORS:
			floors.append([])
		_add_paths()
		elites = _pick_elites()
		campfires = _pick_campfires(elites)
	for floor_nodes in floors.slice(0, CAMPFIRE_FLOOR):
		floor_nodes.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.lane < b.lane)
		_add_enemies(floor_nodes.filter(func(n: MapNode) -> bool: return not elites.has(n) and not n.is_campfire))
	_add_elites(elites)
	floors[CAMPFIRE_FLOOR][0].is_campfire = true
	_fill(floors[-1][0], [{BOSSES.pick_random(): 1}])

# Each one different, starting with the first since it has the fewest options
func _add_elites(elites: Array[MapNode]) -> void:
	elites.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.floor_index < b.floor_index)
	var options := ELITE_ENCOUNTERS.duplicate()
	options.shuffle()
	for node in elites:
		var encounter: Array = options.filter(func(o: Array) -> bool: return o[0] <= node.floor_index + 1).front()
		options.erase(encounter)
		_fill(node, [encounter[2]])

# Only where every node leading to it also leads somewhere else, and never two in a row
func _pick_elites() -> Array[MapNode]:
	var elites: Array[MapNode] = []
	var candidates: Array = floors.slice(FIRST_ELITE_FLOOR - 1, CAMPFIRE_FLOOR).reduce(func(all: Array, nodes: Array) -> Array: return all + nodes, [])
	candidates.shuffle()
	for node: MapNode in candidates:
		if elites.size() == MAX_ELITES:
			break
		var parents: Array = floors[node.floor_index - 1].filter(func(n: MapNode) -> bool: return n.next.has(node))
		if node.next.any(func(n: MapNode) -> bool: return elites.has(n)):
			continue
		if parents.all(func(parent: MapNode) -> bool:
				return not elites.has(parent) and parent.next.any(func(n: MapNode) -> bool: return n != node and not elites.has(n))):
			elites.append(node)
	return elites

# Never two in a row
func _pick_campfires(elites: Array[MapNode]) -> Array[MapNode]:
	var campfires: Array[MapNode] = []
	var candidates: Array = CAMPFIRE_FLOORS.reduce(func(all: Array, floor_number: int) -> Array: return all + floors[floor_number - 1], [])
	candidates.shuffle()
	for node: MapNode in candidates:
		if campfires.size() == CAMPFIRES:
			break
		if elites.has(node) or campfires.any(func(c: MapNode) -> bool: return c.next.has(node) or node.next.has(c)):
			continue
		node.is_campfire = true
		campfires.append(node)
	return campfires

func _add_paths() -> void:
	var campfire := MapNode.new(CAMPFIRE_FLOOR, (LANES - 1) * 0.5)
	floors[CAMPFIRE_FLOOR].append(campfire)
	var boss := MapNode.new(FLOORS - 1, campfire.lane)
	floors[-1].append(boss)
	campfire.next.append(boss)
	var starts := range(LANES)
	starts.shuffle()
	for path in PATHS:
		# The first paths start apart, so there's always a choice
		var node := _node_at(0, starts[path % LANES] if path < 3 else randi_range(0, LANES - 1))
		for i in range(1, CAMPFIRE_FLOOR):
			var lane := clampi(int(node.lane) + randi_range(-1, 1), 0, LANES - 1)
			if _crosses(node, lane):
				lane = int(node.lane)
			var following := _node_at(i, lane)
			if not node.next.has(following):
				node.next.append(following)
			node = following
		if not node.next.has(campfire):
			node.next.append(campfire)

func _node_at(floor_index: int, lane: int) -> MapNode:
	for node: MapNode in floors[floor_index]:
		if int(node.lane) == lane:
			return node
	var node := MapNode.new(floor_index, lane)
	floors[floor_index].append(node)
	return node

# Whether a path from `from` to `lane` would cross one already there
func _crosses(from: MapNode, lane: int) -> bool:
	for node: MapNode in floors[from.floor_index]:
		if int(node.lane) == lane and lane != int(from.lane):
			return node.next.any(func(n: MapNode) -> bool: return int(n.lane) == int(from.lane))
	return false

# Nodes on the same floor get different encounters while there are enough
func _add_enemies(floor_nodes: Array) -> void:
	var options: Array = []
	for node: MapNode in floor_nodes:
		if options.is_empty():
			options = ENCOUNTERS.filter(func(e: Array) -> bool: return e[0] <= node.floor_index + 1 and node.floor_index + 1 <= e[1])
			options.shuffle()
		_fill(node, options.pop_back()[2])

func _fill(node: MapNode, waves: Array) -> void:
	for wave: Dictionary in waves:
		var enemies: Array[EnemyType] = []
		for enemy_name in wave:
			for i in wave[enemy_name]:
				enemies.append(load("res://enemies/%s.tres" % enemy_name))
		node.waves.append(enemies)
