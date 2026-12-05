extends Node

## Dev tool: checks PaperFight against real fights. Makes a league, picks
## matchups from even to lopsided, and for each one plays `real_rounds`
## real AI-vs-AI skirmishes (sped up) and `paper_rounds` paper ones, then
## prints how often side A wins and what the rounds look like in each. Run
## scenes/debug/paper_fight_check.tscn and read the Output panel; tune the
## knobs at the top of PaperFight until the columns agree.
##
## Speed-up: the engine runs SPEED times faster with SPEED times the physics
## ticks, so every physics step is still 1/60 s like a normal fight.

const SPEED := 10
## Also written here, in the project folder, so it can be read after a run.
const RESULTS_PATH := "res://.paper_fight_check.txt"

@export var skirmish_scene: PackedScene
@export var league_seed := 1234
@export var matchups := 6
@export var real_rounds := 10
@export var paper_rounds := 300
## Skip the real fights and print each matchup's kits and paper details.
@export var paper_only := false

var _rng := RandomNumberGenerator.new()
## The real fight being played, and what's been counted in it so far (the
## same keys as PaperFight.RoundResult.counts).
var _live: Skirmish
var _live_counts: Array = [{}, {}]
var _live_state := {}

const COUNT_KEYS: Array[String] = ["hits", "blocked", "guard_breaks", "supers", "tags", "counters", "status_damage", "wall_hits", "wall_damage"]


class Tally:
	extends RefCounted

	var rounds := 0
	var a_wins := 0
	## Summed PaperFight.RoundResult.counts, per side.
	var counts: Array = [{}, {}]
	## Hero -> total damage dealt.
	var hero_dealt := {}
	var seconds := 0.0
	var on_time := 0
	var damage_a := 0
	var damage_b := 0
	var best_combo := 0
	var combo_sum := 0

	func add(a_won: bool, seconds_: float, on_time_: bool, dmg_a: int, dmg_b: int, combo: int) -> void:
		rounds += 1
		a_wins += 1 if a_won else 0
		seconds += seconds_
		on_time += 1 if on_time_ else 0
		damage_a += dmg_a
		damage_b += dmg_b
		best_combo = maxi(best_combo, combo)
		combo_sum += combo

	func win_rate() -> float:
		return float(a_wins) / maxi(rounds, 1)

	func line() -> String:
		var n := float(maxi(rounds, 1))
		return "A wins %3d%%  %4.0fs  on time %3d%%  dmg/round %4d-%-4d  best combo avg %4.1f max %2d" % [
			roundi(win_rate() * 100.0), seconds / n, roundi(on_time / n * 100.0),
			roundi(damage_a / n), roundi(damage_b / n), combo_sum / n, best_combo]


