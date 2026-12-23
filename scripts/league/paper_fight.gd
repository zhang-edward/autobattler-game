class_name PaperFight
extends RefCounted

## A skirmish round played out on paper, for matches nobody watches (see
## QuickSim). Instant: no physics, animation or AI nodes.
##
## It follows the real fight's rules and reads the real numbers (Skirmish,
## SkirmishEntity, the AI brain and the move resources):
##   - each hero's own moves: damage, startup, recovery, cooldowns, launches,
##     combo cancels, which targets they can hit, knockdown chances
##   - each move's hitstun and attack type
##   - the shared team health and super meter, the lead's poise bar,
##     supers by power type, the 90 second clock and overtime
##   - health and poise by archetype (CombatStats)
##   - the supports' assists, and the first support's reaction
## What it leaves out is movement: spacing, walking in, whiffs, the AI's
## positioning. Those are folded into the knobs marked TUNE, set by
## comparing against real fights (PaperFightCheck).
##
## A round is a series of exchanges. Each side picks a ready opener; the one
## that would land first attacks (an opponent still recovering, stunned or
## knocked down is quicker to hit, so punishes and pressure fall out of
## that). Every hit is blocked unless the defender is in the air or their
## guard is broken, or the hit can't be blocked. After each hit the attacker cancels into a
## ready combo move if one can still reach and hit the defender in their
## current state; if the defender gets free long enough before the next hit
## lands, they counter instead. Time moves on by the moves' real durations,
## so cooldowns, the clock and poise all play out.

enum Side { A, B }

# ----- TUNE knobs (movement the paper fight doesn't model) -----

# TUNE: seconds both sides spend spacing and walking in before one commits,
# when neither is open to attack.
const NEUTRAL_SECONDS := Vector2(0.4, 1.4)
# TUNE: random seconds added to each side's time-to-hit when working out who
# lands first. Bigger means raw speed matters less.
const INITIATIVE_JITTER := 0.35
# TUNE: how far a projectile flies before hitting (the AI fires from 250-500).
const PROJECTILE_DISTANCE := Vector2(260.0, 420.0)
# TUNE: distance behind the defender to the wall when an exchange starts,
# and the room they have again after bouncing off it.
const WALL_DISTANCE := Vector2(1000.0, 3200.0)
const WALL_REBOUND_ROOM := 900.0
# TUNE: chance an opener thrown from neutral misses (the target stepped out
# of it, or it went out early). The thrower recovers with nothing hit, and
# a slow move left hanging gets punished.
const WHIFF_CHANCE := 0.2
# TUNE: a defender free this many times their fastest opener's time before
# the next hit lands counters instead of taking it.
const COUNTER_MARGIN := 1.0
# TUNE: chance an attacking super connects, by power type.
const SUPER_HIT_CHANCE := {
	Hero.PowerType.ELEMENTAL: 0.9,
	Hero.PowerType.PHYSICAL: 0.85,
	Hero.PowerType.PSYCHIC: 1.0,
}

# ----- copied from the fight (exported values, so not readable as consts) -----

# RagdollState: bounces and sliding after a launch.
const MIN_BOUNCE_SPEED := 300.0
const FLOOR_RESTITUTION := 0.65
const FLOOR_SKID_RETENTION := 0.8
const AIR_DRAG := 40.0
const GROUND_FRICTION := 800.0
const RECOVERING_SECONDS := 0.5
const MIN_WALL_BOUNCE_SPEED := 200.0
const WALL_RESTITUTION := 0.6
const WALL_DAMAGE_PER_SPEED := 0.02

# Skirmish.time_limit: a round's clock.
const ROUND_SECONDS := 90.0

# HurtState/BlockState: a grounded hit or block pushes the defender back at
# the hit's pushback speed, losing 10% a frame, so they slide pushback / 6
# pixels. That's what makes the later jabs of a Rapid Jab miss.
const PUSHBACK_DISTANCE_SCALE := 1.0 / 6.0

# Time step for bars and the clock.
const TICK := 0.25
# Safety net against a round that never ends.
const MAX_EXCHANGES := 3000


## One round's outcome, with each hero's numbers for the box score.
class RoundResult:
	extends RefCounted

	## Side.A or Side.B.
	var winner := 0
	var seconds := 0.0
	var ended_on_time := false
	var exchanges := 0
	## One Fighter per hero in both lineups (hero, side, dealt, taken,
	## healing, best_combo, played).
	var fighters: Array = []
	## Per side, for checking the model: "hits", "blocked", "guard_breaks",
	## "supers", "wall_damage", "counters".
	var counts: Array = [{}, {}]


