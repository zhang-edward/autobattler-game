class_name ReactionAbility
extends Resource

## A benched hero's automatic move, set off by something done to the
## teammate on the field. Only the first support's reaction works
## (Skirmish.REACTION_SLOT), and it has its
## own cooldown. The benched hero dashes in, answers, and dashes back out (see
## ReactionState). They can't be hit while reacting. The answer cancels the
## hit that set it off (a wall slam isn't cancelled: the answer comes right
## after the impact).

enum Trigger {
	## The teammate is hit by an Aerial move.
	AERIAL_HIT,
	## The teammate is knocked into the air (not by a grab).
	LAUNCH,
	## The teammate is slammed into a wall.
	WALL_SLAM,
	## The teammate is grabbed.
	GRAB,
	## A projectile reaches the teammate, blocked or not.
	PROJECTILE,
	## The teammate takes the `combo_hits`th hit of a combo.
	COMBO,
}

enum Answer {
	## Hits the target with `hit`.
	STRIKE,
	## Hits the target with `hit` and holds them in its hitstun.
	STUN,
	## Sends the projectile back as the teammate's.
	REFLECT,
}

const TRIGGER_TEXT := {
	Trigger.AERIAL_HIT: "When your lead is hit by an Aerial move",
	Trigger.LAUNCH: "When your lead is knocked into the air",
	Trigger.WALL_SLAM: "When your lead is slammed into a wall",
	Trigger.GRAB: "When your lead is grabbed",
	Trigger.PROJECTILE: "When a projectile reaches your lead",
	Trigger.COMBO: "When your lead takes %d hits in a combo",
}

@export var reaction_name := ""
@export var trigger: Trigger
@export var answer: Answer
@export_multiline var answer_text := ""
@export var cooldown := 5.0
## The COMBO trigger's hit count.
@export var combo_hits := 3
## The answer's hit (STRIKE and STUN). Lands whatever the target is doing:
## reactions can't be blocked.
@export var hit: HitConfig
@export var animation := "male-rig/punch_big"


## e.g. "When your lead is grabbed".
func trigger_text() -> String:
	var when: String = TRIGGER_TEXT[trigger]
	return when % combo_hits if trigger == Trigger.COMBO else when


func get_description() -> String:
	return "%s: %s" % [trigger_text(), answer_text]
