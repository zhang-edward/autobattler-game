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
@export var has_attack_armor := false
@export var thorns_damage := 0
@export var type_resistance := 0.0
@export var repeat_damage := 0
@export_group("Summons")
@export var summon: EnemyType
@export var summon_count := 2
@export var summon_seconds := 12.0
## No more than this many at once
@export var summon_limit := 4
## Takes far less damage while any of them are alive, and enrages once they're
## all dead. New ones only come `summon_seconds` after that.
@export var is_guarded := false
## How much less damage it takes for each of them alive, 0 to 1
@export var protection_per_summon := 0.0
## How much it heals a second for each of them alive
@export var regen_per_summon := 0