class Fighter:
	extends RefCounted

	var hero: Hero
	var config: EntityConfig
	var side: int
	var order := 0
	var moves: Array[Ability] = []
	var power_type: Hero.PowerType
	var exhausted_seconds := 0.0
	var downed_seconds := 0.0

	## Ability -> fight time it's off cooldown.
	var ready_at := {}
	var power_up_until := -1.0

	## Can't start a move before this (recovery, hitstun, getting up).
	var busy_until := 0.0
	## In hitstun or blockstun until.
	var stun_until := 0.0
	## Knocked into the air (ragdolling) until.
	var air_until := -1.0
	## Guard broken: lying down until, and can't block until.
	var downed_until := -1.0
	var exhausted_until := -1.0
	var poise: PoiseBar
	var combo := 0
	## The opposing support whose hit set up the combo they're in, if any.
	var set_up_by: EntityConfig
	## Stagger built up (CombatStats), as of stagger_at.
	var stagger := 0.0
	var stagger_at := 0.0

	var is_active := false
	var played := false
	## Supports: when they next come in for their assist, and when their
	## reaction is ready.
	var assist_at := 0.0
	var reaction_ready_at := 0.0

	var dealt := 0
	var taken := 0
	var healing := 0
	var best_combo := 0


class Squad:
	extends RefCounted

	var side: int
	var fighters: Array[Fighter] = []
	var active: Fighter
	var health: TeamHealth
	var meter: SuperMeter


var _rng: RandomNumberGenerator
var _t := 0.0
var _squads: Array[Squad] = []
var _finished := false
var _winner: int = Side.A
var _overtime := false
var _ended_on_time := false
var _exchanges := 0
var _counts: Array = [{}, {}]
## Distance between the two fighters on the field, as a straight line from
## _gap_from (at _gap_t0) to _gap_to (at _gap_t1) while someone flies.
var _gap_from := 200.0
var _gap_to := 200.0
var _gap_t0 := 0.0
var _gap_t1 := 0.0
## Room behind the defender before the wall.
var _wall := 800.0


## Plays one round between two lineups (lead first, then supports).
static func play_round(lineup_a: Array[Hero], lineup_b: Array[Hero], rng: RandomNumberGenerator) -> RoundResult:
	return PaperFight.new()._play(lineup_a, lineup_b, rng)


func _play(lineup_a: Array[Hero], lineup_b: Array[Hero], rng: RandomNumberGenerator) -> RoundResult:
	_rng = rng
	_squads = [_make_squad(Side.A, lineup_a), _make_squad(Side.B, lineup_b)]
	while not _finished and _exchanges < MAX_EXCHANGES:
		_exchanges += 1
		_step()
	if not _finished:
		_time_up(true)
	var result := RoundResult.new()
	result.winner = _winner
	result.seconds = _t
	result.ended_on_time = _ended_on_time
	result.exchanges = _exchanges
	result.counts = _counts
	for squad in _squads:
		result.fighters.append_array(squad.fighters)
	return result


func _make_squad(side: int, lineup: Array[Hero]) -> Squad:
	var squad := Squad.new()
	squad.side = side
	var total_health := 0
	for i in lineup.size():
		var hero := lineup[i]
		var f := Fighter.new()
		f.hero = hero
		f.config = EntityConfig.from_hero(hero)
		f.poise = PoiseBar.create(f.config.max_poise(), SkirmishEntity.POISE_RECOVERY_RATE)
		f.assist_at = _rng.randf_range(Skirmish.AI_ASSIST_WAIT.x, Skirmish.AI_ASSIST_WAIT.y)
		f.side = side
		f.order = i
		for m in hero.moves:
			if m != null:
				f.moves.append(m)
		f.power_type = hero.power_type
		f.exhausted_seconds = SkirmishEntity.EXHAUSTED_SECONDS
		f.downed_seconds = SkirmishEntity.EXHAUSTED_DOWNED_SECONDS
		total_health += f.config.get_max_health()
		squad.fighters.append(f)
	squad.health = TeamHealth.create(total_health)
	squad.meter = SuperMeter.new()
	if not squad.fighters.is_empty():
		squad.active = squad.fighters[0]
		squad.active.is_active = true
		squad.active.played = true
	return squad


func _count(side: int, key: String, amount := 1) -> void:
	_counts[side][key] = _counts[side].get(key, 0) + amount


func _foe_squad(side: int) -> Squad:
	return _squads[1 - side]


# ----- the round -----

func _step() -> void:
	for squad in _squads:
		if _try_super(squad) or _finished:
			return
	for squad in _squads:
		if _try_assist(squad) or _finished:
			return
	_exchange()


