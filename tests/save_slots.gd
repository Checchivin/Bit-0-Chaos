extends SceneTree

var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func find_button(game: Control, prefix: String) -> Button:
	for node: Node in game.menu_nodes():
		if node is Button and node.text.begins_with(prefix): return node
	return null

func press_key(code: Key) -> void:
	var event := InputEventKey.new(); event.keycode=code; event.physical_keycode=code; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func press_pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new(); event.button_index=code; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func write_text(path: String, contents: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE); file.store_string(contents); file.close()

func run_tests() -> void:
	var folder: String="res://builds/save-slot-tests/"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	var store := SaveSlots.new(); store.directory=folder.path_join("saves"); store.legacy_path=folder.path_join("profile-v1.json"); store.legacy_reports=folder.path_join("playtests")
	verify(store.entries().is_empty() and not DirAccess.dir_exists_absolute(store.directory),"listing empty saves performs no storage write")
	verify(store.load_slot("../profile-v1.json")==null and not store.delete_slot("../profile-v1.json"),"slot operations only accept declared identities")
	var original := Profile.new(); original.path=store.legacy_path; original.bits=5432; original.levels=[8,10,7]; original.highest_era=3; original.record=77
	original.settings.volume=0; original.settings.deadzone=0.5; original.settings.bindings={"fire":[{"type":"key","code":KEY_Q}]}
	var saved_run := RunState.new(); saved_run.run_id="original-owner"; saved_run.seed_value=4242; saved_run.wave=20; saved_run.kind="regular"; saved_run.health=173; saved_run.score=1200; saved_run.rail=2; saved_run.entry_x=112; saved_run.pulse_cooldown=8
	original.checkpoint=saved_run.checkpoint()
	verify(original.save() and original.save(),"create an upgraded original profile and its backup")
	write_text(store.legacy_path+".rejected-fixture","rejected save bytes")
	var original_bytes: PackedByteArray=FileAccess.get_file_as_bytes(original.path)
	var original_backup: PackedByteArray=FileAccess.get_file_as_bytes(original.path+".bak")
	var entries: Array[Dictionary]=store.entries()
	verify(entries.size()==1 and entries[0].id=="original" and entries[0].summary.contains("Pixel Chaos"),"the existing profile is selectable without migration or repurchase")
	verify(FileAccess.get_file_as_bytes(original.path)==original_bytes and FileAccess.get_file_as_bytes(original.path+".bak")==original_backup,"save summaries preserve original and backup bytes")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.volume=0
	# First-run launch/navigation is exercised with real input in ui_journeys.gd.
	# This suite uses its own store so its legacy save can be asserted byte-for-byte.
	game.saves=store; game.notice=""; game.show_save_select(); await process_frame; await process_frame
	verify(root.gui_get_focus_owner() is Button and find_button(game,"Original save")!=null and find_button(game,"Create pilot")!=null,"startup has focused load/create actions with keyboard/gamepad access")
	verify(not DirAccess.dir_exists_absolute(store.directory),"opening and navigating Pilots creates no save")
	await press_key(KEY_F10)
	verify(FileAccess.get_file_as_bytes(original.path)==original_bytes and not DirAccess.dir_exists_absolute(store.directory),"control recovery at the picker cannot save the temporary empty profile over the original")
	await press_key(KEY_DOWN); await press_key(KEY_ENTER)
	await press_key(KEY_N); await press_key(KEY_X); await press_key(KEY_ENTER)
	verify(game.state=="title" and game.active_save=="1" and store.exists("1"),"keyboard creates and selects the first fresh save")
	verify(game.profile.bits==0 and Rules.progress(game.profile.levels)==0 and game.profile.highest_era==0 and game.profile.record==0 and game.profile.checkpoint.is_empty() and game.profile.settled.is_empty(),"fresh save starts without upgrades, currency, eras, records or a checkpoint")
	verify(game.arena.era==0 and not game.hud.visible and game.menu_box.get_child(1).text.contains("Monochrome") and find_button(game,"Continue boss encounter")==null,"fresh save presents the actual opening look and launch flow")
	verify(game.reports.baseline.fresh_profile and game.reports.baseline.save_id=="1" and game.reports.directory==store.reports_path("1"),"fresh reports identify and belong to their selected save")
	var space := InputEventKey.new(); space.physical_keycode=KEY_SPACE
	verify(InputMap.event_is_action(space,"fire") and game.profile.settings.volume==0.3,"fresh saves use default controls/settings instead of inherited remaps")
	game.reports.enabled=true; game.new_run(); game.arena._physics_process(0.02)
	verify(game.run.wave==1 and game.run.health==100 and game.arena.pulse_timer==0 and game.arena.enemies[0].hp==20,"fresh launch has the base ship, ready pulse and introductory wave")
	game.profile.bits=100; verify(game.profile.buy(0),"the first fresh profile can buy its own permanent upgrade")
	game.profile.bank("same-encounter",20); game.profile.settings.volume=0; game.profile.save()
	var first_profile: Dictionary=game.profile.data().duplicate(true)
	var first_report: PlaytestReport=game.reports
	game.show_title(); find_button(game,"Pilots").pressed.emit(); await process_frame; await process_frame
	verify(game.state=="save_select" and game.active_save.is_empty() and game.profile.highest_era==0 and game.arena.enemies.is_empty(),"Change save returns to neutral selection and clears live gameplay")
	verify(first_report.encounters.size()==1 and first_report.encounters[0].outcome=="title" and FileAccess.file_exists(store.reports_path("1").path_join(first_report.session_id+".json")),"leaving a save flushes its own report without mixing sessions")
	find_button(game,"Create pilot").pressed.emit(); await process_frame
	game.save_pilot_name("SKY")
	verify(game.active_save=="2" and game.profile.bits==0 and Rules.progress(game.profile.levels)==0 and game.profile.settings.volume==0.3,"a second save has independent fresh progress and settings")
	verify(game.profile.bank("same-encounter",20),"encounter settlement ledgers are independent between profiles")
	game.profile.save(); game.change_save(); game.load_save("1")
	verify(game.profile.bits==int(first_profile.bits) and int(game.profile.levels[0])==1 and game.profile.settings.volume==0 and game.profile.settled.has("same-encounter"),"loading a different slot restores its own upgrades, Bits, settings and ledger")
	verify(game.reports.regular_seconds==0 and game.reports.practice_seconds==0 and game.reports.baseline.save_id=="1","a loaded save starts an independent reporting segment")
	game.change_save(); game.load_save("original")
	verify(game.profile.bits==5432 and game.profile.highest_era==3 and game.arena.era==3 and find_button(game,"Continue boss encounter")!=null,"the original upgraded save and its Resume remain available alongside fresh saves")
	var q := InputEventKey.new(); q.physical_keycode=KEY_Q
	verify(InputMap.event_is_action(q,"fire") and not InputMap.event_is_action(space,"fire") and game.audio.volume==0,"loading original settings resets and restores the correct action map and sound")
	game.resume_run(); game.arena._physics_process(0.02)
	verify(game.run.wave==20 and game.run.health==173 and game.run.rail==2 and game.arena.player_x==112 and game.run.score==1200 and game.arena.boss_actor().kind==9,"original Resume preserves wave, Hull, rail, entry, score and pending boss")
	game.practice_boss=11; game.practice_wave=100; game.start_practice(); game.arena._physics_process(0.02)
	game.change_save()
	var reloaded: Profile=store.load_slot("original")
	verify(game.state=="save_select" and not game.run.practice and int(reloaded.checkpoint.wave)==20 and int(reloaded.checkpoint.rail)==2,"switching from practice cannot save its boss or strength into the real checkpoint")
	# A failed current-profile save must be resolved before switching.
	game.load_save("1"); var correct_path: String=game.profile.path; game.profile.path=folder.path_join("missing/profile.json"); game.change_save()
	verify(game.state=="save_error" and game.active_save=="1" and paused,"failed Change save retains the active profile at Retry save")
	game.profile.path=correct_path; find_button(game,"Retry save").pressed.emit()
	verify(game.state=="save_select" and game.active_save.is_empty() and not paused,"successful retry switches once to the save selector")
	# Cancel is the first focused action, and Back never deletes anything.
	game.show_delete_confirmation("1"); await process_frame; await process_frame
	verify(root.gui_get_focus_owner()==find_button(game,"Cancel"),"deletion confirmation defaults to Cancel")
	await press_pad(JOY_BUTTON_B)
	verify(game.state=="save_select" and store.exists("1"),"gamepad Back cancels deletion")
	game.show_delete_confirmation("1"); await process_frame; await process_frame; await press_key(KEY_ENTER)
	verify(game.state=="save_select" and store.exists("1"),"keyboard Confirm on default Cancel leaves the save intact")
	# Detect a changed save rather than deleting a replacement behind a stale dialog.
	game.show_delete_confirmation("2"); var other: Profile=store.load_slot("2"); other.bits=200; other.save(); game.confirm_save_deletion()
	verify(store.exists("2") and game.notice.contains("changed"),"a stale deletion dialog cannot delete a changed profile")
	var before_other: PackedByteArray=FileAccess.get_file_as_bytes(store.path("2"))
	game.show_delete_confirmation("1"); await process_frame; await process_frame
	await press_pad(JOY_BUTTON_DPAD_DOWN); await press_pad(JOY_BUTTON_A)
	verify(game.state=="save_select" and not store.exists("1") and FileAccess.get_file_as_bytes(store.path("2"))==before_other,"explicit gamepad deletion removes only the chosen slot")
	verify(not DirAccess.dir_exists_absolute(store.path("1").get_base_dir()) and store.load_slot("1")==null,"primary, backup, reports and temporary files cannot resurrect a deleted slot")
	var archived: bool=false
	for name: String in DirAccess.get_directories_at(store.directory.path_join("deleted")):
		if name.begins_with("slot-1-"):
			var path: String=store.directory.path_join("deleted").path_join(name)
			archived=FileAccess.file_exists(path.path_join("profile-v1.json")) and DirAccess.dir_exists_absolute(path.path_join("playtests"))
	verify(archived,"deleted slot retains a local recovery directory including its playtest reports")
	game.create_save()
	verify(game.active_save=="1" and game.profile.bits==0 and game.profile.highest_era==0 and not FileAccess.file_exists(game.profile.path+".bak"),"reusing the empty slot creates a new base profile without old backups")
	game.change_save(); verify(store.create_slot()=="3","the third fresh slot can be created independently")
	var full: Array[Dictionary]=store.entries(); var saved_one: PackedByteArray=FileAccess.get_file_as_bytes(store.path("1"))
	verify(full.size()==4 and store.create_slot().is_empty() and store.error.contains("occupied") and FileAccess.get_file_as_bytes(store.path("1"))==saved_one,"full capacity never overwrites a save, including the original")
	# Corrupt-primary backup recovery stays local to the selected slot.
	other=store.load_slot("2"); other.save(); var good: PackedByteArray=FileAccess.get_file_as_bytes(other.path+".bak"); write_text(other.path,"{broken")
	game.load_save("2")
	verify(not game.profile.load_blocked and game.profile.bits==200 and FileAccess.get_file_as_bytes(other.path+".bak")==good and FileAccess.get_file_as_string(other.path)=="{broken","slot backup recovery is read-only until the next real save")
	game.change_save()
	verify(FileAccess.get_file_as_string(other.path)!="{broken","the existing recovery save path repairs only the selected slot")
	var third: Profile=store.load_slot("3"); third.save(); third.save(); var future: Dictionary=third.data(); future.version=2
	write_text(third.path,JSON.stringify(future)); var future_bytes: PackedByteArray=FileAccess.get_file_as_bytes(third.path)
	game.load_save("3")
	verify(game.state=="profile_recovery" and game.profile.load_blocked and find_button(game,"Choose another pilot")!=null,"unsupported saves expose recovery and permit choosing another profile")
	find_button(game,"Choose another pilot").pressed.emit()
	verify(game.state=="save_select" and FileAccess.get_file_as_bytes(third.path)==future_bytes,"leaving an unsupported save performs no downgrade or write")
	game.load_save("3"); future.version=1; future.bits=40; future.levels=[1,0,0]; write_text(third.path,JSON.stringify(future)); game.retry_profile_load()
	verify(game.state=="title" and game.profile.bits==40 and int(game.reports.baseline.levels[0])==1,"Retry load refreshes the actual selected profile and report baseline")
	game.change_save()
	# Incomplete slots and write failures stay visible/recoverable, not fresh loads.
	var failure_store := SaveSlots.new(); failure_store.legacy_path=store.legacy_path; failure_store.directory=folder.path_join("blocked")
	write_text(failure_store.directory,"storage blocker"); var legacy_before: PackedByteArray=FileAccess.get_file_as_bytes(store.legacy_path)
	verify(failure_store.create_slot().is_empty() and not failure_store.error.is_empty() and FileAccess.get_file_as_bytes(store.legacy_path)==legacy_before,"creation failure cannot replace existing progress")
	verify(not failure_store.delete_slot("original") and failure_store.exists("original") and FileAccess.get_file_as_bytes(store.legacy_path)==legacy_before,"failed original-save deletion preserves its availability and bytes")
	# Use a separate store to inject an archive destination failure without disturbing its archive.
	var blocked := SaveSlots.new(); blocked.directory=folder.path_join("delete-failure"); blocked.legacy_path=folder.path_join("no-original.json")
	verify(blocked.create_slot()=="1","create a separate delete-failure fixture")
	write_text(blocked.directory.path_join("deleted"),"block archive")
	var blocked_bytes: PackedByteArray=FileAccess.get_file_as_bytes(blocked.path("1"))
	verify(not blocked.delete_slot("1") and blocked.exists("1") and FileAccess.get_file_as_bytes(blocked.path("1"))==blocked_bytes,"archive failure cannot partially delete a save")
	var incomplete := SaveSlots.new(); incomplete.directory=folder.path_join("incomplete"); incomplete.legacy_path=folder.path_join("no-original.json")
	DirAccess.make_dir_recursive_absolute(incomplete.path("1").get_base_dir())
	verify(incomplete.entries().size()==1 and incomplete.load_slot("1").load_blocked,"an incomplete directory is a recovery entry rather than an empty playable profile")
	# Original deletion is logical and atomic: copied recovery files then a marker;
	# loose legacy files cannot become selectable again through their backup.
	game.show_delete_confirmation("original"); game.confirm_save_deletion()
	verify(not store.exists("original") and store.load_slot("original")==null and FileAccess.get_file_as_bytes(store.legacy_path)==legacy_before,"confirmed original deletion hides it while preserving original bytes")
	var marker: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(store.directory.path_join("original-deleted.json")))
	verify(FileAccess.get_file_as_bytes(str(marker.archive).path_join("profile-v1.json"))==legacy_before and FileAccess.get_file_as_string(str(marker.archive).path_join("profile-v1.json.rejected-fixture"))=="rejected save bytes","original recovery copy includes primary, backups and rejected-save evidence")
	var restarted := SaveSlots.new(); restarted.directory=store.directory; restarted.legacy_path=store.legacy_path
	verify(not restarted.exists("original") and restarted.entries().size()==3,"fresh store discovery cannot resurrect the deleted original or its backup")
	game.show_save_select(); await process_frame; await process_frame
	verify(game.menu_box.get_minimum_size().x<=600 and root.gui_get_focus_owner() is Button,"save-selector labels and focus fit the existing keyboard/controller menu")
	# Actual Quit at pilot selection must not write the neutral profile over legacy data.
	game.show_save_select()
	game.quit_game()
	verify(FileAccess.get_file_as_bytes(store.legacy_path)==legacy_before and game.active_save.is_empty(),"quitting without a selected save writes no progression")
	game.free(); await create_timer(0.5).timeout
	var report: String="%d save-slot checks; %d failures\nFresh/base starts, original discovery, input and settings isolation, reports, checkpoint/practice preservation, confirmation, stale deletion, archives, capacity, recovery and storage failures.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
