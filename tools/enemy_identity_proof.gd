extends SceneTree
# Offline review board from shipped frames. Never presented as a game screenshot.
const PROOF=preload("res://tools/art_proof.gd")
func _initialize() -> void:
	var board:=Image.create_empty(190+int(Rules.DATA.available_eras)*242,910,false,Image.FORMAT_RGBA8); board.fill(Color("080d16"))
	PROOF.lettering(board,"BIT O CHAOS / BROKEN MACHINES",Vector2i(24,20),Color("ebf5e8"),3)
	PROOF.lettering(board,"3X POSES / 2X GAME SCALE / FRAME STRIP",Vector2i(24,51),Color("7eafc7"),2)
	for era: int in range(int(Rules.DATA.available_eras)):
		var x: int=180+era*242
		PROOF.lettering(board,Rules.DATA.era_names[era].to_upper(),Vector2i(x+8,92),Visuals.accent(era),2)
		for kind: int in range(3):
			var y: int=126+kind*246
			board.fill_rect(Rect2i(x,y,230,230),Visuals.panel(era))
			board.fill_rect(Rect2i(x,y,230,2),Visuals.accent(era))
			var family: String=["drone","diver","weaver"][kind]
			var frames: SpriteFrames=Visuals.frames(era,family)
			var count: int=frames.get_frame_count("idle")
			PROOF.stamp(board,frames.get_frame_texture("idle",0).get_image(),Vector2i(x+10,y+12),3)
			PROOF.stamp(board,frames.get_frame_texture("idle",count-1).get_image(),Vector2i(x+122,y+12),3)
			PROOF.lettering(board,"2X",Vector2i(x+18,y+119),Color("7eafc7"))
			PROOF.stamp(board,frames.get_frame_texture("idle",0).get_image(),Vector2i(x+58,y+112),2)
			PROOF.stamp(board,frames.get_frame_texture("idle",count-1).get_image(),Vector2i(x+138,y+112),2)
			for frame: int in range(count): PROOF.stamp(board,frames.get_frame_texture("idle",frame).get_image(),Vector2i(x+16+frame*33,y+185))
	for kind: int in range(3):
		PROOF.lettering(board,Rules.ENEMY_NAMES[kind].to_upper(),Vector2i(24,170+kind*246),Color("ebf5e8"),3)
		PROOF.lettering(board,["SNAP","FOLD","SHEAR"][kind],Vector2i(24,200+kind*246),Color("7eafc7"),2)
	PROOF.lettering(board,"SOURCE ASSETS / FIXED PIVOTS / ORIGINAL PIXEL GEOMETRY",Vector2i(24,878),Color("7eafc7"),2)
	var result: Error=board.save_png("res://docs/chaos-enemy-proof.png")
	print("Enemy identity proof: ",error_string(result)); quit(0 if result==OK else 1)