func _ready() -> void:
	_rng.seed = league_seed
	League.new_game(league_seed)
	var teams: Array[Team] = League.teams.duplicate()
	teams.sort_custom(func(x: Team, y: Team) -> bool:
		return QuickSim.team_rating(x, League.tier) > QuickSim.team_rating(y, League.tier))
	# Pairings by rank, from lopsided to even.
	const PAIRS := [[0, 15], [1, 10], [3, 8], [5, 6], [7, 9], [11, 13], [2, 4], [12, 14]]
	var pairs: Array = []
	for i in mini(matchups, PAIRS.size()):
		var a: int = mini(PAIRS[i][0], teams.size() - 1)
		var b: int = mini(PAIRS[i][1], teams.size() - 1)
		pairs.append([teams[a], teams[b]])

	Engine.physics_ticks_per_second = 60 * SPEED
	Engine.max_physics_steps_per_frame = 8 * SPEED
	Engine.time_scale = SPEED

	var lines: Array[String] = []
	var real_total := Tally.new()
	var paper_total := Tally.new()
	var error_sum := 0.0
	for i in pairs.size():
		var team_a: Team = pairs[i][0]
		var team_b: Team = pairs[i][1]
		var lineup_a := QuickSim.pick_lineup(team_a, League.tier)
		var lineup_b := QuickSim.pick_lineup(team_b, League.tier)
		var paper := Tally.new()
		for r in paper_rounds:
			var result := PaperFight.play_round(lineup_a, lineup_b, _rng)
			_add_paper(paper, result)
			_add_paper(paper_total, result)
		var real := Tally.new()
		if paper_only:
			lines.append_array(_details(lineup_a, lineup_b, paper))
		for r in (0 if paper_only else real_rounds):
			print("[check] matchup %d/%d, real round %d/%d" % [i + 1, pairs.size(), r + 1, real_rounds])
			await _play_real_into(real, lineup_a, lineup_b, real_total)
		error_sum += absf(real.win_rate() - paper.win_rate())
		var header := "M%d  %s (%.1f)  vs  %s (%.1f)" % [i + 1, _names(lineup_a), QuickSim.lineup_rating(lineup_a),
			_names(lineup_b), QuickSim.lineup_rating(lineup_b)]
		lines.append(header)
		lines.append("    real  (%2d): %s" % [real.rounds, real.line()])
		lines.append("            %s" % _counts_line(real))
		lines.append("    paper (%2d): %s" % [paper.rounds, paper.line()])
		lines.append("            %s" % _counts_line(paper))
		print("\n".join(lines.slice(lines.size() - 5)))
		_save_progress(lines)

	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	lines.append("ALL real:  %s" % real_total.line())
	lines.append("           %s" % _counts_line(real_total))
	lines.append("ALL paper: %s" % paper_total.line())
	lines.append("           %s" % _counts_line(paper_total))
	lines.append("Mean |real - paper| A-win rate per matchup: %d points" % roundi(error_sum / maxi(pairs.size(), 1) * 100.0))
	print("[check] RESULTS\n" + "\n".join(lines))
	var file := FileAccess.open(RESULTS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines) + "\n")


func _names(lineup: Array[Hero]) -> String:
	var parts: Array[String] = []
	for h in lineup:
		parts.append("%s L%d %s" % [h.hero_name, h.level, Hero.power_type_name(h.power_type).substr(0, 4)])
	return " + ".join(parts)


func _add_paper(tally: Tally, result: PaperFight.RoundResult) -> void:
	var dmg := [0, 0]
	var combo := 0
	for f: PaperFight.Fighter in result.fighters:
		dmg[f.side] += f.dealt
		combo = maxi(combo, f.best_combo)
	tally.add(result.winner == PaperFight.Side.A, result.seconds, result.ended_on_time, dmg[0], dmg[1], combo)
	for side in 2:
		for key: String in result.counts[side]:
			tally.counts[side][key] = tally.counts[side].get(key, 0) + result.counts[side][key]
	for f: PaperFight.Fighter in result.fighters:
		tally.hero_dealt[f.hero] = tally.hero_dealt.get(f.hero, 0) + f.dealt


## Plays one real round, adding it to `tally` and (if given) `also`.
func _play_real_into(tally: Tally, lineup_a: Array[Hero], lineup_b: Array[Hero], also: Tally) -> void:
	var skirmish := skirmish_scene.instantiate() as Skirmish
	skirmish.configure(lineup_a, lineup_b, true)
	add_child(skirmish)
	_live = skirmish
	_live_counts = [{}, {}]
	_live_state = {}
	for e in skirmish.all_entities():
		# Counted for the side that threw the hit.
		var attacker := 1 - int(e.side)
		e.took_hit.connect(func(_c: int, _p: bool) -> void: _live_count(attacker, "took_hit"))
		e.hit_defended.connect(func(_d: int, _c: int) -> void: _live_count(attacker, "blocked"))
	var winner: Skirmish.Side = await skirmish.finished
	_live = null
	for side in 2:
		var c: Dictionary = _live_counts[side]
		# took_hit fires for hits, blocks and wall slams alike.
		c["hits"] = c.get("took_hit", 0) - c.get("blocked", 0) - c.get("wall_hits", 0)
		c.erase("took_hit")
		for key: String in c:
			tally.counts[side][key] = tally.counts[side].get(key, 0) + c[key]
			if also != null:
				also.counts[side][key] = also.counts[side].get(key, 0) + c[key]
	var dmg := [0, 0]
	var combo := 0
	for e in skirmish.all_entities():
		dmg[e.side] += e.entity_config.damage_dealt
		combo = maxi(combo, e.entity_config.best_combo)
	var seconds := skirmish.time_limit - skirmish.time_left()
	var on_time := skirmish.time_left() <= 0.0
	tally.add(winner == Skirmish.Side.A, seconds, on_time, dmg[0], dmg[1], combo)
	if also != null:
		also.add(winner == Skirmish.Side.A, seconds, on_time, dmg[0], dmg[1], combo)
	skirmish.queue_free()
	await get_tree().process_frame


