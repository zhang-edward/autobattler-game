class_name HitConfig
extends Resource

enum Kind {
	STRIKE,
	PROJECTILE,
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
## blockstun).
@export var hitstun: float = HurtState.HITSTUN_SECONDS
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
