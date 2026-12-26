class_name HitConfig
extends Resource

enum Kind {
	STRIKE,
	PROJECTILE,
	## A super move's hit. Can't be blocked.
	SUPER,
	## Can't be blocked. Throws the target toward their nearest side wall.
	GRAB,
}

@export var kind: Kind = Kind.STRIKE
@export var damage: int = 10
# Airborne knockback. X is sideways speed. Y is vertical speed: negative goes up, 0 falls back to JUGGLE_LAUNCH.
@export var launch: Vector2 = Vector2(100.0, 0.0)
# Grounded knockback speed, for hitstun and blocked hits
@export var pushback: float = HurtState.BASE_KNOCKBACK
## Interrupts the target and holds them for `hitstun`. Other hits only do damage.
@export var staggers := false
## Sends the target flying into a ragdoll instead of ordinary hitstun.
@export var knocks_down := false
@export var hitstop: float = Hitstop.DEFAULT_DURATION
## How long a grounded hit that staggers stuns (and a blocked hit holds the blocker in
## blockstun). A fixed amount per move, balanced against its damage and
## lag: the move's recovery plus a small edge that shrinks as damage grows
## (see balanced_hitstun), so a hit leaves the attacker just ahead.
@export var hitstun: float = HurtState.HITSTUN_SECONDS
## A grab that Grab Break can't answer (a rank IV Grab, Mastery).
@export var unbreakable := false

# TUNE: the edge a hit gives the attacker past their own recovery: this
# much, less HITSTUN_EDGE_PER_DAMAGE per point of damage, within
# HITSTUN_EDGE_RANGE. Light hits leave time to follow up; heavy hits barely
# leave the attacker ahead.
const HITSTUN_EDGE := 0.25
const HITSTUN_EDGE_PER_DAMAGE := 0.01
const HITSTUN_EDGE_RANGE := Vector2(0.05, 0.2)


## The hitstun a move's hit should have (the values set on each move):
## its recovery plus the damage-scaled edge, to the nearest 0.05 s.
static func balanced_hitstun(damage_: int, recovery: float) -> float:
	var edge := clampf(HITSTUN_EDGE - HITSTUN_EDGE_PER_DAMAGE * damage_, HITSTUN_EDGE_RANGE.x, HITSTUN_EDGE_RANGE.y)
	return snappedf(recovery + edge, 0.05)


static func create(
	damage_: int,
	launch_: Vector2 = Vector2(100.0, 0.0),
	knocks_down_ := false,
	hitstop_: float = Hitstop.DEFAULT_DURATION,
	kind_: Kind = Kind.STRIKE
) -> HitConfig:
	var hit := HitConfig.new()
	hit.damage = damage_
	hit.launch = launch_
	hit.knocks_down = knocks_down_
	hit.hitstop = hitstop_
	hit.kind = kind_
	return hit