## One exchange: whoever lands first attacks.
func _exchange() -> void:
	var a := _squads[Side.A].active
	var b := _squads[Side.B].active
	if not _is_open(a) and not _is_open(b):
		_wait(_rng.randf_range(NEUTRAL_SECONDS.x, NEUTRAL_SECONDS.y))
		if _finished:
			return
		_wall = _rng.randf_range(WALL_DISTANCE.x, WALL_DISTANCE.y)
		for squad in _squads:
			if _try_super(squad) or _finished:
				return
	var plan_a := _plan_opener(a, b)
	var plan_b := _plan_opener(b, a)
	if plan_a.is_empty() and plan_b.is_empty():
		# Nothing ready on either side: wait for a cooldown.
		_wait(TICK)
		return
	var attacker := a
	var plan := plan_a
	var other_plan := plan_b
	if plan_a.is_empty() or (not plan_b.is_empty() and plan_b["at"] < plan_a["at"]):
		attacker = b
		plan = plan_b
		other_plan = plan_a
	var defender := b if attacker == a else a
	# A whiff from neutral: the move goes out, hits nothing, and the thrower
	# has to recover.
	if not _is_open(defender) and _rng.randf() < WHIFF_CHANCE:
		var whiff: Ability = plan["move"]
		attacker.ready_at[whiff] = _t + attacker.config.cooldown_of(whiff) / _speed(attacker, _t)
		_wait(plan["at"] - _t)
		_count(attacker.side, "whiffs")
		attacker.busy_until = _t + _active_after_hits(whiff) + _recovery(attacker, whiff, _t)
		return
	var hit: HitConfig = (plan["move"] as Ability).get_hit()
	# Armor trade: an armored opener (or one thrown during Power Up) on its
	# way out takes the hit and lands anyway (unless it's a sure knockdown).
	if not other_plan.is_empty() and ((other_plan["move"] as Ability).super_armor or plan["at"] < defender.power_up_until) \
			and hit != null and hit.knockdown_chance < 1.0:
		_run_chain(attacker, defender, plan["move"], plan["at"], false)
		if not _finished:
			defender.busy_until = minf(defender.busy_until, _t)
			defender.stun_until = minf(defender.stun_until, _t)
			_run_chain(defender, attacker, other_plan["move"], maxf(other_plan["at"], _t), true)
		return
	_run_chain(attacker, defender, plan["move"], plan["at"], true)


## An opponent who's recovering, stunned, in the air or exhausted is open:
## the AI goes straight for them instead of spacing first.
func _is_open(f: Fighter) -> bool:
	return _t < f.busy_until or _t < f.air_until or _t < f.exhausted_until


## The opener `f` would throw at `foe`, and when it would land:
## {move, at}, or {} if nothing's ready.
func _plan_opener(f: Fighter, foe: Fighter) -> Dictionary:
	var start := maxf(_t, f.busy_until)
	var starts := [start]
	if foe.air_until > start:
		starts.append(foe.air_until)
	for at: float in starts:
		var options: Array = []
		for m in f.moves:
			if not m.roles.has(Ability.Role.OPENER) or f.ready_at.get(m, 0.0) > at:
				continue
			var connect := at + _lead_time(f, m) + _startup(f, m, at)
			if _can_target(m, foe, connect):
				options.append({"move": m, "at": connect})
		if not options.is_empty():
			var pick: Dictionary = options[_rng.randi() % options.size()]
			pick["at"] += _rng.randf() * INITIATIVE_JITTER
			return pick
	return {}


## Plays `att`'s move and the combo moves it cancels into. `first_connect`
## is when the first hit lands.
func _run_chain(att: Fighter, def: Fighter, opener: Ability, first_connect: float, allow_follow_ups: bool) -> void:
	var move := opener
	var connect := first_connect
	var first := true
	while true:
		var started := connect - _startup(att, move, _t) - (_lead_time_fixed(move) if first else 0.0)
		# Speed boosts recharge moves faster too.
		att.ready_at[move] = maxf(started, _t) + att.config.cooldown_of(move) / _speed(att, _t)
		_wait(connect - _t)
		if _finished:
			return
		if not first and _counters(def):
			# The defender got free in time and hits first next.
			att.busy_until = _t + _startup(att, move, _t)
			def.busy_until = minf(def.busy_until, _t)
			_count(def.side, "counters")
			return
		_gap_set(_rng.randf_range(move.min_range, move.ability_range) if first \
			else clampf(_gap_at(_t), move.min_range, move.ability_range))
		var hits := _hit_count(move)
		# A move earns its mastery once per use, on its first hit.
		var credited := false
		for k in hits:
			if k > 0:
				_wait(_hit_interval(move))
				# Pushed out of reach by the earlier hits.
				if _gap_at(_t) > move.ability_range:
					break
			if _finished or not _can_target(move, def, _t):
				break
			var connected := _resolve_hit(att, def, move.get_hit(), move)
			if connected and not credited:
				credited = true
				att.config.add_mastery(Mastery.move_key(move), Mastery.ATTACK_POINTS)
			if _finished:
				return
			if not connected or _is_stopped(att):
				# A reaction answered the hit.
				att.busy_until = maxf(att.busy_until, _t + _recovery(att, move, _t))
				return
			if _squads[def.side].meter.is_full() or _squads[att.side].meter.is_full():
				# The hit filled a meter: the super cuts the combo short.
				att.busy_until = _t + _recovery(att, move, _t)
				if not _try_super(_squads[def.side]):
					_try_super(_squads[att.side])
				return
		_wait(_active_after_hits(move))
		if _finished:
			return
		var next: Dictionary = _pick_follow_up(att, def, move) if allow_follow_ups else {}
		if next.is_empty():
			att.busy_until = _t + _recovery(att, move, _t)
			return
		move = next["move"]
		connect = next["at"]
		first = false


