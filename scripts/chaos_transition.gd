class_name ChaosTransition
extends Control

var progress: float = 0
var accent: Color = Color("ebf5e8")
var caption: Label
var reduced: bool = false
var destination: int = 0

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption=Label.new(); caption.position=Vector2(80,388); caption.size=Vector2(656,120)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",28); add_child(caption)

func _draw() -> void:
	draw_rect(Rect2(0,0,1100,860),Color(0.02,0.03,0.06,0.78))
	var center := Vector2(408,448)
	var edge: Vector2=center+Vector2(0,360).rotated(Rules.angle(destination))
	var axis: Vector2=Vector2.RIGHT if destination%2==0 else Vector2.DOWN
	var inward: Vector2=(center-edge).normalized()
	draw_line(edge-axis*275,edge+axis*275,accent,3)
	for direction: int in [-1,1]:
		var tip: Vector2=edge+axis*185*direction+inward*32
		draw_line(tip-axis*30*direction,tip,accent,3)
		draw_line(tip,tip-axis*15*direction+inward*11,accent,3)
		draw_line(tip,tip-axis*15*direction-inward*11,accent,3)
	if reduced: return
	for i: int in range(4):
		var radius: float=64+fmod(progress*260+i*76,310)
		var start: float=progress*TAU*(1 if i%2==0 else -1)+i
		draw_arc(center,radius,start,start+PI*1.4,64,Color(accent,0.35),2)
