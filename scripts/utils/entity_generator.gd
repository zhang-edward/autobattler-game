class_name EntityGenerator
extends RefCounted

const ABILITIES_PATH := "res://abilities/"
const STARTING_STAT_POINTS := 4
const ALL_STAT_KEYS := ["strength", "agility", "defense", "recovery"]

static func random_ability() -> Ability:
	return get_all_abilities().pick_random().duplicate()

static func random_ability_of_role(role: Ability.Role) -> Ability:
	var abilities_with_matching_role = get_all_abilities().filter(func(a: Ability): return a.roles.has(role))
	return abilities_with_matching_role.pick_random().duplicate()

static func generate_random_entity_configs(num_heroes: int, entity_type: EntityConfig.EntityType):
	var configs: Array[EntityConfig] = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(0, num_heroes):
		var rand_gender: EntityConfig.Gender = EntityConfig.Gender.MALE if randi_range(0, 1) == 0 else EntityConfig.Gender.FEMALE
		var rand_name := LeagueGenerator.generate_hero_name(rng)

		var abilities: Array[Ability] = [
			random_ability(),
			random_ability(),
			random_ability(),
			random_ability(),
			# random_ability_of_role(Ability.Role.OPENER),
			# random_ability_of_role(Ability.Role.COMBO),
			# random_ability_of_role(Ability.Role.COMBO),
			# random_ability_of_role(Ability.Role.COMBO),
		]

		var entity_config = EntityConfigBuilder.new() \
			.with_entity_type(entity_type) \
			.with_gender(rand_gender) \
			.with_entity_name(rand_name) \
			.with_abilities(abilities) \
			.build()
		for j in range(0, STARTING_STAT_POINTS):
			entity_config[ALL_STAT_KEYS.pick_random()] += 1
		var portrait_config = PortraitConfig.generate_random_portrait_config(entity_config.gender)
		entity_config.portrait_config = portrait_config
		entity_config.curr_health = entity_config.get_max_health()
		configs.append(entity_config)
	return configs

static func generate_enemy_config_at_level(level: int, num_enemies: int):
	var random_enemies = generate_random_entity_configs(num_enemies, EntityConfig.EntityType.VILLAIN)
	for e in random_enemies:
		e.level = level
		# simulate level ups
		for i in range(1, level):
			for j in range(0, 3):
				var random_stat = ALL_STAT_KEYS.pick_random()
				e[random_stat] += 1
		e.curr_health = e.get_max_health()
	return random_enemies

static func enhance_villain_stats(config: EntityConfig):
	pass

static func get_all_abilities():
	var all_abilities: Array[Ability] = []
	for file_name in ResourceLoader.list_directory(ABILITIES_PATH):
		if not file_name.ends_with(".tres"):
			continue
		var ability := load(ABILITIES_PATH + file_name) as Ability
		if ability != null:
			all_abilities.append(ability)
	return all_abilities