## Whether `def`, out of hitstun before the next hit, gets their own move
## out first.
func _counters(def: Fighter) -> bool:
	if _t < def.air_until or _t < def.downed_until or def.stun_until >= _t:
		return false
	var free := _t - def.stun_until
	var fastest := INF
	for m in def.moves:
		if m.roles.has(Ability.Role.OPENER) and def.ready_at.get(m, 0.0) <= def.stun_until:
			fastest = minf(fastest, _lead_time_fixed(m) + _startup(def, m, def.stun_until))
	return fastest < INF and free > fastest * COUNTER_MARGIN


## A ready combo move that can still reach and hit `def`: {move, at}.
## FollowUpBrainState: anything with the Combo role (anything at all after
## a projectile), that the lunge can reach.
func _pick_follow_up(att: Fighter, def: Fighter, current: Ability) -> Dictionary:
	var options: Array = []
	var gap := _gap_at(_t)
	for m in att.moves:
		if not (m.roles.has(Ability.Role.COMBO) or current is ProjectileAbility):
			continue
		if att.ready_at.get(m, 0.0) > _t:
			continue
		var lead := 0.0
		if m is ProjectileAbility:
			lead = (m as ProjectileAbility).flight_time(gap if gap > m.min_range else (m.min_range + m.ability_range) * 0.5,
				Mastery.projectile_speed(att.config.rank_for(m)))
		elif gap < m.min_range or gap > m.ability_range:
			var off := absf(gap - clampf(gap, m.min_range, m.ability_range))
			if off > _max_travel(att):
				continue
			lead = MagnetState.SECONDS
		var connect := _t + lead + _startup(att, m, _t)
		if _can_target(m, def, connect):
			options.append({"move": m, "at": connect})
	if options.is_empty():
		return {}
	return options[_rng.randi() % options.size()]


# ----- hits -----

