extends SceneTree
## Render the live scene with synthetic save data. Run without --headless.

const OUTPUT: String = "res://builds/ui-proofs"
var game: Control

func _initialize() -> void:
	call_deferred("capture")

func frame(name_value: String) -> void:
	game.update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	assert(image.save_png(OUTPUT.path_join(name_value+".png"))==OK)
	print("Saved ",OUTPUT.path_join(name_value+".png"),"  viewport ",image.get_size(),"  window ",root.size,"  stretch ",root.get_stretch_transform().get_scale())

func capture() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Use a graphical display to capture the actual viewport.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var folder: String=OS.get_cache_dir().path_join("bit-preview-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	game=load("res://scenes/main.tscn").instantiate()
	game.saves.directory=folder.path_join("saves")
	game.saves.legacy_path=folder.path_join("dev-profile.json")
	game.saves.legacy_reports=folder.path_join("playtests")
	root.add_child(game)
	game.set_physics_process(false); game.arena.set_physics_process(false)
	game.lobby_settings.volume=0.0
	await frame("00-pilot-selection")
	game.create_save()
	await frame("01-fresh-title")
	game.new_run()
	game.run.wave=6
	game.bank_message="+75 Bits banked"
	game.bank_remaining=3.5
	game.show_shop(false)
	await frame("02-wave5-stop")
	game.profile.settings.playtest_reports=false
	game.profile.settings.reduced_effects=true
	game.profile.levels=[5,5,5]; game.profile.highest_era=1
	game.profile.bits=8; game.profile.record=28
	game.run.wave=11; game.run.health=175; game.start_encounter()
	game.show_title()
	await frame("02-returning-home")
	var other: String=game.saves.create_slot({"volume":0.0})
	assert(not other.is_empty())
	var legacy := Profile.new()
	legacy.path=game.saves.legacy_path; legacy.bits=920; legacy.record=85
	legacy.highest_era=4; legacy.levels=[9,11,7]; legacy.settings.volume=0.0
	assert(legacy.save())
	assert(not game.saves.create_slot({"volume":0.0}).is_empty())
	game.change_save()
	await frame("03-pilots")
	game.load_save("1")
	game.enter_hangar("title")
	await frame("04-hangar-hull-preview")
	game.show_title(); game.resume_run()
	game.arena._physics_process(1.0/60)
	game.arena.spawn({"kind":4,"x":194.0,"y":137.0})
	game.arena.spawn({"kind":0,"x":163.0,"y":166.0})
	game.arena.spawn({"kind":7,"x":279.0,"y":108.0})
	var lancer: Actor=game.arena.enemies[-1]
	lancer.beam_phase="warning"; lancer.beam_x=279.0; lancer.beam_y=128.0
	game.run.health=123
	game.arena.pulse_timer=8
	game.lesson_key="guardian"
	await frame("05-flight")
	game.pause_game()
	await frame("06-pause")
	game.unpause()
	game.profile.highest_era=4
	game.run.wave=30; game.run.kind="regular"; game.run.seed_value=1
	while Rules.regular_boss(game.run.wave,game.run.seed_value)!=10:
		game.run.seed_value+=1
	game.show_boss_ready()
	await frame("07-boss-briefing")
	game.start_encounter(); game.arena._physics_process(1.0/60)
	var boss: Actor=game.arena.boss_actor()
	game.arena.damage_enemy(boss,boss.max_hp,0)
	await frame("08-boss-flight")
	game.profile.highest_era=4; game.profile.levels=[17,17,16]; game.profile.bits=9000
	game.profile.completed_boss_wave=100
	game.show_shop(true); game.purchase(2,true)
	await frame("09-era-reveal")
	game.close_reveal()
	game.show_visual_menu("hangar",5,1)
	await frame("09b-era-gallery")
	game.show_title(); game.show_practice_menu()
	await frame("10-boss-practice")
	game.select_practice_boss(10)
	game.cycle_practice_era(-1)
	game.focus_menu("Era")
	await frame("10b-practice-era")
	game.show_practice_menu()
	game.select_boss_rush()
	await frame("10c-boss-rush")
	game.open_rush_board()
	await frame("10d-rush-leaderboard")
	game.close_rush_board()
	game.show_title(); game.resume_run()
	game.open_portal(1,144)
	game._physics_process(1.3)
	# The transition marker remains visible while held inputs are released.
	Input.action_press("fire")
	game.open_portal(2,144)
	game._physics_process(1.3)
	await frame("11-reduced-effects-shift")
	Input.action_release("fire")
	game._physics_process(0.02)
	game.run.pending=38
	game.arena.invulnerable=0; game.arena.hit_player(999999)
	await frame("12-signal-lost")
	game.show_settings("death"); game.show_controls()
	await frame("13-controls")
	game.lesson_key=""
	for rail: int in range(4):
		game.new_run()
		game.run.wave=22; game.run.rail=rail; game.start_encounter()
		game.arena._physics_process(0.02)
		game.arena.spawn({"kind":0,"x":158.0,"y":132.0})
		game.arena.fire()
		await frame("rail-%s"%Rules.RAILS[rail].to_lower())
	for screen_size: Vector2i in [Vector2i(1280,960),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=screen_size
		await frame("layout-%dx%d"%[screen_size.x,screen_size.y])
	game.profile.settings.fullscreen=true; game.apply_window_mode()
	await create_timer(0.7).timeout
	await frame("layout-display-fullscreen")
	game.free()
	await process_frame
	quit()
