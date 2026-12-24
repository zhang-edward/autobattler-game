class_name TrainingResultDialog
extends HeroDialog

## What a training session did: the stat's new value and gain, or the
## move's EXP and gain. A move whose mastery went up says so, with what its
## power and cooldown are now and any effect mastery 4 added.

var _stat: HeroStats.Stat
var _gain := 0
var _move: Training.MoveResult


static func for_stat(hero_: Hero, stat: HeroStats.Stat, gain: int) -> TrainingResultDialog:
	var dialog := TrainingResultDialog.new()
	dialog.hero = hero_
	dialog._stat = stat
	dialog._gain = gain
	return dialog


static func for_move(result: Training.MoveResult) -> TrainingResultDialog:
	var dialog := TrainingResultDialog.new()
	dialog.hero = result.hero
	dialog._move = result
	dialog._gain = result.gained
	return dialog


func _content() -> Control:
	var v := UIStyle.vbox(24)
	v.add_child(_hero_header("MASTERY UP" if _move != null and _move.ranked_up() else "TRAINED"))
	var box := UIStyle.panel(_move_result() if _move != null else _stat_result(), 24, UIStyle.PANEL_RAISED)
	v.add_child(box)
	var done := UIStyle.primary_button("Done", 19)
	done.pressed.connect(_close)
	v.add_child(_bottom_row(done))
	return v


func _stat_result() -> Control:
	var v := UIStyle.vbox(2)
	v.add_child(UIStyle.label(HeroStats.NAMES[_stat], 18, UIStyle.TEXT, 800))
	var row := UIStyle.hbox(12)
	row.add_child(UIStyle.label(str(hero.stat(_stat)), 60, UIStyle.TEXT, 800))
	if HeroStats.UNITS.has(_stat):
		row.add_child(_end_label(HeroStats.UNITS[_stat], 19, UIStyle.MUTED, 400))
	row.add_child(_end_label("+%d" % _gain, 28, UIStyle.GOLD, 800))
	v.add_child(row)
	return v


## A label sitting near the bottom of the row, by the big number's baseline.
func _end_label(text: String, size: int, color: Color, weight: int) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_bottom", 10)
	m.size_flags_vertical = Control.SIZE_SHRINK_END
	m.add_child(UIStyle.label(text, size, color, weight))
	return m


func _move_result() -> Control:
	var info := _info(_move.rank_after)
	var v := UIStyle.vbox(14)
	var top := UIStyle.hbox(12)
	top.add_child(TrainingScreen.type_pill(info))
	top.add_child(UIStyle.label(info.move_name, 24, UIStyle.TEXT, 800))
	top.add_child(UIStyle.spacer())
	var mastery := UIStyle.label(Mastery.short_text(_move.rank_after), 20, UIStyle.GOLD if _move.ranked_up() else UIStyle.TEXT, 800)
	mastery.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(mastery)
	v.add_child(top)

	var row := UIStyle.hbox(14)
	var top_rank := hero.max_rank_for(_move.key)
	var points := _move.points_before + _move.gained
	var bar := GainBar.new()
	bar.before = 0.0 if _move.ranked_up() else Mastery.progress(_move.points_before, _move.rank_after, top_rank)
	bar.after = Mastery.progress(points, _move.rank_after, top_rank)
	bar.custom_minimum_size.y = 12
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	if not TrainingScreen.at_cap(hero, _move.key):
		row.add_child(UIStyle.label(Mastery.exp_text(points, _move.rank_after), 16, UIStyle.MUTED))
	else:
		row.add_child(UIStyle.label(TrainingScreen.cap_text(hero, _move.key), 16, UIStyle.MUTED))
	row.add_child(UIStyle.label("+%d" % _move.gained, 22, UIStyle.GOLD, 800))
	for child in row.get_children():
		(child as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(row)
	if _move.ranked_up():
		v.add_child(_mastery_changes(info))
	return v


## The move's power and cooldown at its new mastery, with how much they
## changed, and what mastery 4 adds.
func _mastery_changes(after: MoveInfo) -> Control:
	var before := _info(_move.rank_before)
	var v := UIStyle.vbox(12)
	var tiles := UIStyle.hbox(12)
	tiles.add_child(_tile("Damage" if after.kind == MoveInfo.Kind.ATTACK else "Power", after.short_power(), _change(before.short_power(), after.short_power())))
	if after.cooldown > 0.0:
		var cut := before.cooldown - after.cooldown
		tiles.add_child(_tile("Cooldown", seconds(after.cooldown), "−" + seconds(cut) if cut >= 0.05 else ""))
	v.add_child(tiles)
	if after.rank_iv != "":
		v.add_child(UIStyle.label(after.rank_iv, 17, UIStyle.GOLD, 700))
	return v


func _tile(title: String, value: String, delta: String) -> Control:
	var v := UIStyle.vbox(0)
	v.add_child(UIStyle.label(title, 14, UIStyle.MUTED))
	var row := UIStyle.hbox(8)
	row.add_child(UIStyle.label(value, 21, UIStyle.TEXT, 700))
	if delta != "":
		var d := UIStyle.label(delta, 16, UIStyle.GOLD, 700)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(d)
	v.add_child(row)
	var panel := UIStyle.panel(v, 12, UIStyle.BG)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


## How much the first number that differs between `before` and `after`
## went up, e.g. "+6", "+2%", "+2s"; "" if none did.
static func _change(before: String, after: String) -> String:
	var regex := RegEx.create_from_string("\\d+")
	var a := regex.search_all(before)
	var b := regex.search_all(after)
	for i in mini(a.size(), b.size()):
		var diff := int(b[i].get_string()) - int(a[i].get_string())
		if diff == 0:
			continue
		var unit := after.substr(b[i].get_end(), 1)
		return "%s%d%s" % ["+" if diff > 0 else "−", absi(diff), unit if unit == "%" or unit == "s" else ""]
	return ""


## What the trained move does at `rank`.
func _info(rank: int) -> MoveInfo:
	var config := EntityConfig.from_hero(hero)
	config.ranks[_move.key] = rank
	match _move.key:
		Mastery.SUPER:
			return MoveInfo.for_super(hero, config)
		Mastery.ASSIST:
			return MoveInfo.for_assist(hero.assist_move, config)
		Mastery.REACTION:
			return MoveInfo.for_reaction(hero.reaction, config)
	for ability in hero.moves:
		if ability != null and Mastery.move_key(ability) == _move.key:
			var info := MoveInfo.for_ability(ability, config)
			info.cooldown = config.cooldown_of(ability)
			return info
	return MoveInfo.new()


## "2.5s", "3s".
static func seconds(s: float) -> String:
	return ("%.1fs" % s).replace(".0s", "s")


## An EXP bar: what the move had before in dark teal, what the session
## added in teal.
class GainBar extends Control:
	var before := 0.0
	var after := 0.0

	func _draw() -> void:
		_fill(1.0, UIStyle.BG)
		_fill(after, UIStyle.EXP)
		_fill(before, UIStyle.EXP.darkened(0.5))

	func _fill(fraction: float, color: Color) -> void:
		if fraction > 0.0:
			draw_style_box(UIStyle.box(color, int(size.y / 2.0), color, 0), Rect2(Vector2.ZERO, Vector2(maxf(size.x * minf(fraction, 1.0), size.y), size.y)))
