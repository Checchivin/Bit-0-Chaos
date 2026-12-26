extends SceneTree
## Render the real skies at native resolution without loading a pilot.
## Add -- --motion to export eight seconds of numbered frames at 24 fps.
const OUT := "res://builds/ui-proofs"
const ARENA := preload("res://scenes/arena.tscn")
var skies: Array[Node2D] = []
var board: SubViewport

func _initialize() -> void:
	call_deferred("capture")

func sky_position(i: int) -> Vector2i:
	return Vector2i(16 + i*400,94) if i<4 else Vector2i(216 + (i-4)*400,532)

func draw_board(canvas: Control) -> void:
	canvas.draw_rect(Rect2(0,0,1616,944),Color("040311"))
	PixelType.word(canvas,"BIT-O-CHAOS   /   STARFIELDS",Vector2(556,22),3,Color("ebf5e8"))
	for i in range(skies.size()):
		var p := Vector2(sky_position(i))
		var ink := Visuals.accent(i)
		var label := "0%d   %s" % [i+1,str(Rules.DATA.era_names[i]).to_upper()]
		PixelType.word(canvas,label,p-Vector2(0,24),2,ink)
		canvas.draw_rect(Rect2(p-Vector2.ONE,Vector2(386,386)),Color(ink,0.38),false)
		canvas.draw_texture(skies[i].get_viewport().get_texture(),p)
		for j in range(3):
			canvas.draw_rect(Rect2(p+Vector2(344+j*14,-24),Vector2(9,14)),Color(ink,0.28+j*0.32))

func capture() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("A graphical renderer is required.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	board = SubViewport.new()
	board.size = Vector2i(1616,944)
	board.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(board)
	for era in range(7):
		var view := SubViewport.new()
		view.size = Vector2i(384,384)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		board.add_child(view)
		var arena := ARENA.instantiate()
		var sky = arena.get_node("Starfield")
		arena.remove_child(sky)
		arena.free()
		view.add_child(sky)
		sky.configure(era,2)
		sky.advance(2.0,false)
		skies.append(sky)
	var canvas := Control.new()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.draw.connect(draw_board.bind(canvas))
	board.add_child(canvas)
	await process_frame
	await RenderingServer.frame_post_draw
	var still := board.get_texture().get_image()
	still.save_png(OUT.path_join("starfields.png"))
	for sky in skies: sky.advance(1.0,true)
	await RenderingServer.frame_post_draw
	if board.get_texture().get_image().get_data()!=still.get_data():
		printerr("Reduced effects changed the sky")
		quit(1)
		return
	for sky in skies: sky.advance(1.0,false)
	await RenderingServer.frame_post_draw
	var moved := board.get_texture().get_image()
	for i in range(7):
		var cell := Rect2i(sky_position(i),Vector2i(384,384))
		if moved.get_region(cell).get_data()==still.get_region(cell).get_data():
			printerr("No motion in sky ",i)
			quit(1)
			return
	for detail in [0,1,2]:
		for i in range(7): skies[i].configure(i,detail)
		await RenderingServer.frame_post_draw
		for sky in skies:
			var pixels := sky.get_viewport().get_texture().get_image()
			if pixels.is_invisible() or (pixels.detect_alpha()!=Image.ALPHA_NONE):
				printerr("Missing sky")
				quit(1)
				return
			var flat := Image.create_empty(384,384,false,pixels.get_format())
			flat.fill(pixels.get_pixel(0,0))
			if (pixels.get_data()==flat.get_data())!=(detail==0):
				printerr("Unexpected detail level ",detail)
				quit(1)
				return
	print("All seven skies animate, freeze under Reduced Effects and render at all three detail levels.")
	if "--motion" in OS.get_cmdline_user_args():
		var dir := OUT.path_join("starfield-frames")
		DirAccess.make_dir_recursive_absolute(dir)
		for frame in range(192):
			for sky in skies: sky.advance(1.0/24.0,false)
			await RenderingServer.frame_post_draw
			board.get_texture().get_image().save_png(dir.path_join("%04d.png"%frame))
	quit()
