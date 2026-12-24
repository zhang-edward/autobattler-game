class_name LeagueGenerator
extends RefCounted

## Generates random heroes and teams. Every function takes a
## RandomNumberGenerator, so a seed reproduces the same league.
## (Portraits use the global RNG and aren't reproduced. They're cosmetic.)

## The player's team until they name their own (the New Game screen).
const PLAYER_IDENTITY := ["Bayside Bolts", "BB", Color("f5a04a")]
## Each league's AI teams: name, badge abbreviation and badge colour. No
## team is in two leagues. A league's colours are picked to look different
## from each other and from the ones on offer for the player's team
## (NewGameScreen.COLORS). There must be one fewer than
## LeagueRules.TEAM_COUNT.
const TEAM_IDENTITIES := {
	LeagueRules.Tier.ROOKIE: [
		["Millbrook Mules", "MM", Color("9c7b5e")],
		["Cedar Creek Otters", "CO", Color("3f9447")],
		["Sandy Point Pelicans", "SP", Color("e3c98c")],
		["Copper Canyon Coyotes", "CY", Color("ff5310")],
		["Willow Bend Foxes", "WF", Color("e0335f")],
		["Lakeside Lynx", "LL", Color("5cb4ff")],
		["Harvest Hill Hornets", "HH", Color("ffe03a")],
	],
	LeagueRules.Tier.INTERMEDIATE: [
		["Stonebridge Stallions", "ST", Color("c3cad6")],
		["Silver Lake Sharks", "SL", Color("7389a8")],
		["Blackwood Bears", "BW", Color("9c7b5e")],
		["Riverside Rhinos", "RH", Color("4a78ff")],
		["Highland Falcons", "HF", Color("3f9447")],
		["Coral Bay Krakens", "KB", Color("f23fc4")],
		["Ashford Vipers", "AV", Color("1fa99a")],
		["Mesa Verde Bison", "MV", Color("e3c98c")],
		["Windmere Wolves", "WM", Color("8d5cf6")],
		["Ironwood Elks", "IE", Color("b5562f")],
		["Sunport Scorpions", "SU", Color("ffe03a")],
	],
	LeagueRules.Tier.PRO: [
		["Gale Riders", "GR", Color("1fa99a")],
		["Iron Harbor Titans", "IH", Color("7389a8")],
		["Skyline Strikers", "SS", Color("5cb4ff")],
		["Ember City Wardens", "EC", Color("ff5310")],
		["Crimson Comets", "CC", Color("e0335f")],
		["Northgate Owls", "NO", Color("8d5cf6")],
		["Redwood Rangers", "RW", Color("3f9447")],
		["Steel Valley Sentinels", "SV", Color("c3cad6")],
		["Cobalt Coast Kings", "CK", Color("4a78ff")],
		["Dustbowl Drifters", "DD", Color("e3c98c")],
		["Frostpeak Yetis", "FY", Color("b9f1fa")],
		["Granite Peak Golems", "GP", Color("9c7b5e")],
		["Neon Harbor Hex", "NH", Color("f23fc4")],
		["Thunder Bay Ravens", "TB", Color("ffe03a")],
		["Rustwater Rams", "RR", Color("b5562f")],
	],
}

# TUNE: the player's starting roster size (the roster mockups show 4 of 6
# spots filled). AI teams vary (LeagueRules.ai_roster_size).
const STARTING_ROSTER_SIZE := 4
# TUNE: how far a team's heroes' seasoning is from the team's
# (LeagueRules.team_seasoning_range), in mastery points per move.
const TEAM_SEASONING_SPREAD := 120
# TUNE: a seasoned hero's moves don't all have the same points: each gets
# the hero's seasoning times a roll in this range.
const SEASONING_MOVE_SPREAD := Vector2(0.6, 1.3)
# TUNE: the share of a hero's seasoning that the attacks they learned along
# the way get.
const LEARNED_SEASONING := 0.5
# TUNE: EXP per point of seasoning. A match earns a hero about 30 EXP and
# an average move about 18 mastery points.
const XP_PER_SEASONING := 1.7

