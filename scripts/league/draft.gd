class_name Draft
extends RefCounted

## The one-round draft at the end of a season. Teams pick in DraftOrder,
## one prospect each, from a pool of prospects (mostly fresh, some with a
## little mastery: PROSPECT_SEASONING_WEIGHTS; stronger leagues' prospects
## start further along: LeagueRules.PROSPECT_SEASONING_BONUS). Drafted heroes
## sign rookie contracts that start next season. Prospects nobody takes
## become free agents ("Undrafted").
##
## Scouting: the player sees none of an unscouted prospect's stars or kit
## (attacks, super, assist, reaction). Each scout point fully reveals one
## prospect. AI teams know everything.
##
## Generational prospects (rare) are five stars.
## A generational draft (League.is_generational_draft) has more of them, and
## its other prospects are better too.
##
## The board isn't ranked: the player goes by the draft hype in the news
## (League makes the class and the hype before the draft, see
## League.draft) and by scouting.
##
## The class is made when the season starts, so the player can look it over
## and scout all season. The order comes when the draft starts (start).

# TUNE: prospects beyond one per team, so the last picks still have a choice.
const EXTRA_PROSPECTS := 8
const SCOUT_POINTS := 3
const ROOKIE_CONTRACT_SEASONS := 3

## The season this draft follows; rookie deals start the season after.
var season := 1
## Pick order: index 0 has the first pick. A team that traded for picks
## can be in it more than once.
var order: Array[Team] = []
## The team each pick came from (the same as `order` unless it was traded).
## Empty means nobody traded picks.
var original: Array[Team] = []
## Every prospect, in no particular order.
var prospects: Array[Hero] = []
## The hero taken with each pick so far, in order; null for a pass.
var picks: Array = []
var scout_points := SCOUT_POINTS
var _scouted := {}


## The draft after `season_`, with its class of `team_count` picks' worth of
## prospects. It has no order yet (start).
static func create(team_count: int, season_: int, rng: RandomNumberGenerator,
		used_names: Dictionary = {}, generational_class := false) -> Draft:
	var draft := Draft.new()
	draft.season = season_
	for i in class_size(team_count):
		var hero := generate_prospect(rng, used_names, generational_class)
		draft.prospects.append(hero)
	return draft


## Starts the draft. `order_` is who picks when, `original_` whose picks
## those were.
func start(order_: Array[Team], original_: Array[Team]) -> void:
	order = order_.duplicate()
	original = original_.duplicate()


func has_started() -> bool:
	return not order.is_empty()


## How many prospects a draft with `team_count` picks has.
static func class_size(team_count: int) -> int:
	return team_count + EXTRA_PROSPECTS


# TUNE: chance of a prospect starting with each step of seasoning
# (PROSPECT_SEASONING_STEP mastery points per move each): about half come in
# fresh, a few with most of a rank II.
const PROSPECT_SEASONING_WEIGHTS := [0.5, 0.2, 0.13, 0.09, 0.05, 0.03]
const PROSPECT_SEASONING_STEP := 25


# TUNE: the chance a prospect is a generational talent (five stars): about one every few drafts, a few in a generational draft.
const GENERATIONAL_CHANCE := 0.015
const GENERATIONAL_CLASS_CHANCE := 0.1
# TUNE: in a generational draft, each other prospect's star grade is the
# best of this many rolls.
const GENERATIONAL_CLASS_GRADE_ROLLS := 2


## A prospect. `generational_class`: one for a generational draft.
static func generate_prospect(rng: RandomNumberGenerator, used_names: Dictionary = {},
		generational_class := false) -> Hero:
	var bonus := LeagueRules.prospect_seasoning_bonus(League.tier)
	var steps := rng.rand_weighted(PackedFloat32Array(PROSPECT_SEASONING_WEIGHTS))
	var chance := GENERATIONAL_CLASS_CHANCE if generational_class else GENERATIONAL_CHANCE
	var hero: Hero
	if rng.randf() < chance:
		hero = LeagueGenerator.generate_seasoned_hero(rng, bonus, used_names, Hero.MAX_STARS)
		hero.generational = true
	else:
		var grade := 0
		if generational_class:
			for i in GENERATIONAL_CLASS_GRADE_ROLLS:
				grade = maxi(grade, LeagueGenerator.roll_grade(rng))
		hero = LeagueGenerator.generate_seasoned_hero(rng, steps * PROSPECT_SEASONING_STEP + bonus, used_names, grade)
	hero.age = rng.randi_range(RetirementRules.PROSPECT_AGE.x, RetirementRules.PROSPECT_AGE.y)
	return hero


