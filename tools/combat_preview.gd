extends SceneTree
## Render identical staged action in the real arena, with disposable pilot data.
const OUTPUT := "res://builds/ui-proofs"
var game: Control
var arena: Arena
var samples: Array[Texture2D] = []

func _initialize() -> void:
	call_deferred("capture")

func snap(label: String) -> void:
	if game.state == "pause": game.unpause()
	game.update_hud()
	arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(OUTPUT.path_join("combat-" + label + ".png"))

func capture() -> void:
	if DisplayServer.get_name() == "headless" or not "--sandbox-profile" in OS.get_cmdline_user_args():
		printerr("Run in a graphical window with -- --sandbox-profile")
		quit(1)
		return
	var folder := OS.get_cache_dir().path_join("combat-preview-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	arena = game.arena
	game.set_physics_process(false)
	arena.set_physics_process(false)
	game.lobby_settings.volume = 0
	game.create_save()
	game.new_run()
	game.run.seed_value = 103
	game.run.wave = 17
	game.profile.bits = 765
	for era in range(7):
		var tier: int = [0,2,6,11,14,17,28][era]
		game.run.score = 18400
		game.profile.highest_era = era
		game.profile.levels = [tier,tier,tier]
		game.run.health = Rules.max_health(game.profile.levels)
		game.begin_saved_encounter()
		arena.invulnerable = 0
		arena._physics_process(0.01)
		arena.clear_transients()
		arena.plan.clear()
		arena.spawn_index = 0
		arena.elapsed = 4
		for row in [[1,46,68],[0,106,112],[2,263,80],[1,326,126],[4,184,56],[5,123,185],[6,268,186],[7,62,214],[2,315,221]]:
			arena.spawn({"kind":row[0],"x":row[1],"y":row[2]})
		for p in [Vector2(43,136),Vector2(107,147),Vector2(226,197),Vector2(165,281),Vector2(308,284),Vector2(261,247)]:
			arena.hostile.append({"pos":p,"vel":Vector2(14,112)})
		for y in [132,224,316]:
			arena.shots.append({"pos":Vector2(192,y)})
		for p in [Vector2(191,103),Vector2(246,305),Vector2(80,264)]:
			arena.spawn({"kind":0,"x":p.x,"y":p.y})
			arena.damage_enemy(arena.enemies[-1],100000)
		await process_frame
		for i in range(3): arena.effects[i].life = [0.27,0.17,0.08][i]
		await snap(str(era))
		if era == 0 or era == 6:
			game.profile.settings.reduced_effects = true
			await snap("reduced-%d" % era)
			game.profile.settings.reduced_effects = false
			arena.clear_transients()
			for kind in range(8,12):
				arena.spawn({"kind":kind,"x":192})
				var boss: Actor = arena.enemies[-1]
				boss.position = Vector2(100 + (kind % 2)*182, 90 if kind < 10 else 243)
				boss.boss_phase = "recovery"
			await process_frame
			await snap("bosses-%d" % era)
		await collect_sample()
	game.hide()
	var board := Control.new()
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board.draw.connect(draw_board.bind(board))
	root.add_child(board)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUTPUT.path_join("combat-eras.png"))
	board.free()
	game.audio.reset()
	await create_timer(0.5).timeout
	game.free()
	quit()

# One strip of the same live viewport per era, including the sprite shaders.
func collect_sample() -> void:
	arena.clear_transients()
	game.profile.settings.background_detail = 0
	arena.apply_background()
	arena.spawn({"kind":9,"x":192})
	var boss: Actor = arena.enemies[0]
	boss.position = Vector2(192,244)
	boss.boss_phase = "recovery"
	for row in [[0,176,140],[2,208,140],[1,176,177],[5,208,177]]:
		arena.spawn({"kind":row[0],"x":row[1],"y":row[2]})
	arena.shots.append({"pos":Vector2(177,88)})
	arena.hostile.append({"pos":Vector2(207,94),"vel":Vector2.DOWN})
	arena.effects.append({"pos":Vector2(192,34),"life":0.28})
	arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	samples.append(ImageTexture.create_from_image(arena.get_viewport().get_texture().get_image()))
	game.profile.settings.background_detail = 2
	arena.apply_background()

func draw_board(canvas: Control) -> void:
	canvas.draw_rect(Rect2(0,0,1100,860),Color("050419"))
	var white := Color("ebf5e8")
	PixelType.word(canvas,"BIT-O-CHAOS   /   COMBAT ART",Vector2(36,31),3,white)
	for row in [["SHIP",195],["FLEET",337],["BOSS",507],["SHOTS",658],["BLAST",775]]:
		PixelType.word(canvas,row[0],Vector2(26,row[1]-7),2,white)
	for era in range(samples.size()):
		var x := 171 + era * 142
		var ink := Visuals.accent(era)
		canvas.draw_rect(Rect2(x-68,80,136,760),Visuals.background(era))
		canvas.draw_rect(Rect2(x-68,80,136,3),ink)
		var words := str(Rules.DATA.era_names[era]).to_upper().split(" ")
		for i in range(words.size()):
			PixelType.word(canvas,words[i],Vector2(x-words[i].length()*6,98+21*i),2,ink)
		for row in [[352,195,32,3],[158,337,72,2],[244,507,96,1.5],[91,658,46,2],[34,775,62,2]]:
			var size := Vector2(minf(136.0/row[3],96),row[2])
			var dest: Vector2 = size * row[3]
			canvas.draw_texture_rect_region(samples[era],Rect2(Vector2(x,row[1])-dest/2,dest),Rect2(Vector2(192,row[0])-size/2,size))
