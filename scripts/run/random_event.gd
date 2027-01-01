class_name RandomEvent
extends RefCounted

## A choice between a big option with a cost or a risk, and a small, safe one

var title: String
var options: Array[EventOption] = []

func _init(title_: String, big: EventOption, small: EventOption) -> void:
	title = title_
	options = [big, small]

# TUNE
static func all() -> Array[RandomEvent]:
	return [
		RandomEvent.new("Unstable Serum",
			EventOption.new("Upgrade 2 moves", EventOption.Change.UPGRADE, 2, false, 60),
			EventOption.new("Upgrade a random move", EventOption.Change.UPGRADE, 1, true)),
		RandomEvent.new("Cloning Lab",
			EventOption.new("Copy a move", EventOption.Change.COPY, 1, false, 40),
			EventOption.new("Copy a random move", EventOption.Change.COPY, 1, true)),
		RandomEvent.new("Glowing Meteor",
			EventOption.new("Turn all your moves into random upgraded moves", EventOption.Change.TRANSFORM_UPGRADED, EventOption.ALL_MOVES, true),
			EventOption.new("Turn a move into a random move", EventOption.Change.TRANSFORM, 1, false)),
		RandomEvent.new("Combat Simulator",
			EventOption.new("+1 chain", EventOption.Change.ADD_CHAIN, 0, true, 80),
			EventOption.new("Upgrade a random move", EventOption.Change.UPGRADE, 1, true)),
	]

func can_happen() -> bool:
	return options.any(func(option: EventOption) -> bool: return option.can_choose())
