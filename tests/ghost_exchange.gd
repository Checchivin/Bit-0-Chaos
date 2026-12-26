extends SceneTree

const PracticeRecords := preload("res://scripts/core/practice_records.gd")
const Library := preload("res://scripts/core/shared_ghosts.gd")
const RushBoard := preload("res://scripts/ui/rush_board.gd")
var checks := 0
var failures := 0
var game: Control

func _initialize() -> void:
	call_deferred("test")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: "+message)

func clear_rush(seconds: int) -> void:
	for boss in range(4):
		game.run.practice_seconds=seconds*(boss+1)
		game.run.recording.capture(game.run.practice_seconds,200+boss)
		game.finish_practice(true)

func test() -> void:
	var folder := "res://builds/exchange-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",ProjectSettings.globalize_path(folder))
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.arena.set_physics_process(false)
	game.show_name_entry()
	game.pilot_entry.choose("DONE")
	check(game.state=="pilot_name" and not game.saves.exists("1"),"Empty name cannot create a pilot")
	game.pilot_entry.choose("BACK")
	check(game.state=="save_select" and not game.saves.exists("1"),"Cancel uses no slot")
	game.show_name_entry()
	for c in "ABCDEFGH1": game.pilot_entry.choose(c)
	check(game.pilot_entry.value=="ABCDEFGH","Eight character limit")
	game.pilot_entry.choose("DEL")
	game.pilot_entry.choose("9")
	game.pilot_entry.choose("DONE")
	var sender: SaveSlots=game.saves
	var identity := sender.pilot_identity("1")
	var pilot := FileAccess.get_file_as_bytes(sender.path("1"))
	check(sender.title("1")=="ABCDEFG9","Arcade entry saves letters and digits")
	game.show_practice_menu()
	game.select_boss_rush()
	game.start_practice()
	var seed_id: int=game.run.seed_value
	clear_rush(12)
	var record := FileAccess.get_file_as_bytes(sender.path("1")+SaveSlots.RUSH_SUFFIX)
	game.show_manage_pilot("1")
	game.show_name_entry("1")
	game.pilot_entry.choose("A")
	game.pilot_entry.choose("BACK")
	check(sender.title("1")=="ABCDEFG9","Cancelled rename preserves name")
	game.show_name_entry("1")
	for c in "ACE": game.pilot_entry.choose(c)
	game.pilot_entry.choose("DONE")
	check(sender.title("1")=="ACE" and sender.pilot_identity("1")==identity,"Rename keeps identity")
	check(not sender.rename_pilot("1","../BAD") and not sender.rename_pilot("1",""),"Reject invalid names")
	game.load_save("1")
	game.show_practice_menu()
	game.select_boss_rush()
	game.open_rush_board()
	game.open_exchange()
	check(game.exchange.best.get("pilot")=="ACE","Existing record adopts new name")
	var file := ProjectSettings.globalize_path(folder.path_join("transfer.bocghost"))
	game.pick_ghost_file(true)
	check(game.ghost_dialog.current_file.ends_with(".bocghost"),"Save picker defaults to portable extension")
	game.ghost_dialog.file_selected.emit(file)
	await process_frame
	var exported: Variant=Library.read_data(file,Library.MAX_FILE)
	check(exported is Dictionary and exported.size()==9 and exported.ghost.size()==4 and exported.time==4800,"One portable replay")
	check(FileAccess.get_file_as_bytes(sender.path("1"))==pilot and FileAccess.get_file_as_bytes(sender.path("1")+SaveSlots.RUSH_SUFFIX)==record,"Rename and export preserve sender files")
	if not exported is Dictionary:
		quit(1)
		return

	# A new installation has no access to the source pilot or leaderboard.
	var receiver := SaveSlots.new()
	receiver.directory=folder.path_join("other/saves")
	receiver.legacy_path=folder.path_join("other/legacy.json")
	game.saves=receiver
	game.load_save(receiver.create_slot({},"JET"))
	var normal := FileAccess.get_file_as_bytes(receiver.path("1"))
	game.practice_rail=2
	game.show_practice_menu()
	game.select_boss_rush()
	game.open_rush_board()
	game.open_exchange()
	check(game.exchange.best.is_empty(),"No PB needed to receive ghosts")
	game.pick_ghost_file(false)
	game.ghost_dialog.canceled.emit()
	await process_frame
	check(game.ghost_dialog==null and game.exchange.selected().is_empty(),"Cancel picker")
	game.pick_ghost_file(false)
	game.ghost_dialog.file_selected.emit(file)
	await process_frame
	var library: Library=game.exchange.library
	check(library.entries.size()==1 and game.exchange.selected().pilot=="ACE","Import by file picker")
	check(library.import_file(file)==0 and library.entries.size()==1,"Duplicate selects existing ghost")
	check(not FileAccess.file_exists(receiver.path("1")+SaveSlots.RUSH_SUFFIX),"Import cannot place a score")
	var bad := folder.path_join("bad.bocghost")
	for pair in [["format",{}],["pilot","../BAD"],["version",2],["wave",9],["era",20],["rail",-1],["splits",[1,2,1,4800]],["ghost",{}]]:
		var data: Dictionary=exported.duplicate(true)
		data[pair[0]]=pair[1]
		receiver.write_preference(bad,data)
		check(library.import_file(bad)<0,"Reject bad "+pair[0])
	for trace in ["!!?!","AAAA","AAYAAQ=="]:
		var data: Dictionary=exported.duplicate(true)
		data.ghost.path=trace
		receiver.write_preference(bad,data)
		check(library.import_file(bad)<0,"Reject damaged movement")
	var oversized := FileAccess.open(bad,FileAccess.WRITE)
	oversized.store_string(" ".repeat(Library.MAX_FILE+1))
	oversized.close()
	check(library.import_file(bad)<0 and library.entries.size()==1,"Bound file size and preserve good imports")
	var locked: Dictionary=exported.duplicate(true)
	locked.era=4
	locked.wave=20
	receiver.write_preference(bad,locked)
	game.exchange.file_chosen(bad,false)
	game.show_exchange("race")
	game.race_friend()
	check(game.state=="ghost_exchange" and game.profile.highest_era==0,"Locked ghost cannot bypass unlock")
	game.close_exchange()
	game.open_exchange()
	check(library.entries.size()==2 and game.exchange.selected().era==0,"Reload selects matching era and strength")
	game.cycle_friend(-1)
	check(game.exchange.selected().era==4,"Previous ghost wraps")
	game.confirm_remove_ghost()
	game.close_exchange()
	check(library.entries.size()==2 and not game.exchange.confirming,"Cancel removal")
	game.confirm_remove_ghost()
	game.remove_friend()
	check(library.entries.size()==1 and FileAccess.file_exists(bad),"Remove only library copy")
	game.race_friend()
	check(game.state=="combat" and game.run.rival_name()=="ACE" and game.run.seed_value==seed_id,"Race imported opponent")
	check(game.run.rail==2 and game.run.rush_targets==[1200,2400,3600,4800] and game.run.ghost.position_at(48)==203,"Keep own rail with imported splits and motion")
	clear_rush(10)
	check(game.rush_board.personal.targets(0,10)==[1000,2000,3000,4000],"New PB belongs to recipient")
	game.retry_rival()
	check(game.run.rival_name()=="ACE" and game.run.rush_targets[-1]==4800,"Rematch stays pinned after PB")
	game.finish_practice(false)
	check(FileAccess.get_file_as_bytes(receiver.path("1"))==normal,"Campaign untouched by imported race")
	check(FileAccess.get_file_as_bytes(sender.path("1")+SaveSlots.RUSH_SUFFIX)==record,"Sender leaderboard unchanged")
	await friends_board(receiver,exported,bad)
	receiver.write_preference(library.path,{"version":2})
	game.open_rush_board()
	check(game.rush_board.friends and game.rush_board.rows.is_empty() and game.rush_board.race_buttons.is_empty(),"Incompatible library clears all friend actions")
	check(library.blocked and library.import_file(file)<0 and Library.read_data(library.path,128).version==2,"Preserve incompatible library")
	practice_storage(receiver)
	series_storage(folder)
	await race_practice_bests()
	await share_practice(folder,file)
	game.audio.reset()
	await create_timer(0.5).timeout
	game.free()
	print("%d ghost exchange checks; %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)

func press(code: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index=code
		event.pressed=down
		Input.parse_input_event(event)
		await process_frame
		await process_frame

func move_pointer(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=position
	motion.relative=position-root.get_mouse_position()
	Input.parse_input_event(motion)
	await process_frame
	await process_frame

func click_row(item: Button) -> void:
	var pos := item.get_global_rect().get_center()
	await move_pointer(pos)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=pos
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		Input.parse_input_event(event)
		await process_frame
	await process_frame

func friends_board(slots: SaveSlots, sample: Dictionary, file: String) -> void:
	var board=game.rush_board
	game.open_rush_board()
	await process_frame
	check(board.friends and board.rows.size()==1 and board.rows[0].pilot=="ACE","Exchange results return to imported standings")
	game.close_rush_board()
	game.load_save(slots.create_slot({},"PIXEL"))
	var campaign := FileAccess.get_file_as_bytes(game.profile.path)
	game.show_practice_menu()
	game.practice_rail=3
	game.practice_era=0
	game.practice_wave=10
	game.select_boss_rush()
	game.open_rush_board()
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(board.mode==board.Mode.PRACTICE and board.rows.size()==4 and board.rows[0].time==0,"Practice PBs available before importing")
	await press(JOY_BUTTON_DPAD_LEFT)
	check(board.friends and board.rows.is_empty() and board.race_buttons.is_empty(),"Friends board wraps left and isolates pilot libraries")
	game.open_exchange()
	for i in range(9):
		var entry := sample.duplicate(true)
		entry.pilot=["JET","ARC","PIXEL","NOVA","JET","JET","ACE","SUN","MOON"][i]
		entry.era=1 if i==7 else 2 if i==8 else 0
		entry.wave=20 if i==6 else 10
		entry.time=[5000,4000,4500,4700,5000,5200,4300,3900,3800][i]
		entry.splits=[900+i,2000,3000,entry.time]
		var trace := RunState.Ghost.new()
		trace.begin(200+i,[1,2,3])
		if i==4:
			trace.capture(9.04,100)
			trace.capture(20.0,260)
			trace.capture(30.0,315)
		trace.capture(entry.time/100.0,200+i)
		entry.ghost=trace.encode(entry.time)
		slots.write_preference(file,entry)
		game.exchange.file_chosen(file,false)
	game.close_exchange()
	check(board.friends and board.rows.size()==6 and board.page_count()==2,"Returning from import refreshes matching rows")
	check(board.rows[0].pilot=="ARC" and board.rows[-1].time==5200 and board.rows[3].rank==4 and board.rows[4].rank==4 and board.rows[5].rank==6,"Fastest first with ranks shared across page boundaries")
	check(board.leaders.size()==2 and board.leaders[10].time==4000 and board.leaders[20].time==4300,"Footer shows fastest imports for this era only")
	check(board.race_buttons.size()==4 and board.personal.best(0,10)==0,"First page races need no personal best")
	game.change_board_filter("era",1)
	check(board.era==0 and board.rows.size()==6,"Locked era cannot be selected")
	game.profile.highest_era=1
	game.change_board_filter("era",1)
	check(board.rows.size()==1 and board.rows[0].pilot=="SUN","Unlocked era swaps standings")
	await process_frame
	board.personal.times["1/10"]=[{"rail":0,"time":3900}]
	board.race_buttons[7].grab_focus()
	var legacy: Dictionary=board.comparison
	check(legacy.best==3900 and legacy.legs[3].gap=="EVEN" and legacy.legs[3].pb_leg==0,"Finish-only PB can tie without inventing final leg time")
	check(legacy.legs[0].pb_split==0 and legacy.legs[1].gap.is_empty() and legacy.legs[2].ghost_split==3000,"Missing splits leave gaps blank and show ghost splits")
	game.change_board_filter("strength",1)
	check(board.comparison.is_empty(),"Changing strength clears the previous comparison")
	check(board.rows.is_empty() and board.race_buttons.is_empty(),"Empty category clears old targets")
	game.change_board_filter("era",-1)
	check(board.rows.size()==1 and board.rows[0].pilot=="ACE" and game.practice_wave==10,"Strength filters leave setup unchanged")
	await process_frame
	board.personal.times["0/20"]=[{"rail":1,"time":4401,"splits":[905,2000,3001,4401]},{"rail":2,"time":5000,"splits":[800,1800,2700,5000]}]
	board.race_buttons[6].grab_focus()
	var filtered: Dictionary=board.comparison
	check(filtered.pilot=="ACE" and filtered.time==4300 and filtered.best==4401,"Compare against the fastest finish for the board filters, independent of setup")
	check(filtered.legs[0].gap=="AHEAD  -00:00.01" and filtered.legs[1].gap=="EVEN" and filtered.legs[2].gap=="BEHIND +00:00.01","Compare cumulative splits from the PB run to the hundredth")
	check(filtered.legs[1].pb_leg==1095 and filtered.legs[1].ghost_leg==1094 and filtered.legs[3].gap=="BEHIND +00:01.01","Individual legs are distinct from cumulative gaps")
	board.personal.read(game.profile.path)
	game.change_board_filter("strength",-1)
	game.change_board_filter("board",1)
	game.change_board_filter("board",1)
	check(not board.friends and not board.local and board.rows.is_empty(),"Friends never appear in personal standings")
	game.change_board_filter("board",1)
	check(board.local and board.rows.size()==1 and board.rows[0].pilot=="JET","Local standings keep real pilots only")
	await process_frame
	await press(JOY_BUTTON_A)
	check(board.local_practice and board.rows.is_empty() and board.race_buttons.is_empty(),"Local practice skips pilots with only full rush records")
	await press(JOY_BUTTON_A)
	check(board.practice_friends and board.rows.is_empty() and board.race_buttons.is_empty(),"Imported full rushes never populate practice standings")
	await press(JOY_BUTTON_A)
	check(board.mode==board.Mode.RACE_ALL and board.rows.is_empty(),"Imported full rushes never populate Race All PBs")
	await press(JOY_BUTTON_A)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(board.friends and root.gui_get_focus_owner()==board.race_buttons[1],"Controller selects fastest friend")
	check(board.comparison.pilot=="ARC" and board.comparison.best==0 and board.comparison.legs[3].gap.is_empty(),"No personal best still shows the selected friend without a false gap")
	check(board.comparison.legs[0].ghost_leg==901 and board.comparison.legs[3].ghost_leg==1000,"All four ghost legs are available before a first clear")
	await move_pointer(board.race_buttons[0].get_global_rect().get_center())
	check(board.comparison.pilot=="JET" and board.comparison.legs[0].ghost_split==900 and root.gui_get_focus_owner()==board.race_buttons[0],"Hover previews the exact recording that confirm would race")
	await move_pointer(Vector2(20,30))
	check(board.comparison.is_empty() and game.state=="rush_board","Leaving a hovered row restores the five-strength summary")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(board.page==1 and board.race_buttons.keys()==[4,5] and root.gui_get_focus_owner()==board.race_buttons[4],"Page navigation reaches second tied recording")
	check(board.comparison.pilot=="JET" and board.comparison.legs[0].ghost_split==904,"Pages compare the correct same-name same-time recording")
	check(not game.menu_scroll.get_v_scroll_bar().visible,"Paged controls fit the arcade layout")
	check(not FileAccess.file_exists(game.profile.path+SaveSlots.RUSH_SUFFIX) and not game.run.practice,"Preview leaves records and run untouched")
	var before := FileAccess.get_file_as_bytes(board.library.path)
	await train_legs()
	var practice_file: String=game.profile.path+SaveSlots.PRACTICE_SUFFIX
	var saved_times := FileAccess.get_file_as_bytes(practice_file)
	check(not saved_times.is_empty(),"Practice times survive reloading the board")
	check(not FileAccess.file_exists(game.profile.path+SaveSlots.RUSH_SUFFIX) and campaign==FileAccess.get_file_as_bytes(game.profile.path) and before==FileAccess.get_file_as_bytes(board.library.path),"Single boss wins never write to rush times, campaign or imported ghosts")
	await press(JOY_BUTTON_A)
	check(board.comparison.is_empty() and game.run.split_gap(-1).is_empty(),"Launch clears the preview before the first encounter")
	check(game.state=="combat" and game.run.seed_value==204 and game.run.rival_name()=="JET" and game.run.rail==3,"Choose exact same-name same-time opponent on own rail")
	check(game.run.rush_targets==[904,2000,3000,5000] and game.run.ghost.position_at(50)==204,"Use selected movement and splits")
	clear_rush(10)
	game.open_rush_board()
	await process_frame
	check(board.page==1 and root.gui_get_focus_owner()==board.race_buttons[4] and board.personal.best(0,10)==4000,"Return to the raced row after a new personal best")
	check(saved_times==FileAccess.get_file_as_bytes(practice_file),"Full rush clear cannot change practice bests")
	check(board.comparison.best==4000 and board.comparison.legs[0].gap=="BEHIND +00:00.96" and board.comparison.legs[3].gap=="AHEAD  -00:10.00","Returning to a friend compares the new PB and its own splits")
	check(before==FileAccess.get_file_as_bytes(board.library.path) and campaign==FileAccess.get_file_as_bytes(game.profile.path),"Direct race leaves imports and campaign alone")
	var external := Library.new()
	external.open(slots,game.profile.path)
	check(external.remove(4),"Remove a displayed import outside the board")
	board.train_buttons[4].pressed.emit()
	board.leg_buttons[3].pressed.emit()
	check(game.state=="rush_board" and board.rows.size()==5 and not board.message.is_empty(),"Removed ghost never silently launches a replacement")
	game.change_board_filter("page",1)
	game.open_exchange()
	game.exchange.index=4
	game.confirm_remove_ghost()
	game.remove_friend()
	game.close_exchange()
	check(board.page==0 and board.page_count()==1 and board.rows.size()==4,"Removing the last ghost on a page restores the previous page")
	game.change_board_filter("board",1)
	check(board.mode==board.Mode.PRACTICE and board.rows[0].time==903 and board.rows[0].rush_leg==1000,"Practice times survive ghost removal and stay distinct from rush legs")
	game.change_board_filter("strength",1)
	check(board.rows[0].time==0 and board.rows[0].rush_leg==0,"Other strength starts empty")
	game.change_board_filter("strength",-1)
	game.change_board_filter("era",1)
	check(board.rows[0].time==0 and board.rows[3].time==0,"Other era starts empty")
	game.close_rush_board()
	check(game.state=="practice_result" and game.run.seed_value==204,"Back retains results and opponent")

func train_legs() -> void:
	var board=game.rush_board
	await press(JOY_BUTTON_X)
	check(board.training_id==4 and board.leg_buttons.size()==4 and root.gui_get_focus_owner()==board.leg_buttons[0],"Train pins the highlighted recording to the split table")
	await press(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner()==board.leg_buttons[3],"Boss selection wraps within the four splits")
	await press(JOY_BUTTON_B)
	check(board.leg_buttons.is_empty() and root.gui_get_focus_owner()==board.race_buttons[4],"Back returns to the same friend without launching")
	await press(JOY_BUTTON_X)
	var targets := [904,1096,1000,2000]
	var starts := [192,100,260,315]
	for i in range(4):
		if i>0: await press(JOY_BUTTON_DPAD_DOWN)
		await press(JOY_BUTTON_A)
		var run: RunState=game.run
		check(game.state=="combat" and run.practice_leg==i and run.practice_boss==Rules.RUSH_ORDER[i] and game.arena.plan[0].kind==run.practice_boss,"Start selected boss %d"%i)
		check(run.rail==3 and run.wave==10 and run.practice_era==0 and run.seed_value==204 and run.rival_name()=="JET","Keep rail, filters and exact tied recording")
		check(run.rush_index==-1 and run.recording!=null and run.recording!=run.ghost and run.rush_targets==[targets[i]] and run.practice_seconds==0,"Standalone recording, clock and target")
		check(run.ghost.position_at(0)==starts[i] and game.arena.player_x==starts[i],"Player and ghost start at the prior split position")
		check(game.hud.pace.visible and game.hud.pace_value==RunState.format_rush_time(targets[i]) and game.hud.rush_time=="00:00.00","HUD compares the leg from zero")
		check(game.arena.plan[0].delay==(Arena.RUSH_INTRO if i>0 else 0.0),"Match original boss handoff")
		game.arena._physics_process(1.0/60)
		check(game.arena.spawn_index==int(i==0),"Only the first boss spawns immediately")
		if i==1:
			game.pause_game()
			await process_frame
			check(game.state=="pause" and is_equal_approx(run.practice_seconds,1.0/60),"Pause freezes leg time")
			game.unpause()
		run.practice_seconds=targets[i]*0.01+0.10
		game.update_hud()
		check(run.ghost_finished() and game.hud.past_target and game.hud.pace_value=="+00:00.10","Ghost stops at this boss, player can keep going")
		run.practice_seconds=(targets[i]+i-1)*0.01
		run.recording.cues=RunState.Ghost.PULSE | RunState.Ghost.SHOT
		run.recording.capture(2.0,123+i)
		run.recording.capture(run.practice_seconds,140+i)
		game.encounter_cleared()
		await process_frame
		check(game.state=="practice_result" and game.practice_won and run.rush_splits.is_empty(),"A single clear goes directly to practice results")
		check(game.result_labels[2]==["AHEAD","EVEN","BEHIND","BEHIND"][i] and game.result_values[1]==RunState.format_rush_time(targets[i]),"Compare leg finish to the hundredth")
		check(game.result_note.begins_with("New practice PB") and board.practice.best(0,10,run.practice_boss)==targets[i]+i-1,"First clear counts even when the ghost finishes ahead")
		var saved: RunState.Ghost=board.practice.replay(0,10,run.practice_boss)
		check(saved!=null and saved.position_at(0)==starts[i] and saved.position_at(2.0)==123+i and saved.recent_cues(2.0)==(RunState.Ghost.PULSE | RunState.Ghost.SHOT),"Record the player from the split start, including fire and Pulse")
		if i==2:
			await press(JOY_BUTTON_A)
			check(game.hud.reward=="PB 00:10.01" and game.hud.split_gap=="00:10.00","HUD keeps personal best separate from the ghost target")
			check(game.run.practice_leg==2 and game.run.ghost==run.ghost and game.run.practice_seconds==0 and game.arena.pulse_timer==0 and game.run.health==Rules.max_health(game.profile.levels),"Retry resets hull, pulse and timer on the pinned segment")
			game.finish_practice(false)
			await process_frame
			check(game.result_values[2]=="---" and game.result_labels[0]=="SURVIVED","A death cannot beat the ghost")
			check(game.result_note.contains("00:10.01") and board.practice.best(0,10,10)==1001,"Death leaves practice record alone")
		if i==3:
			await press(JOY_BUTTON_DPAD_DOWN)
			await press(JOY_BUTTON_DPAD_DOWN)
			await press(JOY_BUTTON_A)
			check(board.mode==board.Mode.PRACTICE and board.rows.size()==4 and board.rows[3].time==2002,"Results open practice bests at current filters")
			check(root.gui_get_focus_owner()==board.race_buttons[3],"Results select the just-recorded ghost")
			await press(JOY_BUTTON_B)
			check(game.state=="practice_result" and root.gui_get_focus_owner().text=="Practice PBs","Back restores focus to practice bests")
			await press(JOY_BUTTON_DPAD_UP)
			await press(JOY_BUTTON_DPAD_UP)
		await press(JOY_BUTTON_DPAD_DOWN)
		await press(JOY_BUTTON_A)
		check(board.comparison.legs[i].practice_best==targets[i]+i-1,"Comparison loads practice time for the right boss")
		check(game.state=="rush_board" and board.page==1 and board.training_id==4 and root.gui_get_focus_owner()==board.leg_buttons[i],"Choose another split restores boss, page and opponent")
	await press(JOY_BUTTON_B)
	var trace := RunState.Ghost.new()
	trace.begin(1,[0,0,0])
	trace.cues=RunState.Ghost.PULSE
	trace.capture(1.0/60,80)
	trace.cues=RunState.Ghost.SHOT
	trace.capture(2.0/60,83)
	trace.seek_split(2)
	check(trace.position_at(0)==80 and trace.recent_cues(0)==0 and trace.recent_cues(1.0/60)==RunState.Ghost.SHOT,"Seek rounded ticks and exclude previous boss cues")
	var clock := RunState.new()
	clock.practice_leg=3
	clock.ghost=trace
	trace.seek_split(5688)
	clock.practice_seconds=785.0/60
	check(clock.rush_centiseconds()==6997-5688,"Identical ticks tie when a leg spans two rounded cumulative splits")

func race_practice_bests() -> void:
	var board=game.rush_board
	var path: String=game.profile.path
	var campaign := FileAccess.get_file_as_bytes(path)
	var rush := FileAccess.get_file_as_bytes(path+SaveSlots.RUSH_SUFFIX)
	var imports := FileAccess.get_file_as_bytes(path+SaveSlots.FRIENDS_SUFFIX)
	game.change_board_filter("board",1)
	await process_frame
	check(board.mode==board.Mode.PRACTICE and board.race_buttons.size()==4,"All four player ghosts remain after removing the friend")
	game.change_board_filter("strength",1)
	check(board.race_buttons.is_empty(),"No ghost actions at another strength")
	game.change_board_filter("strength",-1)
	game.change_board_filter("era",1)
	check(board.race_buttons.is_empty(),"No ghost actions in another era")
	game.change_board_filter("era",-1)
	game.focus_menu("board")
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==board.race_buttons[1] and game.title_art.hint.contains("BOSS"),"Pad selects second boss")
	game.practice_rail=1
	await press(JOY_BUTTON_A)
	var run: RunState=game.run
	check(game.state=="combat" and run.practice_leg==1 and run.rush_index==-1 and run.practice_boss==9 and run.rail==1,"Launch the selected practice PB with the current starting rail")
	check(run.ghost_tag()=="PB" and run.seed_value==204 and run.rush_targets==[1096] and run.practice_best==1096 and game.hud.split_line=="PB LEG 02","Use practice seed, HUD and single PB target")
	check(run.ghost.start_tick==0 and run.ghost.clock_phase==2 and run.ghost.position_at(2.0)==124 and game.arena.player_x==100 and run.ghost.levels==[0,0,0],"Replay player ship from frame zero and retain the split clock")
	var prior := FileAccess.get_file_as_bytes(path+SaveSlots.PRACTICE_SUFFIX)
	game.finish_practice(false)
	await process_frame
	check(game.result_labels[1]=="PB" and prior==FileAccess.get_file_as_bytes(path+SaveSlots.PRACTICE_SUFFIX),"Death preserves PB replay")
	await press(JOY_BUTTON_A)
	for seconds: float in [11.0,10.0]:
		run=game.run
		run.practice_seconds=seconds
		run.recording.capture(seconds,236)
		game.encounter_cleared()
		await process_frame
		check(game.state=="practice_result" and game.result_values[1]=="00:10.96","Result remains pinned to raced PB")
		if seconds>10:
			check(prior==FileAccess.get_file_as_bytes(path+SaveSlots.PRACTICE_SUFFIX),"Slower clear never overwrites ghost")
		await press(JOY_BUTTON_A)
	check(game.run.rush_targets==[1000] and game.run.ghost.position_at(10)==236 and game.run.ghost.clock_phase==2,"Retry races the new best with updated movement and original timing phase")
	game.finish_practice(false)
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(board.rows[1].time==1000 and board.rows[0].time==903 and board.rows[2].time==1001 and board.rows[3].time==2002,"Only selected boss changed")
	var edited: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+SaveSlots.PRACTICE_SUFFIX))
	edited.ghosts["0/10/9"].path="broken"
	game.saves.write_preference(path+SaveSlots.PRACTICE_SUFFIX,edited)
	board.race_buttons[1].pressed.emit()
	check(game.state=="rush_board" and not board.message.is_empty() and board.rows[1].time==1000 and not board.race_buttons.has(1) and board.race_buttons.size()==3,"Stale or corrupt ghost leaves other rows raceable and its time visible")
	check(campaign==FileAccess.get_file_as_bytes(path) and rush==FileAccess.get_file_as_bytes(path+SaveSlots.RUSH_SUFFIX) and imports==FileAccess.get_file_as_bytes(path+SaveSlots.FRIENDS_SUFFIX),"Practice PB races leave campaign, rush and friend library intact")

