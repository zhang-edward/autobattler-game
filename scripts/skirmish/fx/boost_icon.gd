class_name BoostIcon
extends Node2D

## A round badge with a ring that empties as something runs out: over a
## hero's head for each boost (a star for Power Up), and on the Assist cards
## (a sword for one that attacks; the ring is the assist recharging).

const RADIUS := 16.0
const RING_WIDTH := 3.0
const STYLES := {
	"strike_boost": {"color": Color(0.95, 0.45, 0.15), "icon": "sword"},
	"guard_boost": {"color": Color(0.25, 0.55, 1.0), "icon": "shield"},
	"power_up": {"color": Color(0.85, 0.6, 0.1), "icon": "star"},
	"heal": {"color": Color(0.25, 0.75, 0.35), "icon": "cross"},
	"damage_boost": {"color": Color(0.85, 0.2, 0.25), "icon": "sword"},
	"speed_boost": {"color": Color(0.85, 0.65, 0.1), "icon": "chevrons"},
	"poise_break": {"color": Color(0.85, 0.25, 0.2), "icon": "broken_shield"},
	"blast": {"color": Color(0.95, 0.45, 0.15), "icon": "burst"},
	"stamina": {"color": Color(0.2, 0.65, 0.5), "icon": "bolt"},
	"stagger": {"color": Color(0.85, 0.65, 0.1), "icon": "star"},
	"unstoppable": {"color": Color(0.85, 0.2, 0.25), "icon": "burst"},
	"refresh": {"color": Color(0.1, 0.6, 0.65), "icon": "refresh"},
	"invulnerability": {"color": Color(0.55, 0.35, 0.85), "icon": "shield"},
}

var boost_name := ""
## Fills the circle instead of the style's colour, if set (alpha > 0).
var color := Color(0, 0, 0, 0)
## 1.0 when the boost starts, 0.0 when it ends.
var fraction := 1.0:
	set(value):
		fraction = value
		queue_redraw()


func _draw() -> void:
	var style: Dictionary = STYLES.get(boost_name, {"color": Color.GRAY, "icon": "star"})
	draw_circle(Vector2.ZERO, RADIUS + RING_WIDTH, Color(0, 0, 0, 0.6))
	draw_circle(Vector2.ZERO, RADIUS, color if color.a > 0.0 else style.color)
	draw_arc(Vector2.ZERO, RADIUS + RING_WIDTH * 0.5, -PI / 2.0, -PI / 2.0 + TAU * fraction, 32, Color.WHITE, RING_WIDTH, true)
	match style.icon:
		"sword":
			_draw_sword()
		"shield":
			_draw_shield()
		"cross":
			_draw_cross()
		"chevrons":
			_draw_chevrons()
		"refresh":
			_draw_refresh()
		"burst":
			_draw_burst()
		"bolt":
			_draw_bolt()
		"broken_shield":
			_draw_broken_shield()
		_:
			_draw_star()


func _draw_sword() -> void:
	# Blade, crossguard and grip, pointing up
	draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(2.5, -8), Vector2(2.5, 4), Vector2(-2.5, 4), Vector2(-2.5, -8)]), Color.WHITE)
	draw_rect(Rect2(-7, 4, 14, 2.5), Color.WHITE)
	draw_rect(Rect2(-1.5, 6.5, 3, 5), Color.WHITE)


func _draw_shield() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-8, -9), Vector2(8, -9), Vector2(8, 1), Vector2(0, 10), Vector2(-8, 1)]), Color.WHITE)


func _draw_broken_shield() -> void:
	# A shield split by a crack: two halves, pushed apart
	draw_colored_polygon(PackedVector2Array([Vector2(-9, -9), Vector2(-1, -9), Vector2(-3, -3), Vector2(0, 1), Vector2(-2, 9), Vector2(-9, 1)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(2, -9), Vector2(9, -9), Vector2(9, 1), Vector2(1, 10), Vector2(3, 2), Vector2(0, -3)]), Color.WHITE)


func _draw_cross() -> void:
	draw_rect(Rect2(-2.5, -9, 5, 18), Color.WHITE)
	draw_rect(Rect2(-9, -2.5, 18, 5), Color.WHITE)


func _draw_chevrons() -> void:
	for x in [-7.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(x, -8), Vector2(x + 7, 0), Vector2(x, 8)]), Color.WHITE, 3.5, true)


func _draw_refresh() -> void:
	# A circling arrow
	draw_arc(Vector2.ZERO, 7.5, -PI * 0.25, PI * 1.3, 24, Color.WHITE, 3.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(1, -11), Vector2(9.5, -9), Vector2(8, -0.5)]), Color.WHITE)


func _draw_burst() -> void:
	draw_circle(Vector2.ZERO, 4.0, Color.WHITE)
	for i in 8:
		var direction := Vector2.from_angle(i * TAU / 8.0)
		draw_line(direction * 6.0, direction * 11.0, Color.WHITE, 3.0, true)


func _draw_bolt() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(3, -11), Vector2(-7, 2), Vector2(-1, 2), Vector2(-3, 11), Vector2(7, -2), Vector2(1, -2)]), Color.WHITE)


func _draw_star() -> void:
	var points := PackedVector2Array()
	for i in 10:
		var r := 10.0 if i % 2 == 0 else 4.5
		var a := -PI / 2.0 + i * TAU / 10.0
		points.append(Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(points, Color.WHITE)
