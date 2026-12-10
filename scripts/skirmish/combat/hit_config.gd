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
@export var damage: int = 50
# Extra damage for each hit the target has already taken in the current combo
@export var damage_per_combo_hit: int = 0
# Airborne knockback. X is sideways speed. Y is vertical speed: negative goes up, 0 falls back to JUGGLE_LAUNCH.
@export var launch: Vector2 = Vector2(100.0, 0.0)
# Grounded knockback speed, for hitstun and blocked hits
@export var pushback: float = HurtState.BASE_KNOCKBACK
# Ragdoll the target instead of putting it in ordinary hitstun
@export var is_launcher: bool = false
@export var hitstop: float = Hitstop.DEFAULT_DURATION
@export var base_hitstun: float = HurtState.HITSTUN_SECONDS
# Status to apply / how many stacks
@export var status: Status
@export var status_stacks := 0
## Blocked hits fill the target's pressure bar by damage times this
@export var pressure_scale := 1.0
## Extra damage while the target's team is in a Pressure Break
@export var damage_vs_broken := 0
## Uses up all of the target's stacks of this status. Each stack adds launch_per_consumed_stack to the launch.
@export var consumes: Status
@export var launch_per_consumed_stack := Vector2.ZERO

static func create(
	damage_: int,
	launch_: Vector2 = Vector2(100.0, 0.0),
	is_launcher_: bool = false,
	hitstop_: float = Hitstop.DEFAULT_DURATION,
	kind_: Kind = Kind.STRIKE
) -> HitConfig:
	var hit := HitConfig.new()
	hit.damage = damage_
	hit.launch = launch_
	hit.is_launcher = is_launcher_
	hit.hitstop = hitstop_
	hit.kind = kind_
	return hit