func share_practice(folder: String, rush_file: String) -> void:
	var exchange=game.exchange
	var board=game.rush_board
	var sender: SaveSlots=game.saves
	var source := sender.path("2")+SaveSlots.PRACTICE_SUFFIX
	var before := FileAccess.get_file_as_bytes(source)
	game.load_save("2")
	game.select_boss_rush()
	game.open_rush_board()
	game.change_board_filter("board",-1)
	game.open_exchange()
	await process_frame
	check(exchange.leg==0 and exchange.best.boss==8 and exchange.best.pilot=="PIXEL","Practice PB board opens the selected pilot's practice export")
	game.focus_menu("event")
	await process_frame
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(exchange.leg==1 and exchange.best.is_empty(),"Missing or damaged recording cannot be exported")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(exchange.leg==2 and exchange.best.time==1001 and exchange.best.ghost.seed==204,"Export the selected boss using leaderboard filters")
	var file := ProjectSettings.globalize_path(folder.path_join("practice.bocghost"))
	game.pick_ghost_file(true)
	check(game.ghost_dialog.current_file=="BOC-PIXEL-Scrap-Colossus-E1-W10.bocghost","Default filename identifies the pilot, boss, era and strength")
	game.ghost_dialog.file_selected.emit(file)
	await process_frame
	var data: Dictionary=Library.read_data(file,Library.MAX_FILE)
	check(data.size()==8 and data.ghost.size()==5 and data.format==Library.PRACTICE_FORMAT and not data.has("splits") and data.boss==10 and data.ghost.phase==0,"Only the selected practice replay and category cross the file boundary")
	check(before==FileAccess.get_file_as_bytes(source),"Export preserves personal practice records")
	var receiver := SaveSlots.new()
	receiver.directory=folder.path_join("third/saves")
	receiver.legacy_path=folder.path_join("third/legacy.json")
	game.saves=receiver
	game.load_save(receiver.create_slot({},"RAY"))
	var path := receiver.path("1")
	var campaign := FileAccess.get_file_as_bytes(path)
	var identity := receiver.fingerprint("1")
	game.practice_rail=1
	game.select_boss_rush()
	game.open_rush_board()
	game.open_exchange()
	game.pick_ghost_file(false)
	game.ghost_dialog.file_selected.emit(file)
	await process_frame
	check(exchange.leg==2 and exchange.selected().pilot=="PIXEL" and exchange.best.is_empty() and root.gui_get_focus_owner().text=="Race PIXEL","Import auto-selects the boss and race even with no receiver PB")
	check(exchange.file_chosen(file,false) and exchange.library.entries.size()==1 and exchange.message.contains("Already"),"Duplicate practice import selects the existing copy")
	check(not FileAccess.file_exists(path+SaveSlots.PRACTICE_SUFFIX) and board.library.entries.is_empty() and not FileAccess.file_exists(path+SaveSlots.FRIENDS_SUFFIX),"Import cannot award a PB or appear on the rush board")
	check(identity!=receiver.fingerprint("1"),"Practice imports invalidate stale deletion confirmations")
	var other := folder.path_join("other.bocghost")
	var practice_path := path+SaveSlots.PRACTICE_FRIENDS_SUFFIX
	var imported := FileAccess.get_file_as_bytes(practice_path)
	for pair in [["boss",7],["boss",9.5],["era",-1],["wave",80],["time",2000],["version",2],["pilot","bad/"],["splits",[1,2,3,1001]],["format",Library.FORMAT],["phase",3],["phase",null],["path","broken"]]:
		var bad := data.duplicate(true)
		if pair[0] in ["phase","path"]: bad.ghost[pair[0]]=pair[1]
		else: bad[pair[0]]=pair[1]
		receiver.write_preference(other,bad)
		check(not exchange.file_chosen(other,false) and exchange.selected().boss==10 and exchange.leg==2 and FileAccess.get_file_as_bytes(practice_path)==imported,"Invalid practice "+str(pair[0])+" preserves imports")
	check(exchange.file_chosen(rush_file,false) and exchange.leg==-1 and exchange.selected().pilot=="ACE","Rush files still select their separate library")
	var rush_imports := FileAccess.get_file_as_bytes(path+SaveSlots.FRIENDS_SUFFIX)
	var locked := data.duplicate(true)
	locked.era=3
	locked.wave=30
	locked.boss=11
	receiver.write_preference(other,locked)
	exchange.file_chosen(other,false)
	game.show_exchange("race")
	game.race_friend()
	check(game.state=="ghost_exchange" and exchange.leg==3 and game.profile.highest_era==0,"Locked practice imports cannot bypass progression")
	locked.boss=10
	receiver.write_preference(other,locked)
	exchange.file_chosen(other,false)
	game.close_exchange()
	game.open_exchange()
	exchange.select_event(2)
	check(exchange.friend_rows==[0,2] and exchange.selected().era==0,"Reload prioritizes matching era and strength among the selected boss's recordings")
	game.cycle_friend(1)
	check(exchange.selected().era==3 and exchange.selected().wave==30,"Cycle within one boss across strengths and eras")
	game.confirm_remove_ghost()
	game.remove_friend()
	check(exchange.selected().era==0 and exchange.library.entries[1].boss==11 and FileAccess.file_exists(other),"Remove only the selected practice recording through filtered indices")
	game.show_exchange("race")
	await process_frame
	check(not game.menu_scroll.get_v_scroll_bar().visible,"Practice exchange fits the arcade layout")
	await press(JOY_BUTTON_A)
	var run: RunState=game.run
	check(game.state=="combat" and run.practice_leg==2 and run.practice_boss==10 and run.rush_index==-1 and run.seed_value==204 and run.rush_targets==[1001],"Race just the exported boss, seed and time")
	check(run.rival_name()=="PIXEL" and run.rail==1 and run.ghost.position_at(0)==260 and run.ghost.position_at(2)==125 and run.ghost.recent_cues(2)==(RunState.Ghost.SHOT|RunState.Ghost.PULSE),"Preserve movement and cues on the receiving pilot's rail")
	run.practice_seconds=9.75
	run.recording.capture(9.75,81)
	game.encounter_cleared()
	await process_frame
	check(game.result_labels==["YOUR LEG","PIXEL","AHEAD"] and board.practice.best(0,10,10)==975,"Clear earns only the receiver's practice time")
	await press(JOY_BUTTON_A)
	check(game.run.ghost==run.ghost and game.run.practice_best==975 and game.run.practice_leg==2,"Rematch stays on the imported practice recording")
	game.finish_practice(false)
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(game.state=="ghost_exchange" and exchange.selected().pilot=="PIXEL" and exchange.best.pilot=="RAY" and exchange.best.time==975,"Return to the rival and offer the receiver's improved PB for sharing")
	var reply := folder.path_join("reply.bocghost")
	check(exchange.file_chosen(reply,true) and Library.read_data(reply,Library.MAX_FILE).pilot=="RAY","Receiver exports own practice improvement")
	await press(JOY_BUTTON_B)
	check(game.state=="practice_result" and root.gui_get_focus_owner().text=="Ghost exchange","Back restores exchange action")
	check(campaign==FileAccess.get_file_as_bytes(path) and before==FileAccess.get_file_as_bytes(source) and not FileAccess.file_exists(path+SaveSlots.RUSH_SUFFIX) and rush_imports==FileAccess.get_file_as_bytes(path+SaveSlots.FRIENDS_SUFFIX),"Race leaves sender, campaign, rush times and rush imports untouched")
	game.load_save(receiver.create_slot({},"TWO"))
	game.select_boss_rush()
	game.open_rush_board()
	game.open_exchange()
	check(exchange.practice_library.entries.is_empty(),"Practice imports stay with the receiving pilot")
	practice_comparisons()
	await practice_friends_board(receiver,data,other)

