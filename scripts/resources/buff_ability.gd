class_name BuffAbility
extends Ability

@export var status: Status
@export var status_stacks := 0

func get_description() -> String:
	return "Tag-out.\nGive the hero tagging in %d %s.\n\n%s" % [status_stacks, status.status_name, status.get_description()]