## Returns whether the hit landed (blocked or not). False if a reaction
## cancelled it or a boost negated it. `power` multiplies its damage for the
## mastery rank it came from (Mastery); -1 means `move`'s rank in `att`'s kit.
func _resolve_hit(att: Fighter, def: Fighter, hit: HitConfig, move: Ability, power := -1.0) -> bool:
	if hit == null:
		return true
	if move != null:
		hit = Mastery.rank_iv_hit(hit, move.attack_type, att.config.rank_for(move))
	if power < 0.0:
		power = att.config.power_of(move)
	if def.config.negates_hits():
		def.config.credit_guards(_hit_value(att, def, hit, move, power))
		return false
	var base := hit.damage * power * _taken_scale(def) * _dealt_scale(att)
	var damage := roundi(base * att.config.damage_multiplier())
	var in_combo := _t < def.stun_until or _t < def.air_until or _t < def.downed_until
	var airborne := _t < def.air_until
	# Knockdowns are a roll per hit (HitConfig.knockdown_chance).
	var knocks_down := hit.knockdown_chance >= 1.0 or _rng.randf() < hit.knockdown_chance
	var hitstun := hit.hitstun
	var combo_before := def.combo if in_combo else 0
	var attack_type: int = move.attack_type if move != null else -1
	if move is ProjectileAbility and _reacts(def, ReactionAbility.Trigger.PROJECTILE, att, _hit_value(att, def, hit, move, power), combo_before, hit, move, power):
		return false
	if hit.kind == HitConfig.Kind.GRAB and not hit.unbreakable and _reacts(def, ReactionAbility.Trigger.GRAB, att, damage, combo_before):
		return false
	var slams_through := knocks_down and attack_type == Ability.AttackType.WALL_SLAM
	if not airborne and hit.kind != HitConfig.Kind.SUPER and hit.kind != HitConfig.Kind.GRAB and not slams_through and _can_block(def):
		var poise_damage := base * att.config.pressure_multiplier() * def.config.block_drain_multiplier()
		_add_meter(def.side, poise_damage / def.poise.max_value * SuperMeter.PER_POISE_BAR_BLOCKED)
		_count(att.side, "blocked")
		if def.poise.absorb(poise_damage):
			_count(att.side, "guard_breaks")
			def.poise.break_for(def.exhausted_seconds)
			def.exhausted_until = _t + def.exhausted_seconds
			def.downed_until = _t + def.downed_seconds
		_credit_hit(att, def, poise_damage * EntityConfig.POISE_UTILITY, false)
		# Breaking their guard sets up a combo too.
		def.set_up_by = att.config if _t < def.exhausted_until and not att.is_active else null
		if move != null and move.user_state == Ability.UserState.AERIAL:
			var chip := roundi(damage * SkirmishEntity.AERIAL_CHIP_SCALE)
			att.dealt += chip
			att.config.credit_boosts(chip)
			_lose_health(def, chip, att)
		if _t >= def.power_up_until:
			def.stun_until = maxf(def.stun_until, _t + hitstun)
			_push(hit)
		def.busy_until = maxf(def.busy_until, maxf(def.stun_until, def.downed_until))
		_wait(hit.hitstop)
		return true
	if hit.kind != HitConfig.Kind.SUPER:
		if attack_type == Ability.AttackType.AERIAL and _reacts(def, ReactionAbility.Trigger.AERIAL_HIT, att, damage, combo_before):
			return false
		if (knocks_down or airborne) and hit.kind != HitConfig.Kind.GRAB and _reacts(def, ReactionAbility.Trigger.LAUNCH, att, damage, combo_before):
			return false
		if in_combo and _reacts(def, ReactionAbility.Trigger.COMBO, att, damage, combo_before):
			return false
	att.dealt += damage
	_credit_hit(att, def, damage, in_combo)
	_count(att.side, "hits")
	def.combo = def.combo + 1 if in_combo else 1
	att.best_combo = maxi(att.best_combo, def.combo)
	_lose_health(def, damage, att, hit.kind != HitConfig.Kind.SUPER)
	if _finished:
		return true
	if knocks_down or airborne:
		_launch(att, def, hit)
	elif _t < def.power_up_until:
		# Power Up's super armor: the hit hurts but doesn't stagger or push.
		pass
	elif not in_combo and not _staggers(def, roundi(base * att.config.boost_damage_multiplier())):
		# Not enough stagger built up: the hit lands but doesn't interrupt.
		pass
	else:
		def.stun_until = _t + hitstun
		def.busy_until = maxf(def.busy_until, def.stun_until)
		_push(hit)
	_wait(hit.hitstop)
	return true


## Whether `ally`'s first support answers `trigger` from `att`, the foe on
## the field (Skirmish.try_reaction). `hit` and `move` are a projectile's,
## for Reflect to send back. `stopped` is the damage it would have done, and
## `combo` how many hits in a row `ally` had already taken.
func _reacts(ally: Fighter, trigger: ReactionAbility.Trigger, att: Fighter, stopped: float, combo: int, hit: HitConfig = null, move: Ability = null, power := 1.0) -> bool:
	var fighters := _squads[ally.side].fighters
	if _finished or not ally.is_active or not att.is_active or fighters.size() <= Skirmish.REACTION_SLOT:
		return false
	var support := fighters[Skirmish.REACTION_SLOT]
	var reaction := support.config.reaction
	if reaction == null or reaction.trigger != trigger or _t < support.reaction_ready_at:
		return false
	if trigger == ReactionAbility.Trigger.COMBO and combo + 1 < reaction.combo_hits:
		return false
	support.reaction_ready_at = _t + support.config.reaction_cooldown()
	support.config.add_mastery(Mastery.REACTION, Mastery.REACTION_POINTS)
	support.played = true
	support.config.credit_reaction(stopped, combo)
	_count(ally.side, "reactions")
	if reaction.answer == ReactionAbility.Answer.REFLECT:
		var dealt_before := ally.dealt
		_resolve_hit(ally, att, hit, move, power)
		support.config.assist_utility += ally.dealt - dealt_before
	elif reaction.hit != null:
		var answer := reaction.hit.duplicate() as HitConfig
		answer.kind = HitConfig.Kind.SUPER
		if _resolve_hit(support, att, answer, null, support.config.reaction_power()) and reaction.answer == ReactionAbility.Answer.STUN and _t >= att.air_until:
			att.stun_until = maxf(att.stun_until, _t + answer.hitstun)
			att.busy_until = maxf(att.busy_until, att.stun_until)
	return true


## Assist utility for `damage` done to `def` (SkirmishEntity._credit_hit).
func _credit_hit(att: Fighter, def: Fighter, damage: float, in_combo: bool) -> void:
	if not in_combo:
		def.set_up_by = null
	if not att.is_active:
		att.config.assist_utility += damage
		def.set_up_by = att.config
		return
	att.config.credit_boosts(damage)
	if def.set_up_by != null:
		def.set_up_by.assist_utility += damage