func practice_comparisons() -> void:
	var board := RushBoard.new()
	board.mode=RushBoard.Mode.PRACTICE_FRIENDS
	board.era=2
	board.wave=20
	for boss in Rules.RUSH_ORDER:
		board.practice.times[PracticeRecords.key(2,20,boss)]=1000
		board.practice.times[PracticeRecords.key(2,30,boss)]=500
	var selected := {"pilot":"JET","era":2,"wave":20,"boss":8,"time":1100}
	board.practice_library.entries.assign([
		selected,
		{"pilot":"JET","era":2,"wave":20,"boss":8,"time":850},
		{"pilot":"JET","era":2,"wave":20,"boss":9,"time":900},
		{"pilot":"JET","era":2,"wave":20,"boss":9,"time":1200},
		{"pilot":"JET","era":2,"wave":20,"boss":10,"time":1000},
		{"pilot":"JET","era":2,"wave":30,"boss":11,"time":700},
		{"pilot":"JET","era":1,"wave":20,"boss":11,"time":600},
		{"pilot":"JET2","era":2,"wave":20,"boss":11,"time":550}
	])
	board.compare_practice_friend(selected)
	var result := board.practice_comparison
	check(result.fights[0].rival==1100 and result.fights[0].gap=="AHEAD  -00:01.00","Selected recording wins over faster namesake")
	check(result.fights[1].rival==900 and result.fights[1].gap=="BEHIND +00:01.00","Fastest matching import wins for another boss")
	check(result.fights[2].gap=="EVEN" and result.fights[3]=={"best":1000,"rival":0,"gap":"","recording":{}},"Ignore other names, eras and strengths while keeping unmatched PBs")
	check(result.ahead==1 and result.even==1 and result.behind==1,"Tally only fights with both times")
	board.practice.times.clear()
	board.compare_practice_friend(selected)
	result=board.practice_comparison
	check(result.fights[0]=={"best":0,"rival":1100,"gap":"","recording":selected} and result.ahead+result.even+result.behind==0,"Missing PBs never count as wins or ties")