func _save_progress(lines: Array[String]) -> void:
	var file := FileAccess.open(RESULTS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("(in progress)\n" + "\n".join(lines) + "\n")


## Each hero's stats and kit, and the paper fight's per-round counts.
func _details(lineup_a: Array[Hero], lineup_b: Array[Hero], paper: Tally) -> Array[String]:
	var out: Array[String] = []
	var n := float(maxi(paper.rounds, 1))
	for side in 2:
		var lineup := lineup_a if side == 0 else lineup_b
		var parts: Array[String] = []
		for key: String in COUNT_KEYS:
			parts.append("%s %.1f" % [key, paper.counts[side].get(key, 0) / n])
		out.append("      %s per round: %s" % ["A" if side == 0 else "B", ", ".join(parts)])
		for h in lineup:
			var stats: Array[String] = []
			for stat in Hero.Stat.values():
				stats.append("%s%d" % [Hero.stat_name(stat).substr(0, 3), h.get_stat(stat)])
			var moves: Array[String] = []
			for m in h.moves:
				moves.append(m.ability_name)
			out.append("        %s L%d %s [%s] moves: %s | in: %s | out: %s | dealt/round %d" % [
				h.hero_name, h.level, Hero.power_type_name(h.power_type), " ".join(stats), ", ".join(moves),
				h.tag_in_move.ability_name if h.tag_in_move else "-", h.tag_out_move.ability_name if h.tag_out_move else "-",
				roundi(paper.hero_dealt.get(h, 0) / n)])
	return out


func _live_count(side: int, key: String, amount := 1) -> void:
	_live_counts[side][key] = _live_counts[side].get(key, 0) + amount


## Watches the real fight for what has no signal: wall slams (the ragdoll's
## wall slam animation starting), guard breaks, supers (a full meter
## emptying) and tags (a new fighter on the field).
func _process(_delta: float) -> void:
	if _live == null or not is_instance_valid(_live):
		return
	for e in _live.all_entities():
		if not is_instance_valid(e):
			continue
		var attacker := 1 - int(e.side)
		var anim: String = e.rig.anim_player.current_animation if e.rig != null else ""
		var key_anim := "anim_%d" % e.get_instance_id()
		if anim == RagdollState.ANIM_WALL_SLAM and _live_state.get(key_anim, "") != anim:
			_live_count(attacker, "wall_hits")
		_live_state[key_anim] = anim
		var key_guard := "guard_%d" % e.get_instance_id()
		if e.guard_broken and not _live_state.get(key_guard, false):
			_live_count(attacker, "guard_breaks")
		_live_state[key_guard] = e.guard_broken
	for side in 2:
		var meter := _live.meter_for(side as Skirmish.Side)
		var key_meter := "meter_%d" % side
		if meter != null:
			if _live_state.get(key_meter, 0.0) >= SuperMeter.MAX_VALUE and meter.value < SuperMeter.MAX_VALUE:
				_live_count(side, "supers")
			_live_state[key_meter] = meter.value
		var active := _live.active_for(side as Skirmish.Side)
		var key_active := "active_%d" % side
		if _live_state.has(key_active) and _live_state[key_active] != active:
			_live_count(side, "tags")
		_live_state[key_active] = active


## Per-round averages of the counts, side A / side B.
func _counts_line(tally: Tally) -> String:
	var n := float(maxi(tally.rounds, 1))
	var parts: Array[String] = []
	for key: String in ["hits", "blocked", "guard_breaks", "supers", "tags", "wall_hits"]:
		parts.append("%s %.1f/%.1f" % [key, tally.counts[0].get(key, 0) / n, tally.counts[1].get(key, 0) / n])
	return "  ".join(parts)