## One-word hero names are a prefix plus a suffix ("Ironjaw", "Dustdevil").
const NAME_PREFIXES: Array[String] = [
	"Iron", "Dust", "Patch", "Hull", "Rip", "Mind", "Star", "Glim", "Quick",
	"Storm", "Night", "Ember", "Frost", "Volt", "Grit", "Shade", "Brick", "Flint",
]
const NAME_SUFFIXES: Array[String] = [
	"jaw", "devil", "work", "breaker", "tide", "well", "ling", "mer", "line",
	"fist", "wing", "spark", "guard", "fall", "shot", "hook", "mark", "crest",
]
## Two-word hero names are an adjective plus a noun ("Rook Sentry", "Quiet Lantern").
const NAME_ADJECTIVES: Array[String] = [
	"Rook", "Quiet", "Nova", "Silent", "Crimson", "Lucky", "Hollow", "Golden",
	"Wild", "Atomic", "Velvet", "Grim", "Bright", "Copper",
]
const NAME_NOUNS: Array[String] = [
	"Sentry", "Lantern", "Kane", "Torque", "Pike", "Moth", "Bulwark", "Comet",
	"Anvil", "Specter", "Warden", "Viper", "Echo", "Ballast",
]

# TUNE: chance that a hero has 1..5 stars (Hero.stars). 5-star heroes are
# about 1 in 50.
const STAR_WEIGHTS := [0.30, 0.35, 0.22, 0.11, 0.02]

# TUNE: salaries run from SALARY_MIN to SALARY_MAX. A hero's place in that
# range comes from their overall rating (Hero.overall_rating: mostly their
# ranks) against SALARY_RATING_RANGE (from a fresh 1-star prospect to a
# seasoned 5-star in the Pro League; one scale for every league, so a hero's price doesn't
# jump when their team is promoted), and the curve is steep (SALARY_CURVE): most heroes earn well under half the
# top salary, and stars cost a lot more.
const SALARY_MIN := 20
const SALARY_MAX := 180
const SALARY_CURVE := 1.5
const SALARY_RATING_RANGE := Vector2(5.0, 75.0)
const SALARY_ROUNDING := 1
const CONTRACT_LENGTH_RANGE := Vector2i(1, 3)

const ABILITIES_PATH := "res://abilities/"
const REACTIONS_PATH := "res://reactions/"
const ASSISTS_PATH := "res://assists/"

static var _all_abilities: Array[Ability] = []
static var _all_reactions: Array[ReactionAbility] = []
static var _all_assists: Array[Ability] = []


## A new hero with random stars, every move at rank I, and no contract.
## `grade` sets the stars (0 rolls them).
static func generate_hero(rng: RandomNumberGenerator, used_names: Dictionary = {}, grade := 0) -> Hero:
	var hero := Hero.new()
	hero.hero_name = generate_hero_name(rng, used_names)
	hero.power_type = rng.randi_range(0, Hero.PowerType.size() - 1) as Hero.PowerType
	hero.archetype = rng.randi_range(0, Ability.Archetype.size() - 1) as Ability.Archetype
	hero.gender = EntityConfig.Gender.MALE if rng.randf() < 0.5 else EntityConfig.Gender.FEMALE
	hero.portrait_config = PortraitConfig.generate_random_portrait_config(hero.gender)
	hero.stars = grade if grade > 0 else roll_grade(rng)
	hero.age = rng.randi_range(RetirementRules.YOUNG_AGE.x, RetirementRules.YOUNG_AGE.y)
	assign_moves(hero, rng)
	return hero


## Stars (1-5) by STAR_WEIGHTS.
static func roll_grade(rng: RandomNumberGenerator) -> int:
	return rng.rand_weighted(PackedFloat32Array(STAR_WEIGHTS)) + 1


## Gives a hero their attacks for life, from their archetype's moves
## (MoveRules), a random assist, and a random reaction. Call
## again if the archetype changes.
static func assign_moves(hero: Hero, rng: RandomNumberGenerator) -> void:
	hero.moves = MoveRules.roll_attacks(hero.archetype, rng)
	hero.roll_assist_move(rng)
	var reactions := all_reactions()
	hero.reaction = reactions[rng.randi() % reactions.size()] if not reactions.is_empty() else null


## Every move in res://abilities/, sorted by file name so picks are
## reproducible with a seed. Loaded once.
static func all_abilities() -> Array[Ability]:
	if _all_abilities.is_empty():
		var file_names := Array(ResourceLoader.list_directory(ABILITIES_PATH))
		file_names.sort()
		for file_name: String in file_names:
			if file_name.ends_with(".tres"):
				var ability := load(ABILITIES_PATH + file_name) as Ability
				if ability != null:
					_all_abilities.append(ability)
	return _all_abilities