func practice_friends_board(slots: SaveSlots, sample: Dictionary, file: String) -> void:
	var board=game.rush_board
	var exchange=game.exchange
	var path: String=game.profile.path
	var campaign := FileAccess.get_file_as_bytes(path)
	game.close_exchange()
	game.change_board_filter("board",3)
	await process_frame
	check(board.practice_friends and board.rows.is_empty() and board.race_buttons.is_empty(),"New pilot's practice friends board starts empty")
	game.open_exchange()
	check(exchange.leg==0,"Practice friends opens the corresponding exchange event")
	for i in range(9):
		var entry := sample.duplicate(true)
		entry.pilot=["LUNA","ARC","JET","JET","ACE","SUN","MOON","RAY","JET"][i]
		entry.era=1 if i==6 else 0
		entry.wave=30 if i==5 else 10
		entry.boss=11 if i==7 else 10
		entry.time=[800,900,1000,1000,700,650,600,500,1000][i]
		var trace := RunState.Ghost.new()
		trace.begin(711+i,[i,1,2],90+i)
		trace.capture(entry.time*0.01,200+i)
		entry.ghost=trace.encode_practice(entry.time)
		slots.write_preference(file,entry)
		check(exchange.file_chosen(file,false),"Import practice recording %d"%i)
		if i==6:
			game.close_exchange()
			check(board.era==0 and board.boss_index==0 and board.race_buttons.is_empty(),"Locked import never changes board to locked era")
			game.open_exchange()
	game.close_exchange()
	await process_frame
	check(board.practice_friends and board.boss_index==2 and board.page==1 and root.gui_get_focus_owner()==board.race_buttons[8],"Returning from exchange finds the new recording on page two")
	check(board.practice_comparison.pilot=="JET" and board.practice_comparison.fights[2].rival==1000,"Show the newly imported pilot immediately")
	check(board.rows.size()==6 and board.page_count()==2 and board.rows[0].pilot=="ACE" and board.rows[3].rank==4 and board.rows[5].rank==4,"Independent boss standings preserve ties across pages")
	check(board.leaders=={10:6,11:1} and board.train_buttons.size()==2,"Only the current page has boss selectors and counts stay filtered")
	check(not game.menu_scroll.get_v_scroll_bar().visible and not FileAccess.file_exists(path+SaveSlots.PRACTICE_SUFFIX),"All filters fit and the receiver needs no personal best")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(board.page==0 and root.gui_get_focus_owner()==board.race_buttons[4],"Right wraps to fastest imported ghost")
	check(board.practice_comparison.pilot=="ACE" and board.practice_comparison.fights[2].rival==700,"Changing pages updates the comparison")
	await press(JOY_BUTTON_X)
	check(board.training_id==4 and board.comparison.is_empty() and root.gui_get_focus_owner()==board.leg_buttons[2],"Pulse selects the displayed practice boss without opening full rush splits")
	check(board.leg_buttons[0].disabled and board.leg_buttons[1].disabled and board.leg_buttons[3].disabled,"Only this friend's available ghosts are actionable")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==board.leg_buttons[2],"A single available boss keeps focus")
	await press(JOY_BUTTON_B)
	check(root.gui_get_focus_owner()==board.race_buttons[4] and board.training_id<0,"Back unpins to the original practice rival")
	await move_pointer(board.race_buttons[2].get_global_rect().get_center())
	check(root.gui_get_focus_owner()==board.race_buttons[2],"Pointer selects the exact tied ghost")
	check(board.practice_comparison.pilot=="JET","Mouse focus switches the comparison")
	await move_pointer(Vector2(5,4))
	check(root.gui_get_focus_owner().get_meta("action_id")=="boss","Leaving a practice friend returns to the boss selector")
	check(board.practice_comparison.is_empty(),"Filters restore the four import counts")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(board.selected_boss==11 and board.rows.size()==1 and board.rows[0].id==7 and board.page==0,"Boss selection isolates the other boss")
	game.change_board_filter("boss",-1)
	game.change_board_filter("strength",2)
	check(board.wave==30 and board.rows.size()==1 and board.rows[0].id==5,"Strength filters imported practice records")
	game.change_board_filter("strength",-2)
	game.change_board_filter("era",1)
	check(board.era==0,"Era selection is limited to unlocked categories")
	game.profile.highest_era=1
	game.change_board_filter("era",1)
	check(board.rows.size()==1 and board.rows[0].id==6,"Newly unlocked era exposes only its recording")
	game.change_board_filter("era",-1)
	game.practice_rail=2
	game.show_rush_board("boss")
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(board.page==1 and root.gui_get_focus_owner()==board.race_buttons[3],"Page left reaches the second equal-name equal-time ghost")
	var imported := FileAccess.get_file_as_bytes(board.practice_library.path)
	await press(JOY_BUTTON_A)
	var run: RunState=game.run
	check(game.state=="combat" and run.practice_leg==2 and run.rush_index==-1 and run.practice_boss==10 and run.rival_id=="practice_friend" and run.rival_name()=="JET","Confirm launches the selected single boss directly")
	check(run.ghost.levels==[3,1,2] and run.seed_value==714 and run.rush_targets==[1000] and game.arena.player_x==93 and run.rail==2,"Use precise rival movement and patterns on the current rail")
	run.practice_seconds=9.5
	run.recording.capture(9.5,271)
	game.encounter_cleared()
	await process_frame
	check(not game.menu_scroll.get_v_scroll_bar().visible and game.result_values[2]=="00:00.50" and board.practice.best(0,10,10)==950,"Result shows gap and saves own improvement")
	await press(JOY_BUTTON_A)
	check(game.run.ghost==run.ghost and game.run.practice_best==950,"Rematch retains the exact practice friend")
	game.finish_practice(false)
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(board.practice_friends and board.selected_boss==10 and board.page==1 and root.gui_get_focus_owner()==board.race_buttons[3],"Results restore boss, page and selected recording")
	check(board.practice_comparison.fights[2]=={"best":950,"rival":1000,"gap":"AHEAD  -00:00.50","recording":board.last_friend} and board.practice_comparison.ahead==1,"Returning compares the improved PB against the same ghost")
	check(imported==FileAccess.get_file_as_bytes(board.practice_library.path) and campaign==FileAccess.get_file_as_bytes(path) and not FileAccess.file_exists(path+SaveSlots.RUSH_SUFFIX) and not FileAccess.file_exists(path+SaveSlots.FRIENDS_SUFFIX),"Races preserve imports, full rushes and campaign")
	var external := Library.new(true)
	external.open(slots,path)
	check(external.remove(3),"Remove the selected recording while the board is open")
	board.race_buttons[3].pressed.emit()
	check(game.state=="rush_board" and board.rows.size()==5 and not board.message.is_empty(),"Removed import cannot launch a same-name replacement")
	check(board.practice_comparison.is_empty(),"Removing the selected recording clears its comparison")
	game.change_board_filter("page",1)
	game.open_exchange()
	check(exchange.leg==2,"Ghost exchange follows board boss")
	exchange.index=exchange.friend_rows.size()-1
	game.confirm_remove_ghost()
	game.remove_friend()
	game.close_exchange()
	check(board.page==0 and board.page_count()==1 and board.rows.size()==4,"Removing the last row on a page clamps navigation")
	await press(JOY_BUTTON_B)
	check(game.state=="practice_result" and root.gui_get_focus_owner().text=="Practice friends","Back restores practice friends action")
	game.open_rush_board()
	check(board.practice_friends and not board.message.is_empty(),"Results handle a missing recording without selecting a replacement")
	await race_comparison(slots,sample)
	slots.write_preference(board.practice_library.path,{"version":2})
	game.change_board_filter("board",1)
	check(board.mode==board.Mode.RACE_ALL and board.rows.size()==1 and board.rows[0].pilot=="NOVA","Race All PBs survive missing and incompatible imports")
	game.change_board_filter("board",1)
	check(board.friends and board.rows.is_empty(),"Practice imports stay off the friends rush board")
	game.change_board_filter("board",-2)
	check(board.practice_library.blocked and board.rows.is_empty() and board.race_buttons.is_empty(),"Unavailable practice library clears all race actions")