## The damage `hit` would do if nothing stopped it (SkirmishEntity.hit_value).
func _hit_value(att: Fighter, def: Fighter, hit: HitConfig, move: Ability, power := 1.0) -> float:
	var unblockable := hit.kind == HitConfig.Kind.SUPER or hit.kind == HitConfig.Kind.GRAB \
		or (move != null and move.attack_type == Ability.AttackType.WALL_SLAM and hit.knockdown_chance >= 1.0)
	var base := hit.damage * power * _dealt_scale(att)
	if unblockable or _t < def.air_until or not _can_block(def):
		return roundi(base * att.config.damage_multiplier())
	return base * att.config.pressure_multiplier() * EntityConfig.POISE_UTILITY


## Hit, knocked into the air or down: their move stops.
func _is_stopped(f: Fighter) -> bool:
	return _t < f.stun_until or _t < f.air_until or _t < f.downed_until


## Adds a hit's stagger to `def` (SkirmishEntity._staggers); true if that
## makes them flinch.
func _staggers(def: Fighter, damage: int) -> bool:
	def.stagger = CombatStats.drain_stagger(def.stagger, _t - def.stagger_at) + CombatStats.stagger_for(damage)
	def.stagger_at = _t
	if def.stagger < CombatStats.STAGGER_THRESHOLD:
		return false
	def.stagger = 0.0
	return true


## A grounded hit or block slides the defender back a little.
func _push(hit: HitConfig) -> void:
	var push := hit.pushback * PUSHBACK_DISTANCE_SCALE
	_gap_set(_gap_at(_t) + push)
	_wall = maxf(_wall - push, 0.0)


## Knocks `def` into the air (or keeps them there): they fly, bounce and
## slide away, maybe into the wall.
func _launch(att: Fighter, def: Fighter, hit: HitConfig) -> void:
	var up := absf(hit.launch.y if hit.launch.y != 0.0 else SkirmishEntity.JUGGLE_LAUNCH)
	var air := 0.0
	var speed := up
	while true:
		air += 2.0 * speed / SkirmishEntity.GRAVITY
		if speed < MIN_BOUNCE_SPEED:
			break
		speed *= FLOOR_RESTITUTION
	def.air_until = _t + air
	var getup := def.air_until
	if _t < def.exhausted_until:
		getup = maxf(def.air_until + RECOVERING_SECONDS, def.downed_until)
	def.busy_until = maxf(def.busy_until, getup)
	var vx := absf(hit.launch.x) * SkirmishEntity.LAUNCH_SCALE
	var gap := _gap_at(_t)
	# Only a fighter who's exhausted slides on after landing; anyone else is
	# straight back on their feet (RagdollState).
	var flight := _flight(vx, up, _t < def.exhausted_until, _wall)
	var to := gap + flight.x
	var hit_wall := false
	if flight.x > _wall:
		var impact := flight.y
		if impact >= MIN_WALL_BOUNCE_SPEED:
			hit_wall = true
			var wall_damage := roundi(impact * WALL_DAMAGE_PER_SPEED)
			att.dealt += wall_damage
			if not att.is_active:
				att.config.assist_utility += wall_damage
			elif def.set_up_by != null:
				def.set_up_by.assist_utility += wall_damage
			_count(att.side, "wall_damage", wall_damage)
			_count(att.side, "wall_hits")
			def.combo += 1
			att.best_combo = maxi(att.best_combo, def.combo)
			_lose_health(def, wall_damage, att)
			# Bounces back off the wall, slowing as it slides.
			var back := impact * WALL_RESTITUTION
			var rebound := back * back / (2.0 * GROUND_FRICTION)
			to = gap + _wall - rebound
			_wall = maxf(rebound, WALL_REBOUND_ROOM)
		else:
			to = gap + _wall
			_wall = 0.0
	else:
		_wall -= flight.x
	_gap_from = gap
	_gap_to = maxf(to, 0.0)
	_gap_t0 = _t
	_gap_t1 = _t + air
	if hit_wall:
		_reacts(def, ReactionAbility.Trigger.WALL_SLAM, att, 0.0, def.combo)


## A launched fighter's path: air phases slowed by drag, floor bounces that
## keep FLOOR_SKID_RETENTION of their speed, then (if `slides`) a slide.
## Returns (distance travelled, speed when passing `wall`, or -1 if they
## stop short of it).
func _flight(vx: float, up: float, slides: bool, wall: float) -> Vector2:
	var dist := 0.0
	var v := vx
	var u := up
	var impact := -1.0
	while true:
		var seg := 2.0 * u / SkirmishEntity.GRAVITY
		var v_end := maxf(v - AIR_DRAG * seg, 0.0)
		var seg_dist := (v + v_end) * 0.5 * seg
		if impact < 0.0 and dist + seg_dist >= wall:
			impact = lerpf(v, v_end, (wall - dist) / maxf(seg_dist, 0.001))
		dist += seg_dist
		v = v_end
		if u < MIN_BOUNCE_SPEED:
			break
		u *= FLOOR_RESTITUTION
		v *= FLOOR_SKID_RETENTION
	if slides:
		var slide := v * v / (2.0 * GROUND_FRICTION)
		if impact < 0.0 and dist + slide >= wall:
			impact = sqrt(maxf(v * v - 2.0 * GROUND_FRICTION * (wall - dist), 0.0))
		dist += slide
	return Vector2(dist, impact)