## Every reaction in res://reactions/, sorted by file name. Loaded once.
static func all_reactions() -> Array[ReactionAbility]:
	if _all_reactions.is_empty():
		var file_names := Array(ResourceLoader.list_directory(REACTIONS_PATH))
		file_names.sort()
		for file_name: String in file_names:
			if file_name.ends_with(".tres"):
				var reaction := load(REACTIONS_PATH + file_name) as ReactionAbility
				if reaction != null:
					_all_reactions.append(reaction)
	return _all_reactions


## Every assist move in res://assists/, sorted by file name. Loaded once.
static func all_assists() -> Array[Ability]:
	if _all_assists.is_empty():
		var file_names := Array(ResourceLoader.list_directory(ASSISTS_PATH))
		file_names.sort()
		for file_name: String in file_names:
			if file_name.ends_with(".tres"):
				var ability := load(ASSISTS_PATH + file_name) as Ability
				if ability != null:
					_all_assists.append(ability)
	return _all_assists


# TUNE: star weights for the New Game's starting-hero choices: they're
# meant to be stars to build around, so they skew high.
const STARTING_STAR_WEIGHTS := [0.0, 0.1, 0.4, 0.4, 0.1]


## The New Game's starting-hero choices: one fresh, high-star hero of each
## archetype.
static func generate_starting_hero_choices(rng: RandomNumberGenerator, used_names: Dictionary = {}) -> Array[Hero]:
	var choices: Array[Hero] = []
	for archetype in Ability.Archetype.values():
		var stars := rng.rand_weighted(PackedFloat32Array(STARTING_STAR_WEIGHTS)) + 1
		var hero := generate_hero(rng, used_names, stars)
		hero.archetype = archetype
		assign_moves(hero, rng)
		choices.append(hero)
	return choices


## A hero whose moves already have about `seasoning` mastery points each
## (before their star rate), as if they'd played that long.
static func generate_seasoned_hero(rng: RandomNumberGenerator, seasoning: int, used_names: Dictionary = {}, grade := 0) -> Hero:
	var hero := generate_hero(rng, used_names, grade)
	season_hero(hero, seasoning, rng)
	hero.age = RetirementRules.generated_age(seasoning, rng)
	return hero


## Adds about `seasoning` mastery points to each of the hero's moves (times
## their star rate and a roll in SEASONING_MOVE_SPREAD), ranked up to the
## league's cap, and the EXP that much play earns (XP_PER_SEASONING), up to
## the league's level cap. The attacks their levels taught were learned
## along the way, so they get LEARNED_SEASONING of the points.
static func season_hero(hero: Hero, seasoning: int, rng: RandomNumberGenerator) -> void:
	if seasoning <= 0:
		return
	for key in hero.mastery_keys():
		var spread := rng.randf_range(SEASONING_MOVE_SPREAD.x, SEASONING_MOVE_SPREAD.y)
		hero.add_mastery(key, roundi(seasoning * spread * Mastery.star_rate(hero.stars)), League.rank_cap())
	var xp_spread := rng.randf_range(SEASONING_MOVE_SPREAD.x, SEASONING_MOVE_SPREAD.y)
	hero.add_xp(roundi(seasoning * XP_PER_SEASONING * xp_spread * Mastery.star_rate(hero.stars)), League.level_cap())
	var known := hero.moves.duplicate()
	hero.learn_pending_attacks(rng)
	for ability in hero.moves:
		if known.has(ability):
			continue
		var spread := rng.randf_range(SEASONING_MOVE_SPREAD.x, SEASONING_MOVE_SPREAD.y)
		hero.add_mastery(Mastery.move_key(ability), roundi(seasoning * LEARNED_SEASONING * spread * Mastery.star_rate(hero.stars)), League.rank_cap())


# TUNE: the New Game's veterans have this much seasoning, to give a fresh
# star a fighting chance in season 1.
const VETERAN_SEASONING_RANGE := Vector2i(80, 180)


static func generate_veteran(rng: RandomNumberGenerator, used_names: Dictionary = {}) -> Hero:
	var hero := generate_seasoned_hero(rng, rng.randi_range(VETERAN_SEASONING_RANGE.x, VETERAN_SEASONING_RANGE.y), used_names)
	hero.age = rng.randi_range(RetirementRules.VETERAN_AGE.x, RetirementRules.VETERAN_AGE.y)
	return hero


