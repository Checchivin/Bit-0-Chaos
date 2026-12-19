extends SceneTree

# An offline proof drawn from the same geometry as the game, not a screenshot.
const Proof=preload("res://tools/art_proof.gd")

func pixel(board: Image, point: Vector2i, ink: Color) -> void:
	if point.x<0 or point.y<0 or point.x>=board.get_width() or point.y>=board.get_height(): return
	var below: Color=board.get_pixelv(point)
	board.set_pixelv(point,below.lerp(Color(ink.r,ink.g,ink.b,1),ink.a))

func geometry(board: Image, data: Array[Dictionary]) -> void:
	for item: Dictionary in data:
		var points: PackedVector2Array=item.points
		for i: int in range(points.size()-1):
			var distance: int=maxi(1,ceili(points[i].distance_to(points[i+1])))
			for step: int in range(distance+1):
				var point: Vector2i=Vector2i(points[i].lerp(points[i+1],float(step)/distance).round())
				for offset: int in range(int(item.width)): pixel(board,point+Vector2i(offset,0),item.color)

func _initialize() -> void:
	var era_value: int=int(Rules.DATA.available_eras)-1
	var board := Image.create_empty(1192,928,false,Image.FORMAT_RGBA8); board.fill(Visuals.background(era_value))
	Proof.lettering(board,"FULL SPECTRUM PULSE / FULL AND REDUCED" if era_value>=4 else "CHAOS PULSE / FULL AND REDUCED EFFECTS",Vector2i(16,14),Visuals.accent(era_value),3)
	for row: int in range(2):
		for column: int in range(3):
			var progress: float=[0.08,0.35,0.7][column]
			var position := Vector2i(16+column*392,76+row*416)
			var frame := Image.create_empty(384,384,false,Image.FORMAT_RGBA8); frame.fill(Visuals.background(era_value))
			for i: int in range(35): frame.fill_rect(Rect2i(Vector2i((i*73+19)%380,(i*113+7)%330),Vector2i.ONE),Color("30425d"))
			geometry(frame,CombatFX.pulse(era_value,progress,Vector2(192,352),4,row==1))
			if row==0 and progress<0.55:
				var index: int=mini(Visuals.frame_count(era_value)-1,int(progress*Visuals.frame_count(era_value)/0.55))
				var glyph: Image=Visuals.texture(era_value,"pulse").get_image().get_region(Rect2i(index*32,0,32,32)); glyph.resize(64,64,Image.INTERPOLATE_NEAREST)
				frame.blend_rect(glyph,Rect2i(0,0,64,64),Vector2i(160,320))
			for family: String in ["engine","player","weapon"]:
				var atlas: AtlasTexture=Visuals.component(era_value,family,10).get_frame_texture("idle",0)
				frame.blend_rect(atlas.atlas.get_image(),Rect2i(atlas.region),Vector2i(176,336))
			Proof.stamp(board,frame,position)
			Proof.lettering(board,("FULL " if row==0 else "REDUCED ")+["EARLY","MID","LATE"][column],position-Vector2i(0,20),Visuals.trim(era_value))
	Proof.lettering(board,"COSMETIC SNAPSHOTS / SHIP ORIGIN / DAMAGE RESOLVES ON CAST",Vector2i(16,904),Color("9ec3d1"))
	var result: Error=board.save_png("res://docs/full-spectrum-pulse-proof.png" if era_value>=4 else "res://docs/pixel-chaos-pulse-proof.png")
	print("Pulse proof: ",error_string(result)); quit(0 if result==OK else 1)
