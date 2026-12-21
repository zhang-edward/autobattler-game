class_name LeadCard
extends PanelContainer

## A match preview side's lead (mockup 01): name, power type and stars, the
## super box, then the rest of the moveset with each move's power. The
## player's card has a ⇅ button to change the lead.

signal swap_pressed(button: Button)

## Loaded on use: the scene uses this script, so a preload would be circular.
const SCENE := "res://prefabs/ui/league/match_preview/lead_card.tscn"


static func create(hero: Hero, is_player: bool) -> LeadCard:
	var card := (load(SCENE) as PackedScene).instantiate() as LeadCard
	card.setup(hero, is_player)
	return card


func _ready() -> void:
	%Swap.pressed.connect(func() -> void: swap_pressed.emit(%Swap))


func setup(hero: Hero, is_player: bool) -> void:
	(%Name as Label).text = hero.hero_name
	var injured := %Injured as Control
	injured.visible = League.is_injured(hero)
	if injured.visible:
		injured.tooltip_text = "Injured (%s): has to play, so fights at %d%% health and damage" % [League.injury_text(hero).to_lower(), roundi(League.INJURY_MULTIPLIER * 100)]
	var archetype := %ArchetypePill as Pill
	archetype.text = hero.type_text()
	archetype.color = UIStyle.ARCHETYPE_COLORS[hero.archetype]
	(%Stars as Label).text = UIStyle.star_text(hero.stars)
	(%Swap as Control).visible = is_player
	var moves := %Moves as VBoxContainer
	for child in moves.get_children():
		child.queue_free()
	var moveset := MoveInfo.moveset(hero)
	for info in moveset:
		if info.kind == MoveInfo.Kind.SUPER:
			moves.add_child(MoveRow.create_super_card(info))
	for info in moveset:
		if info.kind == MoveInfo.Kind.ATTACK:
			moves.add_child(MoveRow.create(info, false, true))
	# What they'd bring as a support instead.
	for info in moveset:
		if info.kind == MoveInfo.Kind.ASSIST or info.kind == MoveInfo.Kind.REACTION:
			# The tooltip says what sets off a reaction.
			info.subline = ""
			moves.add_child(MoveRow.create(info, true, true))