## A name not already in `used_names`. Adds the new name to it.
static func generate_hero_name(rng: RandomNumberGenerator, used_names: Dictionary = {}) -> String:
	for attempt in 100:
		var hero_name: String
		if rng.randf() < 0.5:
			hero_name = _pick(rng, NAME_PREFIXES) + _pick(rng, NAME_SUFFIXES)
		else:
			hero_name = _pick(rng, NAME_ADJECTIVES) + " " + _pick(rng, NAME_NOUNS)
		if not used_names.has(hero_name):
			used_names[hero_name] = true
			return hero_name
	# Every combination tried was taken: fall back to a numbered name.
	var fallback := "Hero %d" % (used_names.size() + 1)
	used_names[fallback] = true
	return fallback


## A hero's market salary, from their overall rating.
static func salary_for(hero: Hero) -> int:
	var range_ := SALARY_RATING_RANGE
	var t := clampf((hero.overall_rating() - range_.x) / (range_.y - range_.x), 0.0, 1.0)
	var raw := SALARY_MIN + (SALARY_MAX - SALARY_MIN) * pow(t, SALARY_CURVE)
	return int(floor(raw / SALARY_ROUNDING)) * SALARY_ROUNDING


## A team with `roster_size` heroes on standard contracts that fit the AI
## payroll budget. The team gets a seasoning, and its heroes are spread
## around it (TEAM_SEASONING_SPREAD).
static func generate_team(rng: RandomNumberGenerator, identity: Array,
		season: int = 1, used_names: Dictionary = {}, roster_size: int = STARTING_ROSTER_SIZE) -> Team:
	var team := Team.create(identity[0], identity[1], identity[2])
	var range_ := LeagueRules.team_seasoning_range(League.tier)
	var center := rng.randi_range(range_.x, range_.y)
	for i in roster_size:
		var hero := generate_seasoned_hero(rng, team_hero_seasoning(rng, center), used_names)
		var length := mini(rng.randi_range(CONTRACT_LENGTH_RANGE.x, CONTRACT_LENGTH_RANGE.y), maxi(hero.max_contract_seasons(season, season), 1))
		hero.contract = Contract.create(Contract.Kind.STANDARD, salary_for(hero), length, season)
		team.add_hero(hero)
	_fit_payroll_to_cap(team, LeagueRules.ai_payroll_budget(League.tier))
	return team


## A seasoning for a hero on a team whose seasoning is `center`.
static func team_hero_seasoning(rng: RandomNumberGenerator, center: int) -> int:
	return maxi(center + rng.randi_range(-TEAM_SEASONING_SPREAD, TEAM_SEASONING_SPREAD), 0)


## All the teams in a league of League.tier: its own (TEAM_IDENTITIES, in a
## random order) and the player's at `player_index`. The player's starts with
## STARTING_ROSTER_SIZE heroes, and AI teams with a size rolled from
## LeagueRules.ai_roster_size. `used_names` are hero names already taken.
static func generate_league_teams(rng: RandomNumberGenerator, player_index: int = 0, season: int = 1,
		used_names: Dictionary = {}) -> Array[Team]:
	var identities: Array = TEAM_IDENTITIES[League.tier].duplicate()
	Draft._shuffle(identities, rng)
	var teams: Array[Team] = []
	var sizes := LeagueRules.ai_roster_size(League.tier)
	for i in LeagueRules.team_count(League.tier):
		var identity: Array = PLAYER_IDENTITY if i == player_index else identities.pop_front()
		var size := STARTING_ROSTER_SIZE if i == player_index else rng.randi_range(sizes.x, sizes.y)
		var team := generate_team(rng, identity, season, used_names, size)
		team.is_player = i == player_index
		teams.append(team)
	return teams


## Scales salaries down if the roster is over the cap.
static func _fit_payroll_to_cap(team: Team, cap: int) -> void:
	var payroll := team.payroll()
	if payroll <= cap:
		return
	var scale := float(cap) / payroll
	for hero in team.roster:
		hero.contract.salary = int(floor(hero.contract.salary * scale / SALARY_ROUNDING)) * SALARY_ROUNDING


static func _pick(rng: RandomNumberGenerator, options: Array[String]) -> String:
	return options[rng.randi_range(0, options.size() - 1)]
