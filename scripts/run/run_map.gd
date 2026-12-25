class_name RunMap
extends RefCounted

## Branching paths from the first floor to one final encounter. Every node is
## a fight for now.

const FLOORS := 8
const LANES := 4
const PATHS := 5

# TUNE: [first floor, last floor, enemies by file name in enemies/]
const ENCOUNTERS := [
	[1, 2, {"brawler": 2}],
	[1, 3, {"swarm": 4}],
	[1, 3, {"thorns": 1, "brawler": 1}],
	[1, 3, {"armored": 1}],
	[3, 5, {"brawler": 3}],
	[3, 5, {"swarm": 3, "armored": 1}],
	[3, 6, {"thorns": 2}],
	[4, 6, {"armored": 1, "brawler": 2}],
	[4, 7, {"swarm": 6}],
	[5, 7, {"brawler": 1, "armored": 1, "thorns": 1}],
	[5, 7, {"armored": 2}],
	[6, 7, {"swarm": 4, "thorns": 1}],
	[8, 8, {"swarm": 3, "armored": 1, "thorns": 1}],
]

var floors: Array[Array] = []

func _init() -> void:
	for i in FLOORS:
		floors.append([])
	_add_paths()
	for floor_nodes in floors:
		floor_nodes.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.lane < b.lane)
		_add_enemies(floor_nodes)

func _add_paths() -> void:
	var final := MapNode.new(FLOORS - 1, (LANES - 1) * 0.5)
	floors[-1].append(final)
	var starts := range(LANES)
	starts.shuffle()
	for path in PATHS:
		# The first paths start apart, so there's always a choice
		var node := _node_at(0, starts[path % LANES] if path < 3 else randi_range(0, LANES - 1))
		for i in range(1, FLOORS - 1):
			var lane := clampi(int(node.lane) + randi_range(-1, 1), 0, LANES - 1)
			if _crosses(node, lane):
				lane = int(node.lane)
			var following := _node_at(i, lane)
			if not node.next.has(following):
				node.next.append(following)
			node = following
		if not node.next.has(final):
			node.next.append(final)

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
		var enemies: Dictionary = options.pop_back()[2]
		for enemy_name in enemies:
			for i in enemies[enemy_name]:
				node.enemies.append(load("res://enemies/%s.tres" % enemy_name))