func race_comparison(slots: SaveSlots, sample: Dictionary) -> void:
	var board=game.rush_board
	var path: String=game.profile.path
	var campaign := FileAccess.get_file_as_bytes(path)
	var bests := FileAccess.get_file_as_bytes(path+SaveSlots.PRACTICE_SUFFIX)
	var times := [850,900,950,1000,900,1200]
	var ids: Array[int]=[]
	for i in range(times.size()):
		var entry := sample.duplicate(true)
		entry.pilot="NOVA"
		entry.era=1
		entry.wave=30
		entry.boss=Rules.RUSH_ORDER[i] if i<4 else 9
		entry.time=times[i]
		var trace := RunState.Ghost.new()
		trace.begin(900+i,[2,1,i],145+i)
		trace.clock_phase=i%3
		trace.capture(entry.time*0.01,202+i)
		entry.ghost=trace.encode_practice(entry.time)
		ids.append(board.practice_library.import_data(entry))
	board.era=1
	board.wave=30
	board.boss_index=0
	board.refresh()
	game.show_rush_board("boss")
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	var imports := FileAccess.get_file_as_bytes(board.practice_library.path)
	# Click the comparison itself without first pinning it with Pulse.
	for i in [1,2,3,0]:
		if i==1:
			await click_row(board.leg_buttons[i])
		else:
			await press(JOY_BUTTON_DPAD_DOWN)
			if i==0:
				check(root.gui_get_focus_owner()==board.race_all,"Race All follows the last available boss")
				await press(JOY_BUTTON_DPAD_DOWN)
			check(root.gui_get_focus_owner()==board.leg_buttons[i],"Move between practice ghosts, wrapping to the first boss")
			await press(JOY_BUTTON_A)
		var run: RunState=game.run
		check(game.state=="combat" and run.practice_leg==i and run.practice_boss==Rules.RUSH_ORDER[i] and run.rival_id=="practice_friend","Start comparison boss %d"%i)
		check(run.rush_index==-1 and run.rival_name()=="NOVA" and run.wave==30 and run.practice_era==1 and run.rail==2,"Keep practice rules, rival, filters and rail")
		check(run.seed_value==900+i and run.rush_targets==[times[i]] and game.arena.player_x==145+i,"Use exact displayed recording even with a tied import")
		game.finish_practice(false)
		await process_frame
		await press(JOY_BUTTON_DPAD_DOWN)
		await press(JOY_BUTTON_A)
		check(game.state=="rush_board" and board.training_id==ids[i] and board.boss_index==i and root.gui_get_focus_owner()==board.leg_buttons[i],"Return to the raced practice ghost and its boss selector")
	check(imports==FileAccess.get_file_as_bytes(board.practice_library.path) and bests==FileAccess.get_file_as_bytes(path+SaveSlots.PRACTICE_SUFFIX) and campaign==FileAccess.get_file_as_bytes(path),"Comparison losses preserve imports, PBs and campaign")
	await press(JOY_BUTTON_B)
	await click_row(board.train_buttons[ids[0]])
	check(board.training_id==ids[0] and root.gui_get_focus_owner()==board.leg_buttons[0],"Bosses button pins the friend for pointer navigation")
	await race_all_ghosts(ids)
	check(imports==FileAccess.get_file_as_bytes(board.practice_library.path) and campaign==FileAccess.get_file_as_bytes(path) and not FileAccess.file_exists(path+SaveSlots.RUSH_SUFFIX),"Race All changes only practice PBs")
	var external := Library.new(true)
	external.open(slots,path)
	var original := external.entries.duplicate()
	check(external.remove(ids[1]),"Remove one of the four displayed ghosts")
	await click_row(board.race_all)
	check(game.state=="rush_board" and board.race_all==null and not board.message.is_empty(),"Race All rejects a tied replacement before starting the first boss")
	check(external.store(original),"Restore practice ghosts for a single fight")
	board.practice_library.open(slots,path)
	board.refresh()
	game.show_rush_board("boss")
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	check(external.remove(ids[1]),"Remove a different boss's ghost after comparison")
	await click_row(board.leg_buttons[1])
	check(game.state=="rush_board" and not board.message.is_empty() and board.leg_buttons.is_empty(),"Removed target blocks launch even with a tied replacement")
	check(board.practice_library.remove(ids[2]-1),"Remove the middle fight to test a partial collection")
	board.refresh()
	game.show_rush_board("boss")
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_X)
	check(board.race_all.disabled and board.practice_comparison.count==3,"A partial set cannot start Race All")
	await click_row(board.race_all)
	check(game.state=="rush_board" and root.gui_get_focus_owner()==board.leg_buttons[0],"A disabled series leaves the individual races available")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(board.leg_buttons[2].disabled and root.gui_get_focus_owner()==board.leg_buttons[3],"Skip missing practice ghosts while navigating")
	await click_row(board.leg_buttons[2])
	check(game.state=="rush_board" and root.gui_get_focus_owner()==board.leg_buttons[3],"Clicking an empty comparison row cannot start a race")

