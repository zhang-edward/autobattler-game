class_name EffectManager
extends Node2D

static var instance: EffectManager
static var _effect_scene: PackedScene = preload("res://prefabs/effect.tscn")
static var _damage_number_scene: PackedScene = preload("res://prefabs/damage_number.tscn")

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
	effect.scale *= randf_range(0.9, 1.1)
	effect.play()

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
