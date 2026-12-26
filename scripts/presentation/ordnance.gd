extends RefCounted
## Draw in arena space. Lasers are narrow along the rail normal, enemy rounds
## have a wide head and a dark rim even when the cabinet has only one color.
const WHITE := Color("fffdea")
const DARK := Color("090922")
static var halo: GradientTexture2D

static func glow(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if not halo:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.25), Color(1,1,1,0)])
		gradient.offsets = PackedFloat32Array([0,0.5,1])
		halo = GradientTexture2D.new()
		halo.gradient = gradient
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5,0.5)
		halo.fill_to = Vector2(1,0.5)
		halo.width = 48
		halo.height = 48
	canvas.draw_texture_rect(halo, Rect2(center - Vector2.ONE*radius,Vector2.ONE*radius*2),false,color)

static func laser(canvas: CanvasItem, pos: Vector2, era: int, reduced: bool) -> void:
	var at := pos.round()
	var ink := Visuals.accent(era)
	if era < 2:
		canvas.draw_line(at - Vector2(0,4), at + Vector2(0,4), ink, 2)
		if era == 1: canvas.draw_line(at - Vector2(0,4), at - Vector2(0,1), WHITE, 2)
		return
	if not reduced:
		if era >= 4: glow(canvas, at, 9 + era, Color(ink, 0.5))
		if era >= 3:
			var length := 6 + (era - 3)*4
			canvas.draw_line(at, at + Vector2(0,length+4), Color(ink,0.42), 2)
			canvas.draw_rect(Rect2(at + Vector2(-1,length+6),Vector2(2,2)), Color(ink,0.25))
	canvas.draw_rect(Rect2(at-Vector2(2,4), Vector2(4,9)), ink)
	canvas.draw_rect(Rect2(at-Vector2(1,6), Vector2(2,10)), WHITE)
	if era >= 5:
		for x in [-4,3]:
			canvas.draw_rect(Rect2(at + Vector2(x,1), Vector2(1,6)), ink)
			if era == 6: canvas.draw_rect(Rect2(at + Vector2(x,-3),Vector2(1,2)),Visuals.trim(era))

static func round_shot(canvas: CanvasItem, pos: Vector2, velocity: Vector2, era: int, reduced: bool) -> void:
	var at := pos.round()
	var ink := Visuals.threat(era)
	if era < 2:
		var corners := PackedVector2Array([at+Vector2(0,-5),at+Vector2(4,0),at+Vector2(0,5),at+Vector2(-4,0),at+Vector2(0,-5)])
		canvas.draw_colored_polygon(corners, DARK)
		canvas.draw_polyline(corners, ink, 1.5)
		if era == 1: canvas.draw_rect(Rect2(at-Vector2.ONE, Vector2(2,2)), WHITE)
		return
	if not reduced and era >= 3:
		var tail := -velocity.normalized()
		canvas.draw_line(at, at + tail*(era*2+3), Color(ink,0.48), 2)
		if era >= 4: glow(canvas,at,era*2+2,Color(ink,0.62))
		if era >= 5: canvas.draw_circle(at+tail*(era*2+6),1,Color(ink,0.55))
	canvas.draw_circle(at, 5, DARK)
	canvas.draw_circle(at, 4, ink)
	canvas.draw_circle(at, 2, DARK if era == 2 else WHITE)
	if era >= 5:
		for side in [-1,1]:
			canvas.draw_line(at+Vector2(5*side,-2), at+Vector2(5*side,2),ink,1)
			if era == 6: canvas.draw_line(at+Vector2(0,3*side), at+Vector2(0,6*side),ink,2)

# A destroyed hull comes apart along uneven trajectories. Use the hit position
# for variation so repeated draws of one frame do not consume simulation RNG.
static func explosion(canvas: CanvasItem, origin: Vector2, era: int, p: float, reduced: bool) -> void:
	if p >= 1: return
	var at := origin.round()
	var ink := Visuals.threat(era)
	var fade := 1.0 - p*p
	if reduced:
		canvas.draw_arc(at, 4 + p*11, 0, TAU, 16, Color(ink,fade), 1)
		return
	var expansion := p * (2.0 - p)
	var flash := maxf(0,1.0 - p*1.7)
	var hot := Visuals.accent(0) if era == 0 else Color("ffe79b")
	if era >= 4:
		glow(canvas,at,23 + expansion*14,Color(ink,fade*0.72))
		canvas.draw_arc(at, 4 + expansion*24, 0, TAU, 32, Color(Visuals.trim(era),fade*0.5),1)
	if era >= 2 and flash > 0:
		canvas.draw_circle(at, 11 * flash, ink)
		canvas.draw_circle(at, 7 * flash, hot)
		if era >= 3: canvas.draw_circle(at, 4 * flash, WHITE)
	if era >= 5 and flash > 0:
		var reach := Vector2(32 * (1.0 - p),0)
		canvas.draw_line(at-reach, at+reach, Color(hot,flash), 2)
		if era == 6: canvas.draw_line(at-reach.orthogonal(),at+reach.orthogonal(),Color(hot,flash),1)
	var count := 7 + era * 2
	var spin := fmod(at.x*0.35 + at.y*0.13,TAU)
	for i in range(count):
		var direction := Vector2.from_angle(spin + TAU*i/count)
		var distance := 3 + expansion * (10 + (i*7)%13 + era*1.4)
		var center := (at + direction*distance).round()
		var tint := Color(hot if i%3==0 else ink, fade)
		if era <= 1:
			var angle := spin + i*2 + p*(4 if i%2 else -4)
			var shard := Vector2.from_angle(angle)*(4-p*2)
			canvas.draw_line(center-shard, center+shard, tint, 1)
		else:
			var length := 2 + (i%3)*2 + flash*4
			canvas.draw_line(center, center + direction*length, tint, 2 if i%2 else 1)
			if era >= 3 and i%2:
				canvas.draw_rect(Rect2(center - direction*4, Vector2(2,2)),Color(hot,fade*0.8))
			if era >= 6 and i%3 == 0:
				canvas.draw_line(center,center + direction.orthogonal()*4,Color(Visuals.accent(era),fade),1)

# Stay inside the 19 logical pixels from the ship center to the player rail.
static func exhaust(canvas: CanvasItem, pos: Vector2, era: int, elapsed: float) -> void:
	var ink := Visuals.accent(era)
	for side in [-1,1]:
		var nozzle := pos + Vector2(7*side,10)
		var length := 5 + int(elapsed*18 + side) % 3
		if era >= 4: glow(canvas,nozzle,11,Color(ink,0.6))
		canvas.draw_line(nozzle,nozzle + Vector2(0,length),ink,2)
		canvas.draw_line(nozzle,nozzle + Vector2(0,length-2),WHITE,1)
		if era >= 5:
			canvas.draw_line(nozzle + Vector2(3*side,-1),nozzle + Vector2(3*side,length-2),ink,1)
		if era == 6:
			canvas.draw_line(nozzle - Vector2(3*side,1),nozzle + Vector2(-3*side,length-3),Visuals.trim(era),1)
