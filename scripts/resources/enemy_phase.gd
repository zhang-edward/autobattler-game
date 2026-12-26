class_name EnemyPhase
extends Resource

## What an elite or boss can do from a certain health down (see EnemyPhases).
## Replaces the phase before it, so a trait that stays has to be in both.

## Share of max health it starts at
@export var below_health := 1.0
## Pops up over the enemy when it starts
@export var popup := ""
@export var trait_text := ""
@export var tint := Color.TRANSPARENT
## Stays close and attacks twice as often
@export var rushes := false
@export var regen_per_second := 0
## How far it stays from the player between attacks, unless it rushes. 0: like any enemy.
@export var distance := 0.0
@export_group("Boss attacks")
@export var attacks: Array[BossAttack] = []
@export var attack_seconds := 6.0
@export_group("Traits")
## See EntityConfig
@export var flinch_damage := 0
@export var is_stagger_immune := false
@export var light_resistance := 0.0
@export var thorns_damage := 0
@export var type_resistance := 0.0
