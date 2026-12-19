extends SceneTree

# Offline asset board, not a screenshot. Uses shipped images and nearest scaling.
const LETTERS: Dictionary={"A":"010101111101101","B":"110101110101110","C":"011100100100011","D":"110101101101110","E":"111100110100111","F":"111100110100100","G":"011100101101011","H":"101101111101101","I":"111010010010111","J":"001001001101010","K":"101101110101101","L":"100100100100111","M":"101111111101101","N":"101111111111101","O":"010101101101010","P":"110101110100100","Q":"010101101111011","R":"110101110101101","S":"011100010001110","T":"111010010010010","U":"101101101101111","V":"101101101101010","W":"101101111111101","X":"101101010101101","Y":"101101010010010","Z":"111001010100111","0":"111101101101111","1":"010110010010111","2":"110001010100111","3":"110001010001110","4":"101101111001001","5":"111100110001110","6":"011100111101111","7":"111001010010010","8":"111101111101111","9":"111101111001110","/":"001001010100100"}

static func lettering(board: Image, value: String, position: Vector2i, color: Color, scale_value: int=2) -> void:
	for i: int in range(value.length()):
		var glyph: String=str(LETTERS.get(value.substr(i,1),"000000000000000"))
		for pixel: int in range(15):
			if glyph.substr(pixel,1)=="1": board.fill_rect(Rect2i(position+Vector2i(i*4+pixel%3,pixel/3)*scale_value,Vector2i.ONE*scale_value),color)

static func stamp(board: Image, source: Image, position: Vector2i, scale_value: int=1) -> void:
	var enlarged: Image=source.duplicate(); enlarged.resize(source.get_width()*scale_value,source.get_height()*scale_value,Image.INTERPOLATE_NEAREST)
	board.blend_rect(enlarged,Rect2i(Vector2i.ZERO,enlarged.get_size()),position)

func _initialize() -> void:
	var eras: int=int(Rules.DATA.available_eras)
	var board := Image.create_empty(20+eras*360,820,false,Image.FORMAT_RGBA8); board.fill(Color("080d16"))
	lettering(board,"BIT O CHAOS / SIGNAL EVOLUTION",Vector2i(24,20),Color("e8f5f1"),3)
	for era_value: int in range(eras):
		var origin := Vector2i(16+era_value*360,64)
		board.fill_rect(Rect2i(origin,Vector2i(344,704)),Visuals.background(era_value))
		board.fill_rect(Rect2i(origin,Vector2i(344,2)),Visuals.accent(era_value))
		lettering(board,str(Rules.DATA.era_names[era_value]).to_upper(),origin+Vector2i(14,14),Visuals.accent(era_value),3)
		for i: int in range(40): board.fill_rect(Rect2i(origin+Vector2i((i*73+19)%338+3,(i*113+7)%660+40),Vector2i.ONE),Color("22314e"))
		for i: int in range(3):
			var rank: int=[0,3,10][i]
			var ship := Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
			for family: String in ["engine","player","weapon"]:
				var atlas: AtlasTexture=Visuals.component(era_value,family,rank).get_frame_texture("idle",0)
				ship.blend_rect(atlas.atlas.get_image(),Rect2i(atlas.region),Vector2i.ZERO)
			stamp(board,ship,origin+Vector2i(26+i*108,60),2)
			lettering(board,"RANK "+str(rank),origin+Vector2i(30+i*108,134),Color("e8f5f1"))
		lettering(board,"FLEET",origin+Vector2i(16,176),Visuals.trim(era_value))
		var fleet: Array[String]=["drone","diver","weaver","guardian","splitter","fragment","lancer"]
		for i: int in range(fleet.size()):
			var texture: Image=Visuals.texture(era_value,fleet[i]).get_image().get_region(Rect2i(0,0,32,32))
			stamp(board,texture,origin+Vector2i(22+i%4*80,202+i/4*76),2)
		lettering(board,"BOSSES",origin+Vector2i(16,368),Visuals.trim(era_value))
		var bosses: Array[String]=["swarm_mother","prism_warden","scrap_colossus","chaos_engine"]
		for i: int in range(bosses.size()):
			var position: Vector2i=origin+Vector2i(28+i%2*172,394+i/2*146)
			stamp(board,Visuals.texture(era_value,bosses[i]).get_image().get_region(Rect2i(0,0,96,96)),position)
			lettering(board,["SWARM","PRISM","SCRAP","ENGINE"][i],position+Vector2i(12,106),Color("e8f5f1"))
	lettering(board,"ASSET PROOF / NEAREST PIXELS / INDEPENDENT HULL WEAPONS CORE",Vector2i(24,790),Color("7eafc7"))
	var result: Error=board.save_png("res://docs/seven-era-art-proof.png" if eras>=7 else "res://docs/full-spectrum-art-proof.png" if eras>=5 else "res://docs/pixel-chaos-art-proof.png" if eras>=4 else "res://docs/color-arcade-art-proof.png")
	print("Art proof: ",error_string(result)); quit(0 if result==OK else 1)
