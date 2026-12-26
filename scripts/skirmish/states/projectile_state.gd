class_name ProjectileState
extends AbilityState

const PROJECTILE_SCENE := preload("res://prefabs/projectile.tscn")
const SPAWN_OFFSET_X := 50.0 * SkirmishEntity.BODY_SCALE

var projectile_ability: ProjectileAbility
var _target: SkirmishEntity
var _released := 0
var _since_active := 0.0

func init(ability_: Ability) -> void:
	super.init(ability_)
	projectile_ability = ability as ProjectileAbility

func enter(msg := {}) -> void:
	_target = msg.get("target")
	super.enter(msg)

func can_cancel_into(_other: Ability) -> bool:
	return true

func _active_entered() -> void:
	phase_timer = maxf(projectile_ability.active_duration, projectile_ability.burst_interval * (projectile_ability.count - 1))
	_apply_velocity(projectile_ability.velocity)
	e.rig.anim_player.play_section_with_markers(ability.anim, "active", "recovery")
	_released = 0
	_since_active = 0.0
	_release_due()
	hit_connected = true
	e.brain.ability_landed(ability)

func _active_update(delta: float) -> void:
	e.absolute_velocity *= 1.0 - projectile_ability.friction
	phase_timer -= delta
	_since_active += delta
	_release_due()
	if phase_timer <= 0.0:
		_enter_phase(Phase.RECOVERY)

func _release_due() -> void:
	while _released < projectile_ability.count and _released * projectile_ability.burst_interval <= _since_active:
		_release(_power(projectile_ability.projectile.hit), e.move_use)
		if e.brain.hits_twice():
			get_tree().create_timer(SECOND_HIT_DELAY, true, true).timeout.connect(_release.bind(_power(projectile_ability.projectile.hit), e.move_use, true))
		_released += 1

func _release(power: float, use: int, is_second_hit := false) -> void:
	var pos := e.position + Vector2(e.facing() * SPAWN_OFFSET_X, 0.0)
	if projectile_ability.spawn_point == ProjectileAbility.SpawnPoint.TARGET:
		pos = _target.position if is_instance_valid(_target) else e.position + Vector2(e.facing() * ability.ability_range, 0.0)
	var projectile := PROJECTILE_SCENE.instantiate() as Projectile
	e.get_parent().add_child(projectile)
	projectile.init(projectile_ability.projectile, e, pos, e.facing(), ability.hit_smear_ramp, ability.attack_type, power,
		Mastery.projectile_speed(e.entity_config.rank_for(ability)))
	projectile.use = use
	projectile.is_second_hit = is_second_hit
	if not e.is_helping:
		projectile.mastery_key = Mastery.move_key(ability)
