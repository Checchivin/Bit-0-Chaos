extends RefCounted
## One timeline for the ship scan, stage lighting and the four-second unlock score.
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const Backdrop := preload("res://scripts/presentation/title_backdrop.gd")
const VectorArt := preload("res://scripts/presentation/vector_art.gd")
const BEAT := 60.0 / 180.0
const DROP := 4 * BEAT
const HANDOFF := 11 * BEAT
const SETTLED := 6 * BEAT
const CENTER := Vector2(550,356)
const SCREEN := Rect2(0,0,1100,860)
const FEATURES := [
	"VECTOR FLIGHT   ·   TWO-NOTE PULSE",
	"COLOR VECTORS   ·   CHIP MELODIES",
	"PIXEL SHIPS   ·   8-BIT RHYTHMS",
	"ANIMATED SPRITES   ·   FM SYNTHS",
	"ATMOSPHERIC GLOW   ·   LAYERED HARMONIES",
	"NEON HULLS   ·   SYNTHWAVE",
	"GOLD TRIM   ·   SYNTH BRASS",
]

var previous: int
var target: int
var before_levels: Array
var after_levels: Array
var elapsed := 0.0
var replay := false
var reduced: bool
var detail: int
var skies := {}
var titles := {}

func _init(from: int, to: int, before: Array, pilot: Profile) -> void:
	previous = from
	target = to
	before_levels = before.duplicate()
	after_levels = pilot.levels.duplicate()
	reduced = pilot.settings.reduced_effects
	detail = int(pilot.settings.background_detail)
	for era: int in [previous,target]:
		titles[era] = Backdrop.heading(str(Rules.DATA.era_names[era]).to_upper(),era==target)
		if era >= 2 and detail > 0:
			skies[era] = Backdrop.build(detail,false,era)

func stage_era() -> int:
	return target if reduced or elapsed>=DROP else previous

func advance(delta: float, playhead: float) -> void:
	# Correct drift without going backwards or stalling if playback stops.
	elapsed += delta
	if playhead>=0: elapsed = maxf(elapsed-delta*0.8,playhead)

func paint(c: Control) -> void:
	var time := 4.0 if reduced else elapsed
	var era := stage_era()
	var color := Visuals.accent(era)
	var trim := Visuals.trim(era)
	var age := time-DROP
	var burst := 0.0 if age<0 else 1.0-smoothstep(0.0,0.75,age)
	var beat := 0.0
	# Match the six pickup notes and the fanfare's syncopated answer.
	for onset: float in [0.0,1.0,2.0,2.5,3.0,3.5,4.0,5.5,6.0,7.0,8.0,9.0]:
		if time<onset*BEAT: break
		beat = 1.0-smoothstep(0.0,BEAT,time-onset*BEAT)
	var progress := smoothstep(DROP-0.53,DROP+0.53,time)
	if progress<1: horizon(c,previous,time,1)
	if progress>0: horizon(c,target,time,progress)
	if detail>0: starlight(c,time,color,trim)
	if detail>0 and not reduced:
		for onset: float in [4.0,6.0,8.0]:
			var ripple := (time-onset*BEAT)/0.78
			if ripple<=0 or ripple>=1: continue
			var radius := 125+470*ripple
			c.draw_arc(CENTER,radius,0,TAU,128,Color(trim,0.65*(1-ripple)**2),3)
			c.draw_arc(CENTER,radius-12,0,TAU,128,Color(color,0.25*(1-ripple)**2),12)
	halo(c,time,color,trim,burst,beat)
	var bob := 0.0 if reduced else 5.0*sin(2.8*time)
	var center := CENTER+Vector2(0,roundf(bob-12*burst))
	if progress<1: ship_slice(c,center,previous,before_levels,0,1-progress,time)
	if progress>0: ship_slice(c,center,target,after_levels,1-progress,1,time)
	if progress>0 and progress<1: scan(c,center,progress)
	if not reduced and age>=0 and age<1.65: sparks(c,age,color,trim)
	marquee(c,era,time,burst,beat)
	ladder(c,era,beat)
	Arcade.centered(c,FEATURES[era],Vector2(550,626),2,Arcade.WHITE)