func _lose_health(f: Fighter, amount: int, source: Fighter, builds_meter := true) -> void:
	if amount <= 0 or _finished:
		return
	f.taken += amount
	var share := float(amount) / _squads[f.side].health.max_value
	_add_meter(f.side, share * SuperMeter.PER_HEALTH_BAR_TAKEN)
	# A super's own hits don't refill the meter that paid for it.
	if source != null and builds_meter:
		_add_meter(source.side, share * SuperMeter.PER_HEALTH_BAR_DEALT)
	var emptied := _squads[f.side].health.take(amount)
	if emptied and source != null:
		source.config.knockout = true
	if emptied or _overtime:
		_finish(1 - f.side)


func _add_meter(side: int, amount: float) -> void:
	if not _finished:
		_squads[side].meter.add(amount)


func _can_block(f: Fighter) -> bool:
	return _t >= f.exhausted_until and f.poise.can_block()


func _can_target(m: Ability, def: Fighter, at: float) -> bool:
	return m.hits_aerial if at < def.air_until else m.hits_grounded


## Power Up's multipliers come from power_up_until, assists' boosts from the
## fighter's config.
func _taken_scale(f: Fighter) -> float:
	return f.config.damage_taken_multiplier() * (SuperState.POWER_UP_DAMAGE_TAKEN if _t < f.power_up_until else 1.0)


func _dealt_scale(f: Fighter) -> float:
	return SuperState.POWER_UP_DAMAGE if _t < f.power_up_until else 1.0


# ----- supers -----

## AI sides fire their super as soon as the meter's full and their hero
## isn't kneeling from a broken guard, whatever else they're doing (Skirmish._process_supers): it puts them on their feet
## (SkirmishEntity.stand_ready). The cutscene pauses the clock.
func _try_super(squad: Squad) -> bool:
	var hero := squad.active
	if not squad.meter.is_full() or _t < hero.downed_until:
		return false
	var foe := _foe_squad(squad.side).active
	if _t < hero.air_until:
		# They stop where they are instead of flying on.
		_gap_set(_gap_at(_t))
	hero.air_until = -1.0
	hero.downed_until = -1.0
	hero.stun_until = _t
	hero.busy_until = _t
	hero.stagger = 0.0
	squad.meter.spend()
	hero.config.add_mastery(Mastery.SUPER, Mastery.SUPER_POINTS)
	_count(squad.side, "supers")
	var hit: HitConfig = null
	match hero.power_type:
		Hero.PowerType.ELEMENTAL:
			hit = HitConfig.create(SuperState.NOVA_BEAM_DAMAGE, Vector2(500.0, -350.0), 1.0, 0.15, HitConfig.Kind.SUPER)
		Hero.PowerType.PHYSICAL:
			hit = HitConfig.create(SuperState.RUSH_DAMAGE, Vector2(600.0, -400.0), 1.0, 0.15, HitConfig.Kind.SUPER)
		Hero.PowerType.PSYCHIC:
			var before := squad.health.value
			squad.health.heal(roundi(squad.health.max_value * SuperState.MIND_SURGE_HEAL * hero.config.super_effect()))
			hero.healing += squad.health.value - before
			hit = HitConfig.create(SuperState.MIND_SURGE_DAMAGE, Vector2(300.0, -300.0), 1.0, 0.15, HitConfig.Kind.SUPER)
		Hero.PowerType.TRANSFORMATION:
			hero.power_up_until = _t + SuperState.POWER_UP_SECONDS * hero.config.super_effect()
	if hit != null and foe != null and _rng.randf() < SUPER_HIT_CHANCE.get(hero.power_type, 1.0):
		_resolve_hit(hero, foe, hit, null, hero.config.super_power())
	hero.busy_until = maxf(hero.busy_until, _t) + SuperState.DURATIONS[hero.power_type]
	return true


# ----- assists -----

func _moves_on_cooldown(f: Fighter) -> int:
	return f.moves.filter(func(m: Ability) -> bool: return f.ready_at.get(m, 0.0) > _t).size()