## Fisher-Yates with `rng`, so a seed reproduces the board.
static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = items[i]
		items[i] = items[j]
		items[j] = swap


## How good a prospect really is, now and later (Hero.outlook). AI teams
## pick by this.
static func value_of(hero: Hero) -> float:
	return hero.outlook()


# ----- reading the state -----

func is_complete() -> bool:
	return has_started() and picks.size() >= order.size()


## The team picking now, or null before the draft starts and once it's over.
func team_on_clock() -> Team:
	return order[picks.size()] if picks.size() < order.size() else null


## 1-based number of the pick being made now.
func current_pick_number() -> int:
	return picks.size() + 1


## 1-based number of `team`'s first pick, or 0 if they don't pick.
func pick_number_of(team: Team) -> int:
	return order.find(team) + 1


## 1-based number of `team`'s last pick, or 0 if they don't pick.
func last_pick_number_of(team: Team) -> int:
	return order.rfind(team) + 1


## The team the `index`th pick (0-based) came from.
func original_of(index: int) -> Team:
	return original[index] if index < original.size() else order[index]


## The hero `team` took, or null (not picked yet, or passed).
func pick_of(team: Team) -> Hero:
	var i := order.find(team)
	return picks[i] if i >= 0 and i < picks.size() else null


## 1-based pick number a prospect went at, or 0 if still available.
func pick_number_for(hero: Hero) -> int:
	return picks.find(hero) + 1


func is_available(hero: Hero) -> bool:
	return prospects.has(hero) and not picks.has(hero)


func available() -> Array[Hero]:
	return prospects.filter(func(h: Hero) -> bool: return not picks.has(h))


## Prospects nobody took. They become free agents.
func undrafted() -> Array[Hero]:
	return available()


# ----- scouting -----

func is_scouted(hero: Hero) -> bool:
	return _scouted.has(hero)


## Spends a scout point to reveal everything about a prospect.
func scout(hero: Hero) -> bool:
	if scout_points <= 0 or is_scouted(hero) or not prospects.has(hero):
		return false
	scout_points -= 1
	_scouted[hero] = true
	return true


# ----- picking -----

## Every rookie deal pays the league minimum (LeagueGenerator.SALARY_MIN),
## so the price gives nothing away about an unscouted prospect.
func rookie_salary(_hero: Hero) -> int:
	return LeagueGenerator.SALARY_MIN


## Why `team` can't draft `hero` now, or "" if they can.
func pick_blocked_reason(team: Team, hero: Hero) -> String:
	if team != team_on_clock():
		return "Not on the clock"
	if not is_available(hero):
		return "Already drafted"
	if not team.has_roster_space():
		return "Your roster is full" if team.is_player else "Roster full"
	return ""


## The team on the clock takes `hero` (null passes). Signs a rookie deal
## that starts next season. Returns false if the pick isn't allowed.
func make_pick(hero: Hero) -> bool:
	var team := team_on_clock()
	if team == null:
		return false
	if hero != null:
		if pick_blocked_reason(team, hero) != "":
			return false
		hero.contract = Contract.create(Contract.Kind.ROOKIE, rookie_salary(hero), ROOKIE_CONTRACT_SEASONS, season + 1)
		hero.contract.drafted_season = season
		hero.contract.drafted_tier = League.tier
		hero.contract.drafted_pick = current_pick_number()
		team.add_hero(hero)
	picks.append(hero)
	return true


## An AI team's pick: the best prospect it can sign, or a pass when its
## roster is already as big as AI teams keep (LeagueRules.ai_roster_size).
func ai_pick() -> void:
	var team := team_on_clock()
	if team == null:
		return
	if not team.is_player and team.roster_count() >= LeagueRules.ai_roster_size(League.tier).y:
		make_pick(null)
		return
	var options := available()
	options.sort_custom(func(a: Hero, b: Hero) -> bool: return value_of(a) > value_of(b))
	for hero in options:
		if pick_blocked_reason(team, hero) == "":
			make_pick(hero)
			return
	make_pick(null)


## Makes AI picks until it's `player`'s turn or the draft is over.
func sim_until(player: Team) -> void:
	while not is_complete() and team_on_clock() != player:
		ai_pick()