func race_all_ghosts(ids: Array[int]) -> void:
	var board=game.rush_board
	var path: String=game.profile.path+SaveSlots.RACE_ALL_SUFFIX
	check(not FileAccess.file_exists(path) and board.practice_comparison.series_best==0,"Single fights never create a Race All PB")
	await press(JOY_BUTTON_DPAD_UP)
	check(root.gui_get_focus_owner()==board.race_all and board.practice_comparison.total==3700,"All four targets appear above the comparison")
	await press(JOY_BUTTON_A)
	var run: RunState=game.run
	check(game.state=="combat" and run.series and run.rush_index==-1 and run.rush_targets==[850,1750,2700,3700],"Race All starts a practice series with cumulative targets")
	var splits := [800,1710,2650,3670]
	for i in range(4):
		check(game.state=="combat" and run.practice_leg==i and run.practice_boss==Rules.RUSH_ORDER[i],"Chain boss %d without a menu"%i)
		check(run.practice_era==1 and run.wave==30 and run.rail==2 and run.rival_name()=="NOVA","Keep the comparison filters, rail and pilot")
		check(run.seed_value==900+i and run.ghost.clock_phase==i%3 and run.ghost.levels==[2,1,i] and game.arena.player_x==145+i,"Use each displayed ghost's seed, phase, ship and starting position")
		check(run.practice_seconds==0 and run.health==Rules.max_health(game.profile.levels) and game.arena.pulse_timer==0 and run.recording.position_at(0)==145+i,"Fresh practice conditions and recording")
		check(game.hud.rush_progress=="RACE %d/4"%(i+1) and game.hud.pace_value==RunState.format_rush_time(850+50*i),"Each HUD countdown uses the current ghost")
		if i>0:
			check(game.hud.split_gap==run.split_gap(i-1) and game.hud.rush_time==RunState.format_rush_time(splits[i-1]),"Handoff shows cumulative time and gap")
		if i==1:
			game.pause_game()
			await process_frame
			game.unpause()
			check(run.series_time()==800 and run.practice_leg==1,"Pause preserves series clock and progress")
		run.practice_seconds=[8.0,9.1,9.4,10.2][i]
		run.recording.capture(run.practice_seconds,210+i)
		run.health=1
		game.arena.pulse_timer=3
		game.encounter_cleared()
		if i<3: check(not FileAccess.file_exists(path),"No combined PB before the last clear")
		check(run.rush_splits[i]==splits[i],"Accumulate rounded practice time at each clear")
		var recording := board.practice.replay(1,30,Rules.RUSH_ORDER[i]) as RunState.Ghost
		check(recording!=null and recording.seed_value==900+i and recording.clock_phase==i%3 and recording.position_at(0)==145+i,"Independent practice PB and replay for boss %d"%i)
	await process_frame
	check(game.state=="practice_result" and game.result_values==["00:36.70","00:37.00","00:00.30"] and game.result_labels[2]=="AHEAD" and run.series_pbs==4,"Race All shows total, opponent and final gap")
	check(not game.menu_scroll.get_v_scroll_bar().visible,"Series results fit the arcade panel")
	check(game.result_note.contains("New Race All PB 00:36.70") and board.series_records.best("NOVA",1,30)==3670,"First complete series sets a friend-specific best")
	var saved := FileAccess.get_file_as_bytes(path)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(board.mode==board.Mode.RACE_ALL and board.rows.size()==1 and board.rows[0].time==3670 and board.rows[0].target==3700,"Results link shows the saved time and original ghost total")
	game.change_board_filter("strength",1)
	check(board.rows.is_empty() and board.leaders[30].time==3670,"Race All board filters difficulty and shows the era's best times")
	game.change_board_filter("era",-1)
	check(board.rows.is_empty() and board.leaders.is_empty(),"Race All filters era independently")
	await press(JOY_BUTTON_B)
	check(game.state=="practice_result" and root.gui_get_focus_owner().text=="Race All PBs","Back restores the results action")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_A)
	check(game.run.series and game.run.ghost==run.series_ghosts[0] and game.run.rush_splits.is_empty() and game.run.practice_best==800,"Rematch restarts the same four ghosts and reads updated personal bests")
	game.run.practice_seconds=8.5
	game.run.recording.capture(8.5,160)
	game.encounter_cleared()
	game.run.practice_seconds=2.0
	game.finish_practice(false)
	await process_frame
	check(game.state=="practice_result" and game.run.rush_splits==[850] and game.result_values==["00:10.50","00:37.00","---"] and game.run.series_pbs==0,"Loss stops the series without a finish gap or credit for unfinished legs")
	check(game.result_note.contains("Race All PB 00:36.70") and saved==FileAccess.get_file_as_bytes(path),"Loss keeps the previous Race All PB")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(board.practice_friends and board.training_id==ids[0] and root.gui_get_focus_owner()==board.race_all,"Results restore Race All on the original comparison")
	check(board.practice_comparison.series_best==3670,"Comparison reloads the full series time independently of boss PBs")
	await click_row(board.race_all)
	check(game.state=="combat" and game.run.series and game.run.practice_leg==0,"Click Race All to start another series")
	game.finish_practice(false)
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)