## A support whose wait is up comes in for their assist (Skirmish._process_ai_assists).
func _try_assist(squad: Squad) -> bool:
	for f in squad.fighters:
		var move := f.config.assist_move
		if f.is_active or move == null or _t < f.assist_at:
			continue
		var boost := move as BoostAssist
		if boost != null and not boost.is_useful(squad.health, _moves_on_cooldown(squad.active)):
			continue
		f.assist_at = _t + f.config.cooldown_of(move) + _rng.randf_range(Skirmish.AI_ASSIST_WAIT.x, Skirmish.AI_ASSIST_WAIT.y)
		f.played = true
		f.config.assisted = true
		f.config.add_mastery(Mastery.ASSIST, Mastery.ASSIST_POINTS)
		_count(squad.side, "assists")
		if boost != null:
			var before := squad.health.value
			squad.health.heal(roundi(squad.health.max_value * boost.heal_share(f.config)))
			f.healing += squad.health.value - before
			f.config.assist_utility += squad.health.value - before
			if boost.refresh:
				for ability in squad.active.ready_at:
					f.config.assist_utility += maxf(squad.active.ready_at[ability] - _t, 0.0) * EntityConfig.REFRESH_UTILITY
				squad.active.ready_at.clear()
			boost.boost(squad.active.config, f.config)
			return true
		var foe := _foe_squad(squad.side).active
		if not _can_target(move, foe, _t):
			return true
		_resolve_hit(f, foe, move.get_hit(), move)
		return true
	return false


# ----- timing -----

func _speed(f: Fighter, at: float) -> float:
	return f.config.speed_multiplier() * (SuperState.POWER_UP_SPEED if at < f.power_up_until else 1.0)


## AbilityState: startup and recovery scale with speed boosts.
func _startup(f: Fighter, m: Ability, at: float) -> float:
	return m.startup.duration / _speed(f, at)


func _recovery(f: Fighter, m: Ability, at: float) -> float:
	return m.recovery.duration / _speed(f, at)


## Time from committing to the move to its startup: a lunge, or for a
## projectile, its flight.
func _lead_time(f: Fighter, m: Ability) -> float:
	if m is ProjectileAbility:
		return (m as ProjectileAbility).flight_time(_rng.randf_range(PROJECTILE_DISTANCE.x, PROJECTILE_DISTANCE.y),
			Mastery.projectile_speed(f.config.rank_for(m)))
	return MagnetState.SECONDS


func _lead_time_fixed(m: Ability) -> float:
	if m is ProjectileAbility:
		return (m as ProjectileAbility).flight_time((PROJECTILE_DISTANCE.x + PROJECTILE_DISTANCE.y) * 0.5)
	return MagnetState.SECONDS


## MagnetState: how far the lunge reaches.
func _max_travel(f: Fighter) -> float:
	var boost := f.config.move_speed_multiplier() * (SuperState.POWER_UP_SPEED if _t < f.power_up_until else 1.0)
	return CombatStats.LUNGE_SPEED * boost * MagnetState.SECONDS


func _hit_count(m: Ability) -> int:
	return m.get_hit_count()


func _hit_interval(m: Ability) -> float:
	return (m as RapidJabAbility).jab_interval if m is RapidJabAbility else 0.0


## The rest of the active phase after the hits.
func _active_after_hits(m: Ability) -> float:
	if m is MeleeAbility:
		return (m as MeleeAbility).hitbox.lifetime
	if m is ProjectileAbility:
		return 0.0
	if m is RapidJabAbility:
		return (m as RapidJabAbility).jab_interval
	return 0.0


func _gap_at(at: float) -> float:
	if at >= _gap_t1 or _gap_t1 <= _gap_t0:
		return _gap_to
	return lerpf(_gap_from, _gap_to, (at - _gap_t0) / (_gap_t1 - _gap_t0))


func _gap_set(gap: float) -> void:
	_gap_from = gap
	_gap_to = gap
	_gap_t0 = _t
	_gap_t1 = _t


## Moves the clock on: poise recovers, boosts and time can run out.
func _wait(seconds: float) -> void:
	var end := _t + maxf(seconds, 0.0)
	while _t < end and not _finished:
		var step := minf(TICK, end - _t)
		_t += step
		for squad in _squads:
			squad.active.poise.tick(step)
			squad.active.config.tick_boosts(step)
		if not _overtime and _t >= ROUND_SECONDS:
			_time_up(false)


## Time's up: more health left (as a share) wins; a tie goes to overtime,
## where the next damage decides it.
func _time_up(forced: bool) -> void:
	var a := _squads[Side.A].health.fraction()
	var b := _squads[Side.B].health.fraction()
	if is_equal_approx(a, b) and not forced:
		_overtime = true
		return
	_ended_on_time = true
	_finish(Side.A if a >= b else Side.B)


func _finish(winner: int) -> void:
	if _finished:
		return
	_finished = true
	_winner = winner
	if _squads[winner].health.is_full() and _squads[winner].active != null:
		_squads[winner].active.config.flawless = true
