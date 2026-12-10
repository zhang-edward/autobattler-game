class_name SkirmishRunner
extends Node

@export var skirmish_scene: PackedScene
@export var fight_time_limit := 90.0

@onready var _setup_layer: CanvasLayer = $SetupLayer
@onready var _fight_layer: CanvasLayer = $FightLayer
@onready var _hero_roster: SkirmishRunnerRoster = %HeroRoster
@onready var _villain_roster: SkirmishRunnerRoster = %VillainRoster
@onready var _copy_to_villains: Button = %CopyToVillains
@onready var _copy_to_heroes: Button = %CopyToHeroes
@onready var _hero_learn_set: OptionButton = %HeroLearnSet
@onready var _villain_learn_set: OptionButton = %VillainLearnSet
@onready var _load_preset_teams: Button = %LoadPresetTeams
@onready var _random_teams: Button = %RandomTeams
@onready var _fights: SpinBox = %Fights
@onready var _speed: OptionButton = %Speed
@onready var _report: TextEdit = %Report
@onready var _fight_button: Button = %FightButton
@onready var _results_label: Label = %ResultsLabel
@onready var _fight_status_label: Label = %FightStatusLabel
@onready var _stop_button: Button = %StopButton

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]

var _skirmish: Skirmish
var _stats: FightStats
var _fight_time := 0.0
var _fights_done := 0
var _hero_wins := 0
var _villain_wins := 0
var _total_length := 0.0
var _total_winner_hp := 0
var _hero_team_name := ""
var _villain_team_name := ""

func _ready() -> void:
	var last := SkirmishRunnerSetup.load_last()
	if last != null:
		_hero_roster.set_team(last.hero_team)
		_villain_roster.set_team(last.villain_team)
		_fights.value = last.fights
	_hero_roster.changed.connect(_refresh_fight_button)
	_villain_roster.changed.connect(_refresh_fight_button)
	_copy_to_villains.pressed.connect(func(): _villain_roster.set_team(_hero_roster.team()))
	_copy_to_heroes.pressed.connect(func(): _hero_roster.set_team(_villain_roster.team()))
	for picker in [_hero_learn_set, _villain_learn_set]:
		for archetype_name in EntityConfig.EntityPowerType.keys():
			picker.add_item(archetype_name.capitalize())
	_villain_learn_set.selected = 1
	_load_preset_teams.pressed.connect(_load_matchup.bind(false))
	_random_teams.pressed.connect(_load_matchup.bind(true))
	for speed in SPEEDS:
		_speed.add_item("%dx" % speed)
	_fight_button.pressed.connect(_start_run)
	_stop_button.pressed.connect(_finish_run)
	_refresh_fight_button()

func _exit_tree() -> void:
	_save_setup()
	Skirmish.set_game_speed(1.0)

func _process(delta: float) -> void:
	if _skirmish == null or _skirmish._finished:
		return
	_fight_time += delta

func _save_setup() -> void:
	var setup := SkirmishRunnerSetup.new()
	setup.hero_team = _hero_roster.team()
	setup.villain_team = _villain_roster.team()
	setup.fights = int(_fights.value)
	setup.save()

func _load_matchup(random: bool) -> void:
	_hero_roster.set_team(_learn_set_team(_hero_learn_set.selected, random))
	_villain_roster.set_team(_learn_set_team(_villain_learn_set.selected, random))

## The saved team named after the archetype, or random fighters from its learn set
func _learn_set_team(archetype: int, random: bool) -> TeamLoadout:
	var team_name: String = EntityConfig.EntityPowerType.keys()[archetype].capitalize()
	if not random and TeamLoadout.saved_names().has(team_name):
		return TeamLoadout.load_named(team_name)
	var team := TeamLoadout.new()
	team.team_name = ("Random %s" if random else "%s") % team_name
	for i in SkirmishRunnerRoster.MAX_FIGHTERS:
		team.fighters.append(FighterLoadout.random(archetype))
	return team

func _start_run() -> void:
	_save_setup()
	_hero_team_name = _hero_roster.team().team_name
	_villain_team_name = _villain_roster.team().team_name
	_stats = FightStats.new()
	Skirmish.set_game_speed(SPEEDS[_speed.selected])
	_fights_done = 0
	_hero_wins = 0
	_villain_wins = 0
	_total_length = 0.0
	_total_winner_hp = 0
	_setup_layer.hide()
	_fight_layer.show()
	_start_fight()

func _start_fight() -> void:
	_fight_status_label.text = "Fight %d/%d | %s" % [_fights_done + 1, int(_fights.value), _results_text()]
	var heroes := _hero_roster.entity_configs()
	var villains := _villain_roster.entity_configs()
	_fight_time = 0.0
	_skirmish = skirmish_scene.instantiate() as Skirmish
	_skirmish.hero_configs = heroes.slice(0, 1)
	_skirmish.bench_configs = heroes.slice(1)
	_skirmish.villain_configs = villains.slice(0, 1)
	_skirmish.villain_bench_configs = villains.slice(1)
	_skirmish.time_limit = fight_time_limit
	# Nobody's at the controls: both sides tag on their own.
	_skirmish.auto_tag_side_a = true
	add_child(_skirmish)
	var hero_name := _hero_team_name if not _hero_team_name.is_empty() else "Hero team"
	var villain_name := _villain_team_name if not _villain_team_name.is_empty() and _villain_team_name != _hero_team_name else "Villain team"
	_stats.watch(_skirmish, hero_name, villain_name)
	# After the stats, so they record this fight before the next one starts
	_skirmish.finished.connect(_on_fight_finished)

func _on_fight_finished(winner: Skirmish.Side) -> void:
	if winner == Skirmish.Side.A:
		_hero_wins += 1
	else:
		_villain_wins += 1
	_total_length += _fight_time
	_total_winner_hp += _skirmish.health_for(winner).value
	_end_fight()

func _end_fight() -> void:
	# Out of the tree now: at 2x and 4x it would otherwise keep running for the rest of this frame
	remove_child(_skirmish)
	_skirmish.queue_free()
	_skirmish = null
	_fights_done += 1
	if _fights_done >= int(_fights.value):
		_finish_run()
	else:
		_start_fight()

func _finish_run() -> void:
	if _skirmish != null:
		remove_child(_skirmish)
		_skirmish.queue_free()
		_skirmish = null
	Skirmish.set_game_speed(1.0)
	_results_label.text = _results_text()
	if _stats != null and not _stats.fights.is_empty():
		_report.text = _stats.report()
		_report.show()
	_fight_layer.hide()
	_setup_layer.show()

func _results_text() -> String:
	var decided := maxi(_hero_wins + _villain_wins, 1)
	return "Hero%s %d | Villain%s %d | Avg length %ds | Avg winner HP %d" % [
		" (%s)" % _hero_team_name if not _hero_team_name.is_empty() else "",
		_hero_wins,
		" (%s)" % _villain_team_name if not _villain_team_name.is_empty() else "",
		_villain_wins,
		roundi(_total_length / decided),
		roundi(float(_total_winner_hp) / decided),
	]

func _refresh_fight_button() -> void:
	var hero_points := _hero_roster.points()
	var villain_points := _villain_roster.points()
	if not _hero_roster.every_fighter_has_moves() or not _villain_roster.every_fighter_has_moves():
		_fight_button.text = "Every fighter needs a move"
		_fight_button.disabled = true
	elif hero_points != villain_points:
		_fight_button.text = "Fight (points %d vs %d)" % [hero_points, villain_points]
		_fight_button.disabled = false
	else:
		_fight_button.text = "Fight"
		_fight_button.disabled = false