func horizon(c: Control, era: int, time: float, opacity: float) -> void:
	if not skies.has(era):
		c.draw_rect(SCREEN,Color(Color("030508") if era<2 else Visuals.background(era),opacity))
		if detail>0 and opacity==1: VectorArt.rocks(c,time,Visuals.accent(era))
		return
	c.draw_texture_rect(skies[era],SCREEN,false,Color(1,1,1,opacity))
	if era<3: return
	var tint := Visuals.accent(era)
	for i in range(-16,17):
		c.draw_line(Vector2(550+i*31,740),Vector2(550+i*190,860),Color(tint,0.24*opacity),2)
	for y in [740,751,772,806,851]:
		c.draw_line(Vector2(0,y),Vector2(1100,y),Color(tint,0.32*opacity),2)
	for x in range(0,1100,10):
		var fade := 1.0-smoothstep(180,426,absf(x-550))
		c.draw_rect(Rect2(x,736,10,124),Color(Backdrop.NIGHT,opacity*fade*0.91))

func starlight(c: Control, time: float, color: Color, trim: Color) -> void:
	# Deterministic star positions. Pull in on the pickup, fly out on the chord.
	var age := time-DROP
	var charge := smoothstep(0.06,DROP,time)
	var flight := smoothstep(0.0,1.16,age)
	for i in range(165 if detail==2 else 52):
		var ray := Vector2.from_angle(i*2.39996)
		var radius := fposmod(i*89.6 + time*6 - 225*charge + 470*flight,650.0)
		var pos := (CENTER+ray*radius).round()
		if radius<96 or pos.y>710 or pos.y<158 or (pos.y>554 and absf(pos.x-550)<295): continue
		var alpha := 0.40+0.24*sin(time*2.2+i)
		var ink := Color(color if i%3 else trim,alpha)
		var speed := sin(PI*charge)*0.45 + sin(PI*flight)
		if speed>0.01:
			c.draw_line(pos,pos+ray*(22+i%64)*speed,ink,2)
		else:
			c.draw_rect(Rect2(pos,Vector2.ONE*(2+i%3)),ink)
			if i%11==0:
				c.draw_rect(Rect2(pos-Vector2(5,0),Vector2(12,2)),ink)
				c.draw_rect(Rect2(pos-Vector2(0,5),Vector2(2,12)),ink)

func halo(c: Control, time: float, color: Color, trim: Color, burst: float, beat: float) -> void:
	var radius := 179.0 + burst*26 + beat*5 - 32*sin(PI*smoothstep(0,DROP,time))
	for i in range(12):
		c.draw_circle(CENTER, radius+62-i*12,Color(color,0.012+burst*0.017))
	c.draw_circle(CENTER,radius-7,Color(Arcade.SHADOW,0.79))
	for i in range(8):
		var a := i*PI/4+time*0.31
		c.draw_arc(CENTER,radius-7,a,a+0.61,26,Color(color,0.5),2)
	for i in range(72):
		var ray := Vector2.from_angle(i*TAU/72-time*0.12)
		var major := i%9==0
		var ink := trim if major else Color(color,0.55 if i%3==0 else 0.24)
		c.draw_line(CENTER+ray*radius,CENTER+ray*(radius+(16 if major else 7)),ink,5 if major else 3)
	# A thin vector waveform becomes a bank of stepped meters.
	var era := stage_era()
	if era<2:
		for side: int in [-1,1]:
			var points := PackedVector2Array()
			for i in range(63):
				var wave := sin(i*0.42-time*10.0)
				if era==1: wave+=0.45*sin(i*0.84+time*7.0)
				var y := wave*(14+beat*32+burst*22)*sin(PI*i/62)
				points.append(CENTER+Vector2(side*(225+i*4),roundf(y)))
			c.draw_polyline(points,color,2)
		return
	for side: int in [-1,1]:
		for i in range(15):
			var x := 550+side*(226+i*16)
			var wave := 0.5+0.5*sin(i*(0.53+0.13*era)-time*(3.1+0.55*era))
			var height := roundi((2+wave*6+beat*5+burst*8)*(1-i/18.0))
			for j in range(-height,height+1):
				var tint := color.lerp(trim,absf(j)/maxf(1,height))
				c.draw_rect(Rect2(x-5,CENTER.y+j*8-3,10,6),Color(tint,0.8-i*0.032))

