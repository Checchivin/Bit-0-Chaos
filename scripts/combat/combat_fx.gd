class_name CombatFX
extends RefCounted

const PULSE_DURATION: float=0.75

static func line(points: PackedVector2Array, color: Color, width: int=1) -> Dictionary:
	return {"points":points,"color":color,"width":width}

static func arc(center: Vector2, radius: float, start: float, length: float, color: Color, width: int=1, steps: int=48) -> Dictionary:
	var points := PackedVector2Array()
	for i: int in range(steps+1): points.append((center+Vector2.from_angle(start+length*i/steps)*radius).round())
	return line(points,color,width)

# Pure, bounded cosmetic geometry. Damage resolves once at cast time; none of
# these outlines are damaging rings, hitboxes, projectiles or gameplay RNG draws.
static func pulse(era: int, progress: float, origin: Vector2, tier: int, reduced: bool) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var p: float=clampf(progress,0,1)
	if p>=1: return result
	var ink: Color=Visuals.accent(era); ink.a=(1-p)*0.85
	var radius: float=8+520*p
	result.append(arc(origin,radius,0,TAU,ink,1 if reduced else 2,64))
	if reduced: return result
	tier=clampi(tier,0,4)
	if era>=1:
		var secondary: Color=Visuals.trim(era); secondary.a=(1-p)*0.65
		result.append(arc(origin,maxf(4,radius-12-16*p),0,TAU,secondary,1,64))
	if era>=2:
		var accent: Color=Visuals.accent(era); accent.a=(1-p)*0.8
		for i: int in range(4+tier):
			var start: float=i*TAU/(4+tier)+p*0.9
			result.append(arc(origin,14+38*p,start,0.4,accent,1,6))
	if era>=3:
		var secondary: Color=Visuals.trim(era); secondary.a=(1-p)*0.7
		for i: int in range(8+tier*2):
			var direction: Vector2=Vector2.from_angle(i*TAU/(8+tier*2)+0.2)
			var from: Vector2=(origin+direction*(12+80*p)).round()
			var to: Vector2=(from+direction*(3+8*(1-p))).round()
			result.append(line(PackedVector2Array([from,to]),secondary))
	if era>=4:
		var spectrum: Color=Visuals.core(era); spectrum.a=(1-p)*0.65
		result.append(arc(origin,maxf(4,radius-26-20*p),0,TAU,spectrum,1,64))
		for i: int in range(6):
			var center: Vector2=(origin+Vector2.from_angle(i*TAU/6-p*0.6)*(18+64*p)).round()
			var diamond := PackedVector2Array([center+Vector2(0,-2),center+Vector2(2,0),center+Vector2(0,2),center+Vector2(-2,0),center+Vector2(0,-2)])
			result.append(line(diamond,spectrum))
	return result

static func burst(era: int, progress: float, origin: Vector2, reduced: bool, phase: bool=false) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	var p: float=clampf(progress,0,1)
	if p>=1: return result
	var ink: Color=Visuals.trim(era) if phase else Visuals.threat(era); ink.a=(1-p)*0.8
	if reduced:
		result.append(arc(origin,5+9*p,0,TAU,ink,1,16)); return result
	if phase:
		for i: int in range(4): result.append(arc(origin,38+32*p,i*PI/2+p,PI/3,ink,1,12))
	else:
		for i: int in range(8):
			var direction: Vector2=Vector2.from_angle(i*TAU/8)
			result.append(line(PackedVector2Array([(origin+direction*(3+18*p)).round(),(origin+direction*(7+22*p)).round()]),ink))
	if era>=4:
		var rim: Color=Visuals.core(era); rim.a=(1-p)*0.55
		result.append(arc(origin,(24 if phase else 5)+20*p,0,TAU,rim,1,32))
		for i: int in range(4):
			var center: Vector2=(origin+Vector2.from_angle(i*PI/2+PI/4)*(10+28*p)).round()
			result.append(line(PackedVector2Array([center-Vector2(2,0),center-Vector2(0,2),center+Vector2(2,0)]),rim))
	return result

static func draw(canvas: CanvasItem, geometry: Array[Dictionary]) -> void:
	for item: Dictionary in geometry: canvas.draw_polyline(item.points,item.color,float(item.width),false)
