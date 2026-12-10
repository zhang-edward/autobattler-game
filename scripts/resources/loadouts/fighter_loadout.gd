class_name FighterLoadout
extends Resource

## One fighter's build in the skirmish runner. Saved by name to load again later.

const SAVE_DIR := "res://debug/loadouts/fighters/"

@export var loadout_name := ""
## The archetype (EntityConfig.EntityPowerType) whose learn set the moves come from. -1: any move.
@export var archetype := -1
@export var launch := 0
@export var hitstun := 0
@export var dash := 0
@export var defense := 0
@export var recovery := 0
@export var abilities: Array[Ability] = []
@export var tag_in_ability: Ability
@export var tag_out_ability: Ability
@export var passive: Passive

static func saved_names() -> PackedStringArray:
	return TeamLoadout.names_in(SAVE_DIR)

static func load_named(name: String) -> FighterLoadout:
	var loaded := ResourceLoader.load(SAVE_DIR + name + ".tres", "", ResourceLoader.CACHE_MODE_REPLACE) as FighterLoadout
	return loaded.copy() if loaded != null else null

static func random(archetype_ := -1) -> FighterLoadout:
	var loadout := FighterLoadout.new()
	loadout.archetype = archetype_
	var all: Array[Ability] = EntityGenerator.get_all_abilities()
	all.assign(all.filter(loadout.can_learn))
	all.shuffle()
	loadout.abilities.assign(all.slice(0, 4))
	var stats := ["launch", "hitstun", "dash", "defense", "recovery"]
	for i in EntityGenerator.STARTING_STAT_POINTS:
		var stat: String = stats.pick_random()
		loadout.set(stat, loadout.get(stat) + 1)
	return loadout

func save_as(name: String) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var saved := copy()
	saved.loadout_name = name
	return ResourceSaver.save(saved, SAVE_DIR + name.validate_filename() + ".tres")

func can_learn(ability: Ability) -> bool:
	return archetype < 0 or ability.learnable_by(archetype)

## The archetype's name, or "Any" without one
func learn_set_name() -> String:
	return "Any" if archetype < 0 else EntityConfig.EntityPowerType.keys()[archetype].capitalize()

func points() -> int:
	return launch + hitstun + dash + defense + recovery

func copy() -> FighterLoadout:
	var c := FighterLoadout.new()
	c.copy_from(self)
	return c

func copy_from(other: FighterLoadout) -> void:
	loadout_name = other.loadout_name
	archetype = other.archetype
	launch = other.launch
	hitstun = other.hitstun
	dash = other.dash
	defense = other.defense
	recovery = other.recovery
	abilities = other.abilities.duplicate()
	tag_in_ability = other.tag_in_ability
	tag_out_ability = other.tag_out_ability
	passive = other.passive

func to_entity_config(entity_type: EntityConfig.EntityType, fallback_name: String) -> EntityConfig:
	var config: EntityConfig = EntityGenerator.generate_random_entity_configs(1, entity_type)[0]
	config.entity_name = loadout_name if not loadout_name.is_empty() else fallback_name
	config.launch = launch
	config.hitstun = hitstun
	config.dash = dash
	config.defense = defense
	config.recovery = recovery
	if archetype >= 0:
		config.entity_power_type = archetype
	config.abilities = abilities.duplicate()
	config.tag_in_ability = tag_in_ability
	config.tag_out_ability = tag_out_ability
	if passive != null:
		config.passives.assign([passive])
	config.curr_health = config.get_max_health()
	return config