func ship_slice(c: Control, center: Vector2, era: int, levels: Array, top: float, bottom: float, time: float) -> void:
	# Both sets of ship layers meet exactly on the same horizontal scan line.
	var frame := int(time*6)%Visuals.frame_count(era)
	var rect := Rect2(center-Vector2(176,176)+Vector2(0,352*top),Vector2(352,352*(bottom-top)))
	for layer: int in Visuals.SHIP_DRAW_ORDER:
		var part := Visuals.ship_preview(era,layer,int(levels[layer]),frame)
		var src := part.region
		src.position.y += src.size.y*top
		src.size.y *= bottom-top
		c.draw_texture_rect_region(part.atlas,rect,src)

func scan(c: Control, center: Vector2, progress: float) -> void:
	var y := center.y+roundf(352*(0.5-progress))
	var span := 210+220*sin(progress*PI)
	for i in range(8):
		c.draw_rect(Rect2(550-span,y-3*i,span*2,6*i+2),Color(Visuals.accent(target),0.07))
	c.draw_rect(Rect2(550-span,y-2,span*2,4),Arcade.WHITE)
	for side: int in [-1,1]:
		c.draw_rect(Rect2(544+side*span,y-6,12,12),Visuals.trim(target))

func sparks(c: Control, age: float, color: Color, trim: Color) -> void:
	for i in range(32+target*8):
		var t := age/(0.85+(i%9)*0.1)
		if t>=1: continue
		var ray := Vector2.from_angle(i*2.39996)
		var distance := 117+(1-(1-t)**3)*(146+i*47%312)
		var point := CENTER+ray*distance+Vector2.DOWN*88*t*t
		var tint: Color = [trim,Arcade.WHITE,color,Visuals.threat(target)][i%4]
		c.draw_line(point.round(),(point-ray*(5+19*(1-t))).round(),Color(tint,1-t),4+i%4)

func marquee(c: Control, era: int, time: float, burst: float, beat: float) -> void:
	var label := "ERA UPGRADE"
	if time>=DROP: label = "ALL ERAS UNLOCKED" if era==6 else "NEW ERA UNLOCKED"
	if replay: label="ERA REPLAY"
	Arcade.centered(c,label,Vector2(550,36),3,Arcade.GOLD if time>=DROP else Visuals.accent(era))
	var heading: Texture2D = titles[era]
	var scale := 1.0+0.065*burst
	var size := Vector2(1100,120)*scale
	var rect := Rect2((Vector2(550,112)-size/2).round(),size.round())
	c.draw_texture_rect(heading,rect,false)
	for side: int in [-1,1]:
		var at := Vector2(550+side*186,36)
		var length := 9+roundf(5*beat)
		c.draw_line(at-Vector2(length,0),at+Vector2(length,0),Arcade.WHITE,3)
		c.draw_line(at-Vector2(0,length),at+Vector2(0,length),Arcade.WHITE,3)

func ladder(c: Control, era: int, beat: float) -> void:
	for i in range(7):
		var at := Vector2(550+(i-3)*74,574)
		var ink := Visuals.accent(i) if i<=era else Color("474264")
		if i>0: c.draw_line(at-Vector2(56,0),at-Vector2(18,0),ink,3)
		var size := 15+beat*3 if i==era else 9.0
		var points := PackedVector2Array([at+Vector2.UP*size,at+Vector2.RIGHT*size,at+Vector2.DOWN*size,at+Vector2.LEFT*size])
		c.draw_colored_polygon(points,ink if i<=era else Arcade.SHADOW)
		points.append(points[0])
		c.draw_polyline(points,Arcade.GOLD if i==era else ink,3)
		if i==era: c.draw_rect(Rect2(at-Vector2(5,5),Vector2(10,10)),Arcade.WHITE)
