class_name FightStats
extends RefCounted

## Collects what happened in one or more skirmishes, per move and per team, from
## the fighters' signals. Used by the skirmish runner and the balance runner.

const MOVE_FIELDS := ["uses", "contact_uses", "whiff_uses", "hits", "blocked", "countered",
	"damage", "chip", "launches", "air_hits", "break_hits", "combo_hits_at_hit",
	"wall_slams", "wall_damage", "kos", "consumed_stacks", "fighter_fights"]

## Move name -> {field: count}, plus "learn_sets" (the move's archetype names)
var moves := {}
## One entry per finished fight: {hero_team, villain_team, winner_team, loser_team, seconds, winner_hp, damage}
var fights: Array[Dictionary] = []

# Per fighter: {ability, contact} for the move in progress
var _uses := {}
# Per target: the move that last launched them, so wall slams are credited to it
var _launched_by_move := {}
# HitConfig -> move name
var _hit_moves := {}
var _start_frame := 0
var _hero_team := ""
var _villain_team := ""
var _damage := {}

func watch(skirmish: Skirmish, hero_team: String, villain_team: String) -> void:
	_hero_team = hero_team
	_villain_team = villain_team
	_start_frame = Engine.get_physics_frames()
	_uses.clear()
	_launched_by_move.clear()
	_damage = {hero_team: 0, villain_team: 0}
	for entity in skirmish.all_entities():
		for ability in entity.entity_config.abilities:
			if ability == null:
				continue
			_move(ability.ability_name, ability).fighter_fights += 1
			for hit in _hits_of(ability):
				_hit_moves[hit] = ability.ability_name
		entity.hit_resolved.connect(_on_hit_resolved.bind(entity))
		entity.state_machine.transitioned.connect(_on_transitioned.bind(entity))
		entity.damage_taken.connect(_on_damage_taken.bind(entity))
		entity.wall_slammed.connect(_on_wall_slammed.bind(entity))
	skirmish.finished.connect(_on_finished.bind(skirmish))

func _move(move_name: String, ability: Ability = null) -> Dictionary:
	if not moves.has(move_name):
		var entry := {"learn_sets": "basic"}
		for field in MOVE_FIELDS:
			entry[field] = 0
		moves[move_name] = entry
	if ability != null and not ability.archetypes.is_empty():
		moves[move_name].learn_sets = ", ".join(ability.archetypes.map(func(a): return EntityConfig.EntityPowerType.keys()[a].capitalize()))
	return moves[move_name]

func _hits_of(ability: Ability) -> Array[HitConfig]:
	var hits: Array[HitConfig] = []
	var hitbox = ability.get("hitbox")
	if hitbox is HitboxConfig and hitbox.hit != null:
		hits.append(hitbox.hit)
	var steps = ability.get("steps")
	if steps is Array:
		for step in steps:
			if step.hitbox != null and step.hitbox.hit != null:
				hits.append(step.hitbox.hit)
	var projectile = ability.get("projectile")
	if projectile is ProjectileConfig:
		hits.append(projectile.hit)
		for behavior in projectile.behaviors:
			if behavior.get("hit") is HitConfig:
				hits.append(behavior.get("hit"))
	return hits

func _move_name(hit: HitConfig, source: SkirmishEntity) -> String:
	if _hit_moves.has(hit):
		return _hit_moves[hit]
	if hit.kind == HitConfig.Kind.SUPER:
		return "Super"
	var state := source.state_machine.state as AbilityState if is_instance_valid(source) else null
	return state.ability.ability_name if state != null else "Other"

func _team_of(entity: SkirmishEntity) -> String:
	return _hero_team if entity.entity_type == EntityConfig.EntityType.HERO else _villain_team

func _on_transitioned(_state_name: String, entity: SkirmishEntity) -> void:
	if _uses.has(entity):
		var use: Dictionary = _uses[entity]
		if not use.ranged:
			_move(use.name)["contact_uses" if use.contact else "whiff_uses"] += 1
		_uses.erase(entity)
	var state := entity.state_machine.state as AbilityState
	if state == null:
		return
	_move(state.ability.ability_name, state.ability).uses += 1
	# A projectile can land after the move ends, so contact is only tracked for close-up moves
	_uses[entity] = {"name": state.ability.ability_name, "contact": false, "ranged": state.ability is ProjectileAbility}

func _on_hit_resolved(source: SkirmishEntity, hit: HitConfig, outcome: SkirmishEntity.HitOutcome, damage: int, consumed: int, target: SkirmishEntity) -> void:
	var move_name := _move_name(hit, source)
	var entry := _move(move_name)
	if _uses.has(source) and _uses[source].name == move_name:
		_uses[source].contact = true
	match outcome:
		SkirmishEntity.HitOutcome.COUNTERED:
			entry.countered += 1
			return
		SkirmishEntity.HitOutcome.BLOCKED:
			entry.blocked += 1
			entry.chip += damage
		SkirmishEntity.HitOutcome.HIT:
			entry.hits += 1
			entry.damage += damage
			entry.combo_hits_at_hit += target.combo_hits
			entry.consumed_stacks += consumed
			if target.z < -Ability.GROUNDED_HEIGHT:
				entry.air_hits += 1
			var bar := target.skirmish.pressure_bar_for(target.side) if target.skirmish != null else null
			if bar != null and bar.is_broken:
				entry.break_hits += 1
			if target.state_machine.state == target.ragdoll_state:
				entry.launches += 1
				_launched_by_move[target] = move_name
	if target.is_dead:
		entry.kos += 1
	if is_instance_valid(source):
		_damage[_team_of(source)] = _damage.get(_team_of(source), 0) + damage

