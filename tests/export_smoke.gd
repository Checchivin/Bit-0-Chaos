extends SceneTree
var checks: int=0
var failures: Array[String]=[]
func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("smoke")
func smoke() -> void:
	var folder: String=OS.get_environment("BIT_O_CHAOS_TEST_SAVE_DIR")
	if folder.is_empty(): printerr("An isolated test folder is required"); quit(1); return
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.volume=0
	verify(game.state=="save_select","release opens on pilot selection")
	game.saves.directory=folder.path_join("saves"); game.saves.legacy_path=folder.path_join("absent-profile.json"); game.saves.legacy_reports=folder.path_join("playtests")
	var controller := InputEventJoypadButton.new()
	controller.device=4; controller.button_index=JOY_BUTTON_A; controller.pressed=true
	verify(controller.is_action_pressed("fire") and controller.is_action_pressed("ui_accept"),"alternate gamepad works in menus and combat")
	var deck := OS.get_environment("PLAYTEST_PLATFORM")=="steamdeck"
	verify(OS.has_feature("steam_deck")==deck and game.profile.settings.fullscreen==deck,"fresh platform display defaults")
	game.show_save_select(); game.show_name_entry(); game.save_pilot_name("ACE")
	verify(game.state=="title" and game.profile.levels.map(func(v: Variant) -> int: return int(v))==[0,0,0] and game.profile.highest_era==0,"new save begins at base progression")
	game.new_run(); game.arena.set_physics_process(false); game.set_physics_process(false)
	verify(game.state=="combat" and game.arena.active,"release launches combat")
	game.arena.fire(); verify(game.arena.shots.size()==1,"release cannon works")
	game.profile.levels=[2,2,2]; game.run.health=Rules.max_health(game.profile.levels); game.run.wave=10; game.run.kind="normal"; game.encounter_cleared()
	verify(game.state=="boss_ready" and game.profile.highest_era==0,"milestone waits for boss")
	game.encounter_cleared()
	verify(game.state=="era_reveal" and game.profile.highest_era==1 and game.profile.completed_boss_wave==10,"boss awards hybrid unlock")
	var disk:=Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(not disk.load_blocked and disk.highest_era==1 and int(disk.checkpoint.wave)==11,"release save reloads")
	var manifest: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json"))
	verify(manifest.size()==210,"all seven sprite families are packaged")
	for entry: Dictionary in manifest:
		var frames: SpriteFrames=Visuals.frames(int(entry.era),str(entry.id))
		verify(frames.get_frame_count("idle")==int(entry.grid[0]),"packaged sprite: "+str(entry.path))
	var audio_manifest: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/manifest.json"))
	verify(audio_manifest.size()==146,"all seven audio palettes and six fanfares are packaged")
	for entry: Dictionary in audio_manifest:
		var stream: AudioStreamWAV=load("res://"+str(entry.path))
		verify(stream!=null and stream.mix_rate==22050,"packaged audio: "+str(entry.path))
	game.profile.highest_era=6; game.profile.settings.visual_era=-1; game.arena.apply_art(); game.show_visual_menu("title"); await process_frame; await process_frame
	verify(game.arena.era==6 and game.menu_box.get_minimum_size().y<=500,"latest ERA loads and seven choices fit")
	verify(Rules.era([28,28,28],200)==6 and Rules.era([28,28,28],0)==0,"final progression requirements are included")
	game.queue_free(); await process_frame; await create_timer(.5).timeout
	print("EXPORT_SMOKE_PASS" if failures.is_empty() else "EXPORT_SMOKE_FAIL",": ",checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
