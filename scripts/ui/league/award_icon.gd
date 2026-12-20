class_name AwardIcon
extends Control

## The small symbol for each award on the History tab (LeagueHistory.AWARDS):
## a star, clipboard, shield, sword or plus. Drawn on a 24 x 24 grid.

const GRID := 24.0

var award := ""
var color := UIStyle.GOLD


static func create(award_: String, color_: Color, height := 26.0) -> AwardIcon:
	var icon := AwardIcon.new()
	icon.award = award_
	icon.color = color_
	icon.custom_minimum_size = Vector2(height, height)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * minf(size.x, size.y) / GRID)
	match award:
		"mvp":
			var star := PackedVector2Array()
			for i in 10:
				star.append(Vector2(12, 12.8) + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (11.0 if i % 2 == 0 else 4.8))
			draw_colored_polygon(star, color)
		"manager":
			draw_rect(Rect2(5, 4, 14, 18), color)
			draw_rect(Rect2(9, 1.5, 6, 4), color)
			for y in [10.0, 15.0]:
				draw_rect(Rect2(8, y, 8, 2), UIStyle.PANEL)
		"defender":
			draw_colored_polygon(PackedVector2Array([Vector2(3, 4), Vector2(12, 1.5), Vector2(21, 4), Vector2(21, 12),
				Vector2(18, 18.5), Vector2(12, 22.5), Vector2(6, 18.5), Vector2(3, 12)]), color)
		"attacker":
			draw_colored_polygon(PackedVector2Array([Vector2(12, 1), Vector2(14.5, 4), Vector2(14.5, 14), Vector2(9.5, 14), Vector2(9.5, 4)]), color)
			draw_rect(Rect2(5.5, 14, 13, 2.8), color)
			draw_rect(Rect2(10.4, 16.8, 3.2, 5.7), color)
		"assister":
			draw_rect(Rect2(9, 2, 6, 20), color)
			draw_rect(Rect2(2, 9, 20, 6), color)
