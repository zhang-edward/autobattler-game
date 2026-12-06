class_name TagInRow
extends PanelContainer

## One tag-in on the match preview: name, level and power type, and the
## move they leap in with. The player's rows have a ⇅ button to change who
## it is.

signal swap_pressed(slot: int, button: Button)

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/match_preview/tag_in_row.tscn"

## The hero's slot in the lineup (1 = first tag-in).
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
		injured.tooltip_text = "Injured (%s): has to play, so fights at %d%% of their stats" % [League.injury_text(hero).to_lower(), roundi(League.INJURY_STAT_MULTIPLIER * 100)]
	(%Info as Label).text = "%s · %s" % ["Lv %d" % hero.level, Hero.power_type_name(hero.power_type)]
	var tag_move := %TagMove as Pill
	tag_move.visible = hero.tag_in_move != null
	if hero.tag_in_move != null:
		var info := MoveInfo.for_tag_in(hero.tag_in_move, EntityConfig.from_hero(hero))
		tag_move.text = info.move_name
		tag_move.tooltip_text = info.description
	(%Swap as Control).visible = is_player
