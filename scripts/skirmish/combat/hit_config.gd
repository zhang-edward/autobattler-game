class_name HitConfig
extends Resource

enum Kind {
	STRIKE,
	PROJECTILE,
	## Can't be blocked. Holds the target.
	GRAB,
}

## What a hit can do to a fighter, on top of damage. Each one interrupts their chain.
enum Status {
	NONE,
	## They can't act for `hitstun`
	STAGGER,
	## Thrown up by `launch`, until they land
	AIRBORNE,
	## On the floor for `knockdown_seconds`
	KNOCKDOWN,
}

@export var kind: Kind = Kind.STRIKE
## Goes through a block, as grabs always do. A shell still stops it.
@export var ignores_block := false
@export var damage: int = 10
# Only for someone who goes airborne or already is. X is sideways speed. Y is vertical speed: negative goes up, 0 falls back to JUGGLE_LAUNCH.
@export var launch: Vector2 = Vector2(100.0, 0.0)
# Grounded knockback speed, for hitstun and blocked hits
@export var pushback: float = HurtState.BASE_KNOCKBACK
## Every hit that isn't blocked causes it
@export var state: Status = Status.NONE
@export var hitstop: float = Hitstop.DEFAULT_DURATION
@export var hitstun: float = HurtState.HITSTUN_SECONDS
@export var knockdown_seconds: float = KnockdownState.SECONDS

static func create(
	damage_: int,
	launch_: Vector2 = Vector2(100.0, 0.0),
	hitstop_: float = Hitstop.DEFAULT_DURATION,
	kind_: Kind = Kind.STRIKE
) -> HitConfig:
	var hit := HitConfig.new()
	hit.damage = damage_
	hit.launch = launch_
	hit.hitstop = hitstop_
	hit.kind = kind_
	return hit

## How long its state lasts. For AIRBORNE, from the floor and back to it.
func state_seconds() -> float:
	match state:
		Status.STAGGER:
			return hitstun
		Status.AIRBORNE:
			return 2.0 * absf(launch.y) / SkirmishEntity.GRAVITY
		Status.KNOCKDOWN:
			return knockdown_seconds
	return 0.0

func add_state_seconds(seconds: float) -> void:
	match state:
		Status.STAGGER:
			hitstun += seconds
		Status.AIRBORNE:
			launch.y -= seconds * SkirmishEntity.GRAVITY * 0.5
		Status.KNOCKDOWN:
			knockdown_seconds += seconds

## "Knockdown 1.5s". Empty if it has none.
func get_state_text() -> String:
	return "" if state == Status.NONE else "%s %s" % [get_state_name(), AbilityCard.seconds(snappedf(state_seconds(), 0.01))]

func get_state_name() -> String:
	return Status.keys()[state].capitalize()
