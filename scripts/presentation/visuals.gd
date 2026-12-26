class_name Visuals
extends RefCounted
const Fleet := preload("res://scripts/presentation/vector_fleet.gd")
const SHIP_LAYERS: Array[String] = ["player", "weapon", "engine"]
const SHIP_DRAW_ORDER: Array[int] = [2, 0, 1]
const ENEMY_ART: Array[String] = ["drone", "diver", "weaver", "drone", "guardian", "splitter", "fragment", "lancer", "swarm_mother", "prism_warden", "scrap_colossus", "chaos_engine"]
static var cache: Dictionary = {}
static var frame_cache: Dictionary = {}
static var lighting_cache: Dictionary = {}

static func lighting(era_value: int, friendly: bool) -> ShaderMaterial:
	if era_value < 3: return null
	var key := Vector2i(era_value, int(friendly))
	if not lighting_cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/presentation/fleet_lighting.gdshader")
		material.set_shader_parameter("era", era_value)
		material.set_shader_parameter("rim", accent(era_value) if friendly else threat(era_value))
		material.set_shader_parameter("trim", trim(era_value))
		lighting_cache[key] = material
	return lighting_cache[key]

static func frame_count(era_value: int) -> int:
	return 6 if era(era_value)>=4 else 4 if era(era_value)>=3 else 2
static func era(highest: int) -> int:
	return clampi(highest,0,int(Rules.DATA.available_eras)-1)
static func detail(rank: int) -> int:
	var tier: int=0
	for threshold: int in [1,3,6,10]:
		if rank>=threshold: tier+=1
	return tier
static func component(era_value: int, family: String, rank: int) -> SpriteFrames:
	return frames(era_value,component_name(family,rank))

static func component_name(family: String, rank: int) -> String:
	var tier := detail(rank)
	return family if tier == 0 else "%s_%d" % [family,tier]
static func detail_name(track: int, rank: int) -> String:
	return [["Scout shell","Armor fins","Segmented plates","Wing braces","Full bulwark"],["Single cannon","Twin mounts","Split barrels","Triple array","Siege housings"],["Basic exhaust","Twin thrusters","Reactor rails","Ion wake","Arc reactor"]][track][detail(rank)]
static func texture(era: int, family: String) -> Texture2D:
	var path: String = "res://assets/sprites/era_%02d/%s.png" % [Visuals.era(era),family]
	if not cache.has(path):
		var vector := Fleet.sheet(family, era) if era < 2 else null
		cache[path] = vector if vector else load(path)
	return cache[path]
static func frames(era: int, family: String) -> SpriteFrames:
	var key: String="%d/%s"%[Visuals.era(era),family]
	if frame_cache.has(key): return frame_cache[key]
	var size: int=96 if family in Fleet.BOSSES else 32
	var result := SpriteFrames.new()
	result.add_animation("idle"); result.set_animation_speed("idle",10 if Visuals.era(era)>=4 else 8 if Visuals.era(era)>=3 else 6)
	for i: int in range(frame_count(era)):
		var atlas := AtlasTexture.new(); atlas.atlas=texture(era,family); atlas.region=Rect2(i*size,0,size,size); result.add_frame("idle",atlas)
	frame_cache[key]=result
	return result
static func accent(era: int) -> Color:
	return Color("d6b8ff") if era>=6 else Color("73ffdf") if era>=5 else Color("8de3ff") if era>=4 else Color("75f4c0") if era>=3 else Color("49dfe5") if era>=2 else Color("4ce2d0") if era>0 else Color("ebf5e8")
static func threat(era: int) -> Color:
	return Color("ff749f") if era>=6 else Color("ff827c") if era>=5 else Color("ff8b87") if era>=4 else Color("ffbd72") if era>=3 else Color("f5ae52") if era>=2 else Color("f49f57") if era>0 else accent(era)
static func trim(era: int) -> Color:
	return Color("fff0aa") if era>=6 else Color("ff83ed") if era>=5 else Color("ffd17e") if era>=4 else Color("b79af7") if era>=3 else Color("9e73dd") if era>=2 else accent(era)
