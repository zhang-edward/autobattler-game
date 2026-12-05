class_name ValueGems
extends Control

## Trade value as a row of gems (mockup 13): `count` diamonds, filled up to
## `value` in half steps. With count 1 it's the single gem icon drawn next
## to a value ("◆ 3½").

const FILL := Color("6fd3c0")
const EMPTY := Color("34405a")

var value := 0.0
var count := 5
var gem_size := 16.0
var gap := 4.0


static func create(value_: float, gem_size_ := 16.0, count_ := 5) -> ValueGems:
	var gems := ValueGems.new()
	gems.value = value_
	gems.gem_size = gem_size_
	gems.count = count_
	gems.custom_minimum_size = Vector2(count_ * gem_size_ + (count_ - 1) * gems.gap, gem_size_)
	gems.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gems.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gems


## A single filled gem, for next to a number.
static func icon(gem_size_ := 16.0) -> ValueGems:
	return create(1.0, gem_size_, 1)


## "3½", "5", "0", with "~" in front when it's a projection.
static func text(value_: float, approximate := false) -> String:
	var halves := roundi(value_ * 2.0)
	var whole := halves / 2
	var result := ""
	if halves % 2 == 1:
		result = ("%d½" % whole) if whole > 0 else "½"
	else:
		result = str(whole)
	return ("~" if approximate else "") + result


func _draw() -> void:
	var filled := snappedf(value, 0.5)
	for i in count:
		var x := i * (gem_size + gap)
		var amount := clampf(filled - i, 0.0, 1.0)
		_draw_gem(Vector2(x, 0), amount)


## A diamond, with its left half filled for a half gem.
func _draw_gem(at: Vector2, amount: float) -> void:
	var w := gem_size
	var h := gem_size
	var top := at + Vector2(w * 0.5, 0)
	var right := at + Vector2(w, h * 0.38)
	var bottom := at + Vector2(w * 0.5, h)
	var left := at + Vector2(0, h * 0.38)
	var shape := PackedVector2Array([top, right, bottom, left])
	draw_colored_polygon(shape, FILL if amount >= 1.0 else EMPTY)
	if amount > 0.0 and amount < 1.0:
		draw_colored_polygon(PackedVector2Array([top, bottom, left]), FILL)
