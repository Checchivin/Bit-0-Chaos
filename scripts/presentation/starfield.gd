extends Node2D
## The sky runs on unpaused flight time. Never sample the wave or AI random streams.
@onready var sky: ColorRect = $Sky
var seconds := 0.0
var era := -1
var detail := -1

func configure(style: int, density: int) -> void:
	if era == style and detail == density: return
	era = style
	detail = density
	sky.color = Visuals.background(era)
	sky.material.set_shader_parameter("era", era)
	sky.material.set_shader_parameter("detail", detail)
	queue_redraw()

func advance(delta: float, reduced: bool) -> void:
	if reduced or detail == 0: return
	seconds += delta
	sky.material.set_shader_parameter("flight_time", seconds)
	if detail == 2: queue_redraw()

func _draw() -> void:
	if detail != 2: return
	if era == 1: _wire_planet()
	if era <= 1 or era == 3:
		_rocks()
	if era >= 4:
		_meteors()

func _wire_planet() -> void:
	var center := Vector2(315, 84 + 5 * sin(seconds * 0.12))
	var line := Color("215254")
	draw_arc(center, 40, 0, TAU, 48, line, 1)
	draw_set_transform(center, -0.36)
	for y in [-24, 0, 24]:
		var width := sqrt(1600 - y*y)
		draw_line(Vector2(-width,y),Vector2(width,y),Color("143137"))
	for i in range(4):
		var span := 40 * sin(seconds * 0.08 + i * PI / 4)
		var points := PackedVector2Array()
		for j in range(25):
			var angle := j * PI / 24
			points.append(Vector2(span * sin(angle),40 * cos(angle)))
		draw_polyline(points, Color("183b40"))
	var satellite := Vector2(61 * cos(seconds * 0.19), 18 * sin(seconds * 0.19))
	if satellite.y >= 0 or satellite.length() > 40:
		draw_arc(satellite, 6, 0, TAU, 12, Color("664432"), 1)
		draw_line(satellite - Vector2(9,0), satellite + Vector2(9,0), Color("55372b"))
	draw_set_transform(Vector2.ZERO)

func _rocks() -> void:
	# Large, dim outlines at the edges keep the silhouettes distinct from enemies.
	var count := 10 if era == 3 else 3
	for i in range(count):
		var left := i % 2 == 0
		var x := 17 + (i * 29) % 55
		var y := fposmod(108 + i * 173 + seconds * (2 + i%4), 452) - 42
		var center := Vector2(x if left else 384-x,y)
		var radius := float(23-i*5) if era <= 1 else float(5 + (i*13)%14)
		var points := PackedVector2Array()
		for j in range(11):
			var angle := j * TAU / 11 + i + seconds * (0.04 if left else -0.07)
			var size := radius * (0.62 + 0.43 * absf(sin(i*17 + j*13.7)))
			points.append((center + Vector2.from_angle(angle)*size).round())
		var fade := 1.0 - smoothstep(295,350,y)
		if era == 3:
			draw_colored_polygon(points,Color("15122c",fade))
			for j in range(points.size()):
				var edge := points[(j+1)%points.size()]
				var ink := Color("564678") if edge.x > points[j].x else Color("302748")
				draw_line(points[j],edge,Color(ink,fade))
		else:
			points.append(points[0])
			draw_polyline(points,Color(Color("364044") if era == 0 else Color("254749"), fade))

func _meteors() -> void:
	# Long, low-contrast streaks in the far distance. Never cross the player rail.
	for i in range(era-3):
		var t := fposmod(seconds + 3.7*i, 12.5)
		if t > 2.6: continue
		var head := Vector2(350-i*105,35+70*i) + Vector2(-69,26)*t
		var alpha := sin(PI*t/2.6) * 0.36
		for j in range(12):
			var p := head + Vector2(3,-1)*j
			draw_rect(Rect2(p.round(),Vector2(3,1)), Color(Visuals.accent(era),alpha*(1-j/12.0)))