static func background(era: int) -> Color:
	return Color("100b20") if era>=6 else Color("071b22") if era>=5 else Color("0a1020") if era>=4 else Color("0b1020") if era>=3 else Color("0c1224") if era>=2 else Color("080d16")
static func panel(era: int) -> Color:
	return Color("241638") if era>=6 else Color("102d37") if era>=5 else Color("142238") if era>=4 else Color("19243b") if era>=3 else Color("182339") if era>=2 else background(era)
static func core(era: int) -> Color:
	return trim(era) if era>=4 else accent(era)
static func chaos_enemy_pose(kind: int, era_value: int, age: float, shot_timer: float, y: float) -> int:
	var count: int=frame_count(era_value)
	if kind==0:
		# Seat Fault's detached key just before an eligible shot; recoil after it.
		if y>12 and y<290 and shot_timer<=0.22: return count-1
		if shot_timer>2.35: return 0
		return int(age*3)%maxi(1,count-1)
	if kind==1:
		# Shunt's existing dashed warning runs from 1.2 to 2 seconds.
		if age>=2: return count-1
		if age>1.2: return 0 if count==2 else mini(count-2,1+int((age-1.2)*4))
		return 0
	return int(age*4)%count
static func boss_pose(kind: int, phase: String, stage: int = 1, era_value: int = 3, age: float = 0) -> int:
	if era_value>=4:
		if phase=="open": return 4
		if phase=="transition": return 5
		if phase in ["firing","volley"]: return 3
		if phase=="warning": return 2
		return int(age*3)%2
	if phase in ["open","transition"]: return 2
	if phase in ["firing","volley"]: return 3
	if phase=="warning": return 1
	return mini(2,stage-1) if kind==11 else 0

# Render stroke art at preview resolution so large Hangar views stay sharp.
static func preview(era_value: int, family: String, frame: int = 0) -> AtlasTexture:
	if era_value >= 2: return frames(era_value,family).get_frame_texture("idle",frame)
	var key := "preview/%d/%s" % [era_value,family]
	if not cache.has(key):
		var sheet := Fleet.sheet(family,era_value,6)
		if not sheet: return frames(era_value,family).get_frame_texture("idle",frame)
		var side := sheet.get_height()
		var poses: Array[AtlasTexture] = []
		for i in range(2):
			var pose := AtlasTexture.new()
			pose.atlas = sheet
			pose.region = Rect2(side*i,0,side,side)
			poses.append(pose)
		cache[key] = poses
	return cache[key][frame % 2]

static func ship_preview(era_value: int, track: int, rank: int, frame: int = 0) -> AtlasTexture:
	return preview(era_value, component_name(SHIP_LAYERS[track],rank), frame)

static func draw_ship(canvas: Object, center: Vector2, scale_value: int, era_value: int, levels: Array, frame: int = 0) -> void:
	var side: int = 32 * scale_value
	var rect := Rect2((center - Vector2.ONE * (side / 2.0)).round(), Vector2(side, side))
	for track: int in SHIP_DRAW_ORDER:
		var atlas: AtlasTexture = ship_preview(era_value, track, int(levels[track]), frame)
		canvas.draw_texture_rect_region(atlas.atlas, rect, atlas.region)

static func ship_icon(era_value: int, levels: Array) -> Texture2D:
	var side := int(ship_preview(era_value,0,int(levels[0])).region.size.x)
	var result := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	result.fill(Color.TRANSPARENT)
	for track: int in SHIP_DRAW_ORDER:
		var atlas: AtlasTexture = ship_preview(era_value, track, int(levels[track]))
		var source: Image = atlas.atlas.get_image()
		source.convert(Image.FORMAT_RGBA8)
		result.blend_rect(source, Rect2i(atlas.region), Vector2i.ZERO)
	result.resize(64, 64, Image.INTERPOLATE_LANCZOS if era_value < 2 else Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(result)

static func enemy_portrait(era_value: int, kind: int) -> Texture2D:
	return frames(era_value, ENEMY_ART[kind]).get_frame_texture("idle", 0)
