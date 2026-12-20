extends Control
## Decorative title artwork. Reads presentation only; never advances combat or RNG.
var profile: Profile
var clock: float = 0.0
var opening: bool = false

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if not visible or profile==null: return
	if not bool(profile.settings.reduced_effects): clock+=minf(delta,0.05)
	queue_redraw()

func ink(color: Color, alpha: float) -> Color:
	return Color(color,alpha)

func caption(canvas: Object, at: Vector2, value: String, color: Color, font_size: int = 14) -> void:
	canvas.draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw() -> void:
	paint(self)

func paint(canvas: Object) -> void:
	if profile==null: return
	var era: int=profile.display_era()
	var accent: Color=Visuals.accent(era)
	var trim: Color=Visuals.trim(era)
	var quiet := Color("8b9cad")
	canvas.draw_rect(Rect2(0,0,1100,860),Color("070c15"))
	if int(profile.settings.background_detail)>0:
		for i: int in range(80 if int(profile.settings.background_detail)>1 else 28):
			var x: float=fposmod(i*137.0+29.0,1080.0)
			var y: float=fposmod(i*i*19.0+47.0+clock*(1+i%3)*0.6,840.0)
			canvas.draw_rect(Rect2(x,y,2 if i%9==0 else 1,2 if i%9==0 else 1),ink(accent,0.16 if i%4 else 0.4))
	if opening:
		PixelType.word(canvas,"BIT-O-CHAOS",Vector2(160,159),12,accent,true)
		var tagline: String="A universe rebuilt one Bit at a time."
		var text_width: float=ThemeDB.fallback_font.get_string_size(tagline,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		caption(canvas,Vector2((1100-text_width)/2,292),tagline,accent,20)
		var scout := Vector2(550,403)
		canvas.draw_line(Vector2(373,435),Vector2(727,435),ink(accent,0.7),2)
		for x: int in [373,727]:
			canvas.draw_line(Vector2(x,426),Vector2(x,444),accent,2)
		Visuals.draw_ship(canvas,scout,2,0,[0,0,0])
		return
	PixelType.word(canvas,"BIT-O",Vector2(64,103),10,accent,true)
	PixelType.word(canvas,"CHAOS",Vector2(64,190),12,accent,true)
	caption(canvas,Vector2(66,306),"A universe rebuilt one Bit at a time.",quiet,18)
	var center := Vector2(806,373)
	for radius: int in [218,180,140]:
		for part: int in range(4):
			var angle: float=part*PI/2+clock*(0.025 if radius==180 else -0.012)
			canvas.draw_arc(center,radius,angle+0.13,angle+1.28,32,ink(accent,0.18 if radius!=180 else 0.4),1 if radius!=180 else 2,true)
	for part: int in range(4):
		var angle: float=part*PI/2
		var radial := Vector2.from_angle(angle)
		var tangent := radial.orthogonal()
		var mid: Vector2=center+radial*202
		canvas.draw_line(mid-tangent*31,mid+tangent*31,accent,3)
		canvas.draw_line(mid-tangent*31,mid-tangent*31-radial*9,accent,2)
		canvas.draw_line(mid+tangent*31,mid+tangent*31-radial*9,accent,2)
	canvas.draw_line(center+Vector2(-112,0),center+Vector2(-83,0),ink(accent,0.3),1)
	canvas.draw_line(center+Vector2(83,0),center+Vector2(112,0),ink(accent,0.3),1)
	var frame: int=int(clock*6)%Visuals.frame_count(era)
	var bob: float=0 if bool(profile.settings.reduced_effects) else roundf(sin(clock*0.9)*4)
	Visuals.draw_ship(canvas,center+Vector2(0,bob),8,era,profile.levels,frame)
	var era_name: String=str(Rules.DATA.era_names[era])
	var width: float=ThemeDB.fallback_font.get_string_size(era_name,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
	caption(canvas,Vector2(center.x-width/2,654),era_name,accent,24)