func series_storage(folder: String) -> void:
	var slots := SaveSlots.new()
	slots.directory=folder.path_join("series/saves")
	var id := slots.create_slot({},"ACE")
	var pilot := slots.load_slot(id)
	pilot.highest_era=Rules.DATA.available_eras-1
	var other := slots.load_slot(slots.create_slot({},"FOX"))
	var path := pilot.path+SaveSlots.RACE_ALL_SUFFIX
	var before := slots.fingerprint(id)
	var board := RushBoard.new()
	var records := board.series_records
	var run := RunState.new()
	run.practice=true
	run.rival_id="practice_friend"
	run.rival_label="JET"
	run.practice_leg=3
	run.set_practice_boss(Rules.RUSH_ORDER[-1])
	run.rush_targets=[900,1900,2700,3600]
	run.rush_splits=[1000,2000,3000,4000]
	run.wave=10
	run.practice_era=0
	check(records.record(slots,pilot,run).is_empty(),"Single-boss practice is ineligible")
	for i in range(4): run.series_ghosts.append(RunState.Ghost.new())
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			run.practice_era=era
			run.wave=wave
			run.rush_splits[3]=4000+era*100+wave
			check(records.record(slots,pilot,run).begins_with("New Race All PB"),"Record a complete series even when the friend wins")
	check(not slots.delete_slot(id,before),"Changing a Race All PB invalidates stale pilot deletion")
	records.read(other.path)
	check(records.times.is_empty(),"Other pilot has independent Race All times")
	records.read(pilot.path)
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			check(records.best("JET",era,wave)==4000+era*100+wave,"Race All PB persists at era %d wave %d"%[era,wave])
	var saved := FileAccess.get_file_as_bytes(path)
	run.rush_targets[3]=3900
	check(records.record(slots,pilot,run).begins_with("Matched"),"A tie keeps the original opponent total")
	run.rush_splits[3]+=1
	check(records.record(slots,pilot,run).contains("+00:00.01") and saved==FileAccess.get_file_as_bytes(path),"Slower races cannot replace a PB")
	run.rush_splits[3]-=2
	check(records.record(slots,pilot,run).contains("-00:00.01"),"Improve a PB by one hundredth against an updated target")
	for name in ["RAY","LUNA","JET2","SOL"]:
		run.rival_label=name
		records.record(slots,pilot,run)
	board.mode=RushBoard.Mode.RACE_ALL
	board.era=run.practice_era
	board.wave=run.wave
	board.refresh()
	check(board.rows.size()==5 and board.page_count()==2 and board.rows[0].pilot=="JET" and board.rows[4].rank==1 and board.rows[0].target==3900,"Separate friends with tied times rank across pages")
	run.rush_splits.pop_back()
	check(records.record(slots,pilot,run).is_empty(),"Incomplete splits cannot update Race All")
	run.rush_splits.append(3500)
	slots.write_preference(path,{"version":2,"times":{}})
	saved=FileAccess.get_file_as_bytes(path)
	check(records.record(slots,pilot,run).contains("unavailable") and records.unavailable and FileAccess.get_file_as_bytes(path)==saved,"Preserve incompatible records on a new finish")
	check(not FileAccess.file_exists(pilot.path+SaveSlots.RUSH_SUFFIX) and not FileAccess.file_exists(pilot.path+SaveSlots.PRACTICE_SUFFIX),"Race All storage is separate from both other record files")

