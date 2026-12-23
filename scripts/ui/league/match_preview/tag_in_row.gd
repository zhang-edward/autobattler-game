class_name TagInRow
extends PanelContainer

## One support on the match preview's bench: name and archetype, and their
## assist and reaction. The player's rows have a ⇅ button to change who it
## is.

signal swap_pressed(slot: int, button: Button)

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/match_preview/tag_in_row.tscn"

## The hero's slot in the lineup (1 = first on the bench).
var slot := 1


static func create(hero: Hero, slot_: int, is_player: bool) -> TagInRow:
	var row := (load(SCENE) as PackedScene).instantiate() as TagInRow
	row.setup(hero, slot_, is_player)
	return row


func _ready() -> void:
	%Swap.pressed.connect(func() -> void: swap_pressed.emit(slot, %Swap))


func setup(hero: Hero, slot_: int, is_player: bool) -> void:
	slot = slot_
	(%Name as Label).text = hero.hero_name
	var injured := %Injured as Control
	injured.visible = League.is_injured(hero)
	if injured.visible:
		injured.tooltip_text = "Injured (%s): has to play, so fights at %d%% health and damage" % [League.injury_text(hero).to_lower(), roundi(League.INJURY_MULTIPLIER * 100)]
	(%Info as Label).text = "Lv %d · Age %d · %s" % [hero.level, hero.age, hero.type_text()]
	var config := EntityConfig.from_hero(hero)
	var assist := %Assist as Pill
	assist.visible = hero.assist_move != null
	if assist.visible:
		assist.text = Mastery.label(hero.assist_move.ability_name, config.rank_of(Mastery.ASSIST))
		assist.move = MoveInfo.for_assist(hero.assist_move, config)
	var reaction := %Reaction as Pill
	reaction.visible = hero.reaction != null
	if reaction.visible:
		reaction.text = Mastery.label(hero.reaction.reaction_name, config.rank_of(Mastery.REACTION))
		reaction.move = MoveInfo.for_reaction(hero.reaction, config)
	(%Swap as Control).visible = is_player
