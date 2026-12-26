extends SceneTree
## Capture every unlock using disposable saves. --motion renders 24 fps for the fanfares.
const OUT := "res://builds/ui-proofs/unlocks"
const FPS := 24

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	if DisplayServer.get_name()=="headless" or not "--sandbox-profile" in OS.get_cmdline_user_args():
		printerr("Run in a graphical window with -- --sandbox-profile")
		quit(1)
		return
	var folder := OS.get_cache_dir().path_join("unlock-preview-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	DirAccess.make_dir_recursive_absolute(OUT)
	var game: Control=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.arena.set_physics_process(false)
	game.lobby_settings.volume=0
	await process_frame
	game.create_save()
	var motion := "--motion" in OS.get_cmdline_user_args()
	for era in range(1,7):
		var level := int(Rules.DATA.era_thresholds[era])/3
		game.profile.levels=[level,level,level-1]
		game.profile.bits=999999
		game.profile.completed_boss_wave=int(Rules.DATA.era_wave_thresholds[era])
		game.profile.highest_era=era-1
		game.show_shop(true)
		await process_frame
		game.purchase(2,true)
		if game.state!="era_reveal":
			printerr("No reveal for ",era)
			quit(1)
			return
		await process_frame
		await process_frame
		var last := 0.0
		for frame in range(4*FPS):
			if not motion and not frame in [0,30,36,78]: continue
			var at := float(frame)/FPS
			game._physics_process(at-last)
			last=at
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var filename := OUT.path_join("%04d.png"%((era-1)*FPS*4+frame))
			if image.save_png(filename)!=OK:
				quit(1)
				return
		print("Captured ",Rules.DATA.era_names[era])
		game.close_reveal()
		await process_frame
	game.quit_game()
