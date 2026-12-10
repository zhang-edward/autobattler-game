class_name SkirmishRunnerSetup
extends Resource

## What the skirmish runner had set up last time, restored when it opens.

const SAVE_PATH := "user://skirmish_runner_last.tres"

@export var hero_team: TeamLoadout
@export var villain_team: TeamLoadout
@export var fights := 10

static func load_last() -> SkirmishRunnerSetup:
	if not ResourceLoader.exists(SAVE_PATH):
		return null
	return ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as SkirmishRunnerSetup

func save() -> void:
	ResourceSaver.save(self, SAVE_PATH)
