class_name TeamLoadout
extends Resource

## A skirmish runner roster: the lead first, then the bench.

const SAVE_DIR := "res://debug/loadouts/teams/"

@export var team_name := ""
@export var fighters: Array[FighterLoadout] = []

static func saved_names() -> PackedStringArray:
	return names_in(SAVE_DIR)

static func load_named(name: String) -> TeamLoadout:
	var loaded := ResourceLoader.load(SAVE_DIR + name + ".tres", "", ResourceLoader.CACHE_MODE_REPLACE) as TeamLoadout
	return loaded.copy() if loaded != null else null

## The .tres files in `dir`, without the extension
static func names_in(dir: String) -> PackedStringArray:
	var names := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return names
	for file_name in ResourceLoader.list_directory(dir):
		if file_name.ends_with(".tres"):
			names.append(file_name.get_basename())
	return names

func save_as(name: String) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var saved := copy()
	saved.team_name = name
	return ResourceSaver.save(saved, SAVE_DIR + name.validate_filename() + ".tres")

func copy() -> TeamLoadout:
	var c := TeamLoadout.new()
	c.team_name = team_name
	for fighter in fighters:
		c.fighters.append(fighter.copy())
	return c