func practice_storage(slots: SaveSlots) -> void:
	var records := PracticeRecords.new()
	var id := slots.create_slot({},"OWL")
	var pilot := slots.load_slot(id)
	pilot.highest_era=Rules.DATA.available_eras-1
	var path := pilot.path+SaveSlots.PRACTICE_SUFFIX
	var run := RunState.new()
	run.practice=true
	run.ghost=RunState.Ghost.new()
	run.rival_id="friend"
	run.rival_label="STAR"
	var original := slots.fingerprint(id)
	var expected := {}
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			for i in range(Rules.RUSH_ORDER.size()):
				run.practice_era=era
				run.wave=wave
				run.practice_leg=i
				run.set_practice_boss(Rules.RUSH_ORDER[i])
				run.practice_seconds=10+expected.size()*0.01
				run.recording=RunState.Ghost.new()
				run.recording.begin(1+expected.size(),pilot.levels,90+i)
				run.recording.capture(run.practice_seconds,200+expected.size())
				expected[PracticeRecords.key(era,wave,run.practice_boss)]=run.rush_centiseconds()
				records.record_clear(slots,pilot,run)
	var reload := PracticeRecords.new()
	reload.read(pilot.path)
	check(reload.times==expected and reload.times.size()==140,"All boss, era and strength combinations persist independently")
	var number := 0
	var transfers := Library.new(true)
	transfers.open(slots,pilot.path)
	var file := slots.directory.path_join("single.bocghost")
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			for boss in Rules.RUSH_ORDER:
				var replay := reload.replay(era,wave,boss)
				check(replay!=null and replay.seed_value==1+number and replay.position_at(20)==200+number,"Replay matches boss %d era %d strength %d"%[boss,era,wave])
				var entry := Library.personal_practice(reload,"OWL",era,wave,boss)
				check(transfers.export_file(file,entry) and transfers.import_file(file)==number and transfers.entries[number]==entry,"Portable replay round trip %d/%d/%d"%[era,wave,boss])
				number+=1
	var standings := RushBoard.new()
	standings.mode=RushBoard.Mode.PRACTICE_FRIENDS
	standings.practice_library.open(slots,pilot.path)
	standings.practice.read(pilot.path)
	for entry in transfers.entries:
		standings.era=entry.era
		standings.wave=entry.wave
		standings.boss_index=Rules.RUSH_ORDER.find(entry.boss)
		standings.refresh()
		var index := standings.locate_friend(entry)
		check(standings.rows.size()==1 and index>=0 and standings.rows[0].time==entry.time and standings.rows[0].ready,
			"Practice Friends shows only the matching recording %d/%d/%d"%[entry.era,entry.wave,entry.boss])
		standings.compare_practice_friend(entry)
		check(standings.practice_comparison.even==4 and standings.practice_comparison.fights[standings.boss_index].best==entry.time,
			"Compare all four imported practice ghosts at %d/%d/%d"%[entry.era,entry.wave,entry.boss])
	check(not slots.delete_slot(id,original),"Practice updates invalidate stale deletion confirmation")
	var before := FileAccess.get_file_as_bytes(path)
	run.recording=RunState.Ghost.new()
	run.recording.begin(987,pilot.levels)
	run.recording.capture(run.practice_seconds,321)
	check(records.record_clear(slots,pilot,run).contains("Matched") and FileAccess.get_file_as_bytes(path)==before,"Tie keeps existing ghost")
	run.practice_seconds+=1
	check(records.record_clear(slots,pilot,run).contains("Slower by 00:01.00") and FileAccess.get_file_as_bytes(path)==before,"Slower time cannot replace PB")
	run.rival_label="SOL"
	run.rail=2
	run.practice_seconds-=1.25
	run.recording=RunState.Ghost.new()
	run.recording.begin(988,pilot.levels)
	run.recording.capture(run.practice_seconds,280)
	check(records.record_clear(slots,pilot,run).contains("Faster by 00:00.25") and records.times.size()==140,"Different ghost and rail improve the same PB")
	check(records.replay(run.practice_era,run.wave,run.practice_boss).seed_value==988 and records.ghosts.size()==140,"Improvement replaces only the selected replay")
	run.practice_leg=-1
	check(records.record_clear(slots,pilot,run).is_empty(),"Standard practice excluded")
	run.practice_leg=3
	records.read(slots.path("2"))
	check(records.times.size()==4 and records.best(0,10,8)==903,"Pilot libraries stay independent")
	slots.write_preference(path,{"version":1,"times":{"0/10/11":1309}})
	records.read(pilot.path)
	check(records.best(0,10,11)==1309 and records.replay(0,10,11)==null,"Legacy record retains its time without a race action")
	run.practice_era=0
	run.wave=10
	run.ghost.seek_split(5688)
	run.practice_seconds=785.0/60
	run.recording=RunState.Ghost.new()
	run.recording.begin(700,pilot.levels,72)
	run.recording.capture(run.practice_seconds,275)
	check(records.record_clear(slots,pilot,run).contains("Ghost saved"),"Tie adds the missing ghost")
	reload.read(pilot.path)
	run.ghost=reload.replay(0,10,11)
	check(run.ghost!=null and run.ghost.position_at(0)==72 and run.rush_centiseconds()==1309,"Same tick count ties after reloading a rounded split")
	for bad in [{"version":2,"times":{}},{"version":1,"times":{"0/10/8":1.2}},{"version":1,"times":{"7/10/8":20}}]:
		slots.write_preference(path,bad)
		var bytes := FileAccess.get_file_as_bytes(path)
		check(records.record_clear(slots,pilot,run).contains("unavailable") and records.unavailable and FileAccess.get_file_as_bytes(path)==bytes,"Incompatible records stay intact")
	check(slots.delete_slot(id) and slots.create_slot()==id,"Practice data can be archived with pilot")
	records.read(slots.path(id))
	check(not records.unavailable and records.times.is_empty() and records.ghosts.is_empty(),"New pilot in reused slot starts with no records")
