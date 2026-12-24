class_name EffectManager
extends Node2D

const HIT_MARK_COUNT := 4
const HIT_MARK_SPRAY_ANGLE := -PI / 4
const HIT_MARK_SPREAD := PI

static var instance: EffectManager
static var _effect_scene: PackedScene = preload("res://prefabs/effect.tscn")
static var _hit_mark_scene: PackedScene = preload("res://prefabs/hit_mark_effect.tscn")
static var _hit_spark_scene: PackedScene = preload("res://prefabs/hit_spark_effect.tscn")
static var _damage_number_scene: PackedScene = preload("res://prefabs/damage_number.tscn")
static var _dash_dust_scene: PackedScene = preload("res://prefabs/dash_dust_effect.tscn")

func _ready() -> void:
	instance = self

func _exit_tree() -> void:
	if instance == self:
		instance = null

static func spawn_effect(config: EffectConfig) -> void:
	if instance == null:
		return
	var effect: Effect = _effect_scene.instantiate()
	instance.add_child(effect)
	effect.global_position = config.pos + Vector2(randf_range(-20, 20), randf_range(-20, 20))
	effect.sprite_frames = config.anim
	effect.rotation = config.dir.angle() + randf_range(-config.angle_range_rad / 2, config.angle_range_rad / 2)
	effect.scale *= randf_range(0.9, 1.1) * SkirmishEntity.BODY_SCALE
	effect.play()

static func spawn_hit_marks(pos: Vector2, dir: Vector2, ramp: GradientTexture1D) -> void:
	if instance == null:
		return
	for i in HIT_MARK_COUNT:
		var hit_mark: HitMarkEffect = _hit_mark_scene.instantiate()
		hit_mark.init(ramp)
		instance.add_child(hit_mark)
		hit_mark.global_position = pos
		hit_mark.rotation = dir.angle() - HIT_MARK_SPRAY_ANGLE + randf_range(-HIT_MARK_SPREAD / 2, HIT_MARK_SPREAD / 2)
		hit_mark.scale *= randf_range(0.8, 1.5) * SkirmishEntity.BODY_SCALE
		hit_mark.speed_scale = randf_range(0.8, 1.2)

static func spawn_hit_spark(pos: Vector2, dir: Vector2, ramp: GradientTexture1D) -> void:
	if instance == null:
		return
	var hit_spark: HitSparkEffect = _hit_spark_scene.instantiate()
	hit_spark.init(ramp)
	instance.add_child(hit_spark)
	hit_spark.global_position = pos
	hit_spark.rotation = randf() * TAU
	hit_spark.scale *= SkirmishEntity.BODY_SCALE

static func spawn_dash_dust(pos: Vector2, direction: float) -> void:
	if instance == null:
		return
	var dash_dust: Effect = _dash_dust_scene.instantiate()
	instance.add_child(dash_dust)
	dash_dust.global_position = pos
	dash_dust.scale *= SkirmishEntity.BODY_SCALE
	dash_dust.scale.x *= direction
	dash_dust.play()

static func spawn_blast(pos: Vector2, radius: float) -> void:
	if instance == null:
		return
	var blast := BlastEffect.new()
	blast.radius = radius
	instance.add_child(blast)
	blast.global_position = pos

static func spawn_damage_number(pos: Vector2, damage: int, color := Color.WHITE) -> void:
	if instance == null:
		return
	var damage_number: DamageNumber = _damage_number_scene.instantiate()
	instance.add_child(damage_number)
	damage_number.global_position = pos + Vector2(randf_range(-20, 20), randf_range(-10, 10))
	damage_number.play(damage, color)

## A floating text pop in the damage number style, e.g. a heal amount.
static func spawn_popup(pos: Vector2, text: String, color: Color) -> void:
	if instance == null:
		return
	var popup: DamageNumber = _damage_number_scene.instantiate()
	instance.add_child(popup)
	popup.global_position = pos
	popup.play_text(text, color)
