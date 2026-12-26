class_name AbilityBar
extends HBoxContainer

const MAX_WIDTH := 1840.0
const MAX_SLOT_WIDTH := 200.0

@export var chain_scene: PackedScene

var _slot_count := 0

func configure(brain: PlayerBrain) -> void:
	for chain in brain.chains:
		if chain.abilities.is_empty():
			continue
		var bar := chain_scene.instantiate() as ChainBar
		add_child(bar)
		bar.configure(brain, chain)

# A move can leave its chain
func _process(_delta: float) -> void:
	var bars := get_children().filter(func(bar: ChainBar) -> bool: return bar.visible)
	var slot_count := 0
	var gaps := get_theme_constant("separation") * (bars.size() - 1)
	for bar: ChainBar in bars:
		slot_count += bar.slot_count()
		gaps += bar.gaps()
	if slot_count == _slot_count or slot_count == 0:
		return
	_slot_count = slot_count
	for bar: ChainBar in bars:
		bar.set_slot_width(minf((MAX_WIDTH - gaps) / slot_count, MAX_SLOT_WIDTH))