func _on_damage_taken(damage: int, status: Status, target: SkirmishEntity) -> void:
	if status == null:
		return
	var entry := _move("%s ticks" % status.status_name)
	entry.hits += 1
	entry.damage += damage
	if target.is_dead:
		entry.kos += 1
	var other := _villain_team if target.entity_type == EntityConfig.EntityType.HERO else _hero_team
	_damage[other] = _damage.get(other, 0) + damage

func _on_wall_slammed(damage: int, _launched_by: SkirmishEntity, target: SkirmishEntity) -> void:
	var entry := _move(_launched_by_move.get(target, "Unknown launch"))
	entry.wall_slams += 1
	entry.wall_damage += damage
	if target.is_dead:
		entry.kos += 1
	var other := _villain_team if target.entity_type == EntityConfig.EntityType.HERO else _hero_team
	_damage[other] = _damage.get(other, 0) + damage

func _on_finished(winner: Skirmish.Side, skirmish: Skirmish) -> void:
	var winner_team := _hero_team if winner == Skirmish.Side.A else _villain_team
	fights.append({
		"hero_team": _hero_team,
		"villain_team": _villain_team,
		"winner_team": winner_team,
		"winner_side": "hero" if winner == Skirmish.Side.A else "villain",
		"seconds": (Engine.get_physics_frames() - _start_frame) / float(Skirmish.BASE_PHYSICS_TICKS),
		"winner_hp": skirmish.health_for(winner).value,
		"damage": _damage.duplicate(),
	})

# ----- Report -----

func report() -> String:
	var lines: Array[String] = []
	lines.append("== Teams (%d fights) ==" % fights.size())
	var teams := {}
	for fight in fights:
		for team in [fight.hero_team, fight.villain_team]:
			if not teams.has(team):
				teams[team] = {"fights": 0, "wins": 0, "damage": 0, "seconds": 0.0}
			teams[team].fights += 1
			teams[team].damage += fight.damage.get(team, 0)
			teams[team].seconds += fight.seconds
		teams[fight.winner_team].wins += 1
	var names := teams.keys()
	names.sort_custom(func(a, b): return float(teams[a].wins) / teams[a].fights > float(teams[b].wins) / teams[b].fights)
	lines.append("%-22s %6s %6s %8s %8s" % ["team", "fights", "win%", "dmg/fgt", "avg sec"])
	for team in names:
		var t: Dictionary = teams[team]
		lines.append("%-22s %6d %5d%% %8d %8d" % [team, t.fights, roundi(100.0 * t.wins / t.fights), roundi(float(t.damage) / t.fights), roundi(t.seconds / t.fights)])

	lines.append("")
	lines.append("== Matchups (row team's wins vs column team) ==")
	var pairs := {}
	for fight in fights:
		var key := "%s|%s" % [fight.hero_team, fight.villain_team]
		var reverse := "%s|%s" % [fight.villain_team, fight.hero_team]
		for k in [key, reverse]:
			if not pairs.has(k):
				pairs[k] = [0, 0]
		pairs[key][1] += 1
		pairs[reverse][1] += 1
		pairs["%s|%s" % [fight.winner_team, fight.villain_team if fight.winner_team == fight.hero_team else fight.hero_team]][0] += 1
	for a in names:
		var row := "%-22s" % a
		for b in names:
			var p: Array = pairs.get("%s|%s" % [a, b], [0, 0])
			row += " %5s" % ("-" if p[1] == 0 or a == b else "%d/%d" % [p[0], p[1]])
		lines.append(row)

	lines.append("")
	lines.append("== Moves ==")
	lines.append("%-20s %-24s %6s %6s %5s %5s %5s %5s %7s %6s %5s %5s %5s %5s %5s %5s" % ["move", "learn sets", "use/f", "uses", "cont%", "hit%", "blk%", "ctr", "dmg/use", "dmg", "launch", "air", "brk", "wall", "kos", "combo"])
	var move_names := moves.keys()
	move_names.sort_custom(func(a, b): return moves[a].learn_sets + a < moves[b].learn_sets + b)
	for move_name in move_names:
		var m: Dictionary = moves[move_name]
		var tries: int = m.hits + m.blocked + m.countered
		var judged: int = m.contact_uses + m.whiff_uses
		lines.append("%-20s %-24s %6.1f %6d %5s %5s %5s %5d %7.1f %6d %5d %5d %5d %5d %5d %5.1f" % [
			move_name.left(20), (m.learn_sets as String).left(24),
			float(m.uses) / maxi(m.fighter_fights, 1), m.uses,
			"-" if judged == 0 else str(roundi(100.0 * m.contact_uses / judged)),
			"-" if tries == 0 else str(roundi(100.0 * m.hits / tries)),
			"-" if tries == 0 else str(roundi(100.0 * m.blocked / tries)),
			m.countered,
			float(m.damage + m.chip + m.wall_damage) / maxi(m.uses, 1), m.damage + m.chip + m.wall_damage,
			m.launches, m.air_hits, m.break_hits, m.wall_slams, m.kos,
			float(m.combo_hits_at_hit) / maxi(m.hits, 1),
		])
	lines.append("")
	lines.append("use/f: uses per fighter-fight that had the move. cont%: close-up uses that touched anyone. hit%/blk%: of hits that reached a fighter.")
	lines.append("dmg: HP damage incl. chip and wall slams it caused. brk: hits during Pressure Break. combo: target's combo count at each hit.")
	return "\n".join(lines)

## Adds a report saved by to_dict.
func merge(saved: Dictionary) -> void:
	fights.append_array(saved.fights)
	for move_name in saved.moves:
		if not moves.has(move_name):
			moves[move_name] = saved.moves[move_name]
			continue
		for key in MOVE_FIELDS:
			moves[move_name][key] += saved.moves[move_name][key]

func to_dict() -> Dictionary:
	return {"fights": fights, "moves": moves}
