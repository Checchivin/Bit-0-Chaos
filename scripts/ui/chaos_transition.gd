class_name ChaosTransition
extends Control

const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const Backdrop := preload("res://scripts/presentation/title_backdrop.gd")

var progress: float = 0
var accent := Color("ebf5e8")
var reduced := false
var destination := 0
var wave := 1
var waiting := false
@onready var caption: Label = %Caption
@onready var heading := Backdrop.heading("CHAOS SHIFT", true)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_color_override("font_color", Color.TRANSPARENT)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 860), Color(Arcade.SHADOW, 0.74))
	var center := Vector2(408, 448)
	# The edge marker stays stationary as the arena rotates underneath.
	var outward := Vector2.DOWN.rotated(Rules.angle(destination)).round()
	var edge := center + outward * 360
	var axis := outward.orthogonal()
	draw_line(edge - axis * 275, edge + axis * 275, accent, 4)
	for side: int in [-1, 1]:
		for i in range(3):
			var tip := edge + axis * (184 + i * 22) * side - outward * 32
			for j in range(-3, 4):
				draw_rect(Rect2(tip - axis * side * absi(j) * 4 + outward * j * 5, Vector2(7, 7)), accent)
	if not reduced:
		for i in range(4):
			var radius := 64 + fmod(progress * 260 + i * 76, 310)
			var start := progress * TAU * (1 if i % 2 == 0 else -1) + i
			draw_arc(center, radius, start, start + PI * 1.4, 64, Color(accent, 0.35), 2)
	draw_rect(Rect2(106, 303, 604, 290), Color(Arcade.SHADOW, 0.97))
	for y in [303, 593]:
		draw_rect(Rect2(106, y, 604, 3), Color("643abd"))
		draw_rect(Rect2(223, y, 370, 3), accent)
	Arcade.centered(self, "WAVE %03d" % wave, Vector2(408, 339), 2, accent)
	draw_texture_rect(heading, Rect2(78, 364, 660, 72), false)
	Arcade.centered(self, Rules.RAILS[destination] + " RAIL", Vector2(408, 470), 4, Arcade.WHITE)
	var movement := "←   MOVE   →" if destination % 2 == 0 else "↑   MOVE   ↓"
	Arcade.centered(self, movement, Vector2(408, 518), 2, accent)
	if waiting:
		Arcade.centered(self, "RELEASE MOVEMENT AND FIRE TO CONTINUE", Vector2(408, 561), 2, Arcade.GOLD)
