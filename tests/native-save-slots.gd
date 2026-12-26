extends SceneTree

func _initialize() -> void: call_deferred("smoke")

func find_button(game: Control, prefix: String) -> Button:
	for node: Node in game.menu_nodes():
		if node is Button and node.text.begins_with(prefix): return node
	return null

func smoke() -> void:
	var folder: String="/private/tmp/bit-native-save-slots-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	var game: Control=load("res://scenes/main.tscn").instantiate()
	game.saves.directory=folder.path_join("saves")
	game.saves.legacy_path=folder.path_join("dev-profile.json")
	game.saves.legacy_reports=folder.path_join("playtests")
	root.add_child(game)
	await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.volume=0
	assert(game.state=="save_select" and game.active_save.is_empty() and game.title_art.visible and game.title_art.first_pilot)
	await process_frame
	assert(root.gui_get_focus_owner()==find_button(game,"Create pilot") and not game.hud.visible)
	find_button(game,"Settings").pressed.emit()
	assert(game.state=="settings" and game.saves.entries().is_empty())
	game.settings_back()
	var original := Profile.new(); original.path=game.saves.legacy_path; original.levels=[8,10,7]; original.highest_era=3; original.bits=1234
	assert(original.save())
	var before: PackedByteArray=FileAccess.get_file_as_bytes(original.path)
	game.show_save_select(); await process_frame; await process_frame
	assert(find_button(game,"Original save")!=null and find_button(game,"Create pilot")!=null)
	assert(root.gui_get_focus_owner() is Button)
	find_button(game,"Create pilot").pressed.emit()
	assert(game.state=="pilot_name" and not game.saves.exists("1"))
	game.save_pilot_name("JET")
	assert(game.active_save=="1" and game.state=="title")
	assert(game.profile.bits==0 and Rules.progress(game.profile.levels)==0 and game.profile.highest_era==0)
	assert(game.arena.era==0 and game.profile.checkpoint.is_empty())
	assert(FileAccess.get_file_as_bytes(original.path)==before)
	game.new_run(); game.arena._physics_process(0.02)
	assert(game.run.wave==1 and game.run.health==100 and game.arena.enemies[0].hp==20)
	game.show_title(); game.change_save(); game.load_save("original")
	assert(game.profile.bits==1234 and game.arena.era==3 and game.profile.highest_era==3)
	game.show_save_select(); game.create_save()
	assert(game.active_save=="2" and Rules.progress(game.profile.levels)==0)
	game.change_save(); game.load_save("1")
	assert(find_button(game,"Continue wave 1")!=null and int(game.profile.checkpoint.wave)==1)
	game.change_save(); game.show_delete_confirmation("1"); await process_frame; await process_frame
	assert(root.gui_get_focus_owner()==find_button(game,"Cancel"))
	find_button(game,"Cancel").pressed.emit()
	assert(game.saves.exists("1") and game.state=="save_select")
	game.show_delete_confirmation("1"); find_button(game,"Delete JET").pressed.emit()
	assert(not game.saves.exists("1") and game.saves.exists("2"))
	game.create_save()
	assert(game.active_save=="1" and game.profile.checkpoint.is_empty() and not FileAccess.file_exists(game.profile.path+".bak"))
	game.change_save(); game.show_delete_confirmation("original"); game.confirm_save_deletion()
	assert(not game.saves.exists("original") and FileAccess.get_file_as_bytes(original.path)==before)
	assert(FileAccess.file_exists(game.saves.directory.path_join("original-deleted.json")))
	var store := SaveSlots.new(); store.directory=game.saves.directory; store.legacy_path=original.path
	assert(store.entries().size()==2 and not store.exists("original"))
	game.show_save_select(); game.quit_game()
	assert(FileAccess.get_file_as_bytes(original.path)==before and game.active_save.is_empty())
	print("Native save selection: 23 smoke assertions passed; pilot-first launch, pre-pilot settings, isolated fresh profiles, original progress, base wave one, switching, Cancel-first deletion and recovery copies; headless only.")
	game.free(); await create_timer(0.5).timeout; quit()
