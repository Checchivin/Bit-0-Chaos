extends SceneTree

const Records := preload("res://scripts/core/rush_records.gd")
var checks := 0
var failures := 0
var slots := SaveSlots.new()

func _initialize() -> void:
	call_deferred("test")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: "+message)

func press(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index=code
	for down in [true,false]:
		event=event.duplicate()
		event.pressed=down
		Input.parse_input_event(event)
		await process_frame; await process_frame

func clear_time(seconds: float, era: int, wave: int, rail: int = 0) -> RunState:
	var run := RunState.new()
	run.practice=true
	run.rush_index=3
	run.set_practice_boss(11)
	run.practice_era=era
	run.practice_seconds=seconds
	run.rush_splits=[1500,2500,4000,run.rush_centiseconds()]
	run.wave=wave
	run.rail=rail
	return run

func add_trace(run: RunState, seed_id: int) -> void:
	run.recording=RunState.Ghost.new()
	run.recording.begin(seed_id,[1,3,7])
	for i in range(1,roundi(run.practice_seconds*60)+1):
		if i==60: run.recording.cues=RunState.Ghost.SHOT
		if i==90: run.recording.cues=RunState.Ghost.PULSE
		run.recording.capture(i/60.0,192+minf(90,i))

func local_races(game: Control, original: Profile) -> void:
	var records := Records.new()
	var tied := clear_time(60.30,0,30,1)
	add_trace(tied,999)
	records.record(slots,original,tied)
	game.load_save("2")
	var active_path: String=game.profile.path
	var active_save := FileAccess.get_file_as_bytes(active_path)
	var other_path := slots.path("1")+SaveSlots.RUSH_SUFFIX
	var other_times := FileAccess.get_file_as_bytes(other_path)
	var other_save := FileAccess.get_file_as_bytes(slots.path("1"))
	game.practice_rail=3
	game.practice_era=1
	game.practice_wave=20
	game.select_boss_rush()
	game.open_rush_board()
	await process_frame; await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	var board=game.rush_board
	check(board.local and board.race_buttons.keys()==["1"],"Skip the active pilot and an original save with no ghost")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(board.era==0 and board.wave==30 and board.race_buttons.size()==2 and board.personal.best(0,30)==0,"Filters expose two rivals even without a personal clear")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==board.race_buttons["original"],"First tied pilot has its own selectable row")
	await press(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner().get_meta("action_id")=="board","Left returns to board controls")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==board.race_buttons["1"],"Second tied pilot has its own selectable row")
	await press(JOY_BUTTON_A)
	check(game.state=="combat" and game.run.rival_id=="1" and game.run.seed_value==1030 and game.run.rail==3,"Race the chosen pilot on the player's own rail")
	check(game.run.practice_era==0 and game.run.wave==30 and game.arena.era==0 and game.run.rush_targets==[1500,2500,4000,6030],"Board category determines presentation, strength and opponent splits")
	check(game.hud.reward.begins_with("P1 1/4") and game.hud.split_line=="PILOT 1 SPLIT 01" and game.run.ghost_tag()=="P1","Rival labels replace PB labels")
	var opponent: RunState.Ghost=game.run.ghost
	for i in range(4):
		game.run.practice_seconds=12.0*(i+1)
		game.run.recording.capture(game.run.practice_seconds,215)
		game.encounter_cleared()
	records.read(active_path)
	check(game.result_summary.contains("VS PILOT 1") and game.menu_title.text=="Ghost beaten" and game.run.split_gap(3)=="AHEAD  -00:12.30","Final comparison remains against the rival")
	check(game.active_save=="2" and records.best(0,30)==4800 and records.replay(0,30).position_at(48)==215,"Active pilot alone earns their own time and replay")
	await process_frame; await process_frame
	await press(JOY_BUTTON_A)
	check(game.run.ghost==opponent and game.run.rush_target(3)==6030 and game.run.practice_seconds==0,"Rematch keeps opponent after a new personal best")
	game.finish_practice(false)
	game.open_rush_board()
	check(board.local and board.race_buttons.size()==2 and not board.race_buttons.has("2"),"Results return to refreshed local standings")
	board.race_buttons["original"].pressed.emit()
	check(game.run.seed_value==999 and game.run.rival_id=="original","Original save can race from the results leaderboard")
	game.finish_practice(false)
	game.start_practice()
	check(game.run.ghost==null and game.run.rival_id.is_empty() and game.run.rush_target(3)==4800,"Solo retry restores personal targets")
	game.finish_practice(false)
	check(other_times==FileAccess.get_file_as_bytes(other_path) and other_save==FileAccess.get_file_as_bytes(slots.path("1")) and active_save==FileAccess.get_file_as_bytes(active_path),"Neither pilot's progress nor the rival's times changed")
	game.open_rush_board()
	game.change_board_filter("board",1)
	check(slots.delete_slot("1") and slots.create_slot()=="1","Replace rival slot while browsing")
	board.race_buttons["1"].pressed.emit()
	check(game.state=="rush_board" and not board.race_buttons.has("1") and not board.message.is_empty(),"Refresh stale rows instead of racing a replacement pilot")
	game.close_rush_board()
	game.show_title()

func local_practice_races(game: Control) -> void:
	var board=game.rush_board
	var active := slots.path("2")
	var original := slots.path("original")+SaveSlots.PRACTICE_SUFFIX
	var rival := slots.path("1")+SaveSlots.PRACTICE_SUFFIX
	var campaign := FileAccess.get_file_as_bytes(active)
	var rush := FileAccess.get_file_as_bytes(active+SaveSlots.RUSH_SUFFIX)
	var other_save := FileAccess.get_file_as_bytes(slots.path("1"))
	var other_rush := FileAccess.get_file_as_bytes(slots.path("original")+SaveSlots.RUSH_SUFFIX)
	var data := {"version":1,"times":{},"ghosts":{}}
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			for kind in Rules.RUSH_ORDER:
				var id := "%d/%d/%d"%[era,wave,kind]
				var trace := RunState.Ghost.new()
				trace.begin(era*10000+wave*100+kind,[7,5,3],100+kind)
				trace.cues=RunState.Ghost.PULSE
				trace.capture(12,210)
				data.times[id]=1200
				data.ghosts[id]=trace.encode(1200)
				data.ghosts[id].phase=2
	slots.write_preference(original,data)
	var duplicate: Dictionary=data.ghosts["1/20/10"].duplicate(true)
	duplicate.seed=991
	var second := {"version":1,"times":{"1/20/10":1200,"1/20/9":910},"ghosts":{"1/20/10":duplicate}}
	slots.write_preference(rival,second)
	slots.rename_pilot("1","JET")
	slots.rename_pilot("original","JET")
	var other_times := FileAccess.get_file_as_bytes(rival)
	var original_times := FileAccess.get_file_as_bytes(original)
	game.load_save("2")
	game.practice_rail=3
	game.practice_era=0
	game.select_boss_rush()
	game.open_rush_board()
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(board.local_practice and board.race_buttons.keys()==["original"] and not game.menu_scroll.get_v_scroll_bar().visible,"Local practice available with no personal clear or imports")
	game.change_board_filter("era",1)
	game.change_board_filter("strength",1)
	game.focus_menu("board")
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(board.boss_index==1 and board.rows[0].time==910 and board.race_buttons.keys()==["original"],"Time-only rows rank but cannot race")
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(board.rows.size()==2 and board.rows[0].rank==1 and board.rows[1].rank==1 and board.rows[0].slot=="P1" and board.rows[1].slot=="OG","Tied pilots with identical names have distinct slots")
	check(board.leaders=={8:1,9:1,10:2,11:1},"Count raceable rivals by boss, excluding missing recordings")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner()==board.race_buttons["1"],"Pad selects the first available practice ghost")
	await press(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner().get_meta("action_id")=="boss","Left returns to boss filter")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	var run: RunState=game.run
	check(game.state=="combat" and run.practice_leg==2 and run.rush_index==-1 and run.practice_boss==10 and run.rival_id=="original","Launch the highlighted original pilot for one boss")
	check(run.rail==3 and run.practice_era==1 and game.arena.era==1 and run.wave==20 and run.seed_value==12010 and run.rush_targets==[1200],"Board overrides setup era and strength, retaining player rail")
	check(run.ghost.clock_phase==2 and run.ghost.levels==[7,5,3] and run.recording.levels==[0,0,0] and game.arena.player_x==110 and run.ghost.recent_cues(12)==RunState.Ghost.PULSE,"Use rival position, ship, clock and cues with active ship recording")
	check(game.hud.split_line=="JET LEG 03" and run.ghost_tag()=="JE" and run.practice_best==0,"HUD identifies local rival without a personal time")
	run.practice_seconds=11
	run.recording.capture(11,252)
	game.encounter_cleared()
	await process_frame
	check(game.state=="practice_result" and game.result_labels==["YOUR LEG","JET","AHEAD"] and game.result_values[2]=="00:01.00","Compare against the pinned local practice target")
	check(board.practice.best(1,20,10)==1100 and board.practice.replay(1,20,10).position_at(11)==252 and game.active_save=="2","Winner earns their own practice ghost")
	await press(JOY_BUTTON_A)
	check(game.run.ghost==run.ghost and game.run.practice_best==1100 and game.run.rush_targets==[1200],"Rematch preserves rival after personal improvement")
	game.finish_practice(false)
	await process_frame
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	check(board.local_practice and board.boss_index==2 and board.rows[0].id=="2" and not board.race_buttons.has("2") and root.gui_get_focus_owner()==board.race_buttons["original"],"Return to same ranked rival with refreshed active time and no self race")
	await press(JOY_BUTTON_B)
	check(root.gui_get_focus_owner().text=="Local practice","Back restores local practice result action")
	check(other_times==FileAccess.get_file_as_bytes(rival) and original_times==FileAccess.get_file_as_bytes(original) and other_save==FileAccess.get_file_as_bytes(slots.path("1")) and other_rush==FileAccess.get_file_as_bytes(slots.path("original")+SaveSlots.RUSH_SUFFIX),"Rivals' practice, campaign and rush records stay untouched")
	check(campaign==FileAccess.get_file_as_bytes(active) and rush==FileAccess.get_file_as_bytes(active+SaveSlots.RUSH_SUFFIX),"Active campaign and full rush stay untouched")
	game.open_rush_board()
	duplicate.seed=992
	slots.write_preference(rival,second)
	board.race_buttons["1"].pressed.emit()
	check(game.state=="rush_board" and board.local_practice and board.boss_index==2 and not board.message.is_empty(),"Changed recording with same time requires reselection")
	board.race_buttons["1"].pressed.emit()
	check(game.run.seed_value==992 and game.run.rival_id=="1","Reselected rival uses fresh replay")
	game.finish_practice(false)
	game.open_rush_board()
	check(slots.delete_slot("1") and slots.create_slot({},"JET")=="1","Replace pilot with same name and recording")
	slots.write_preference(rival,second)
	board.race_buttons["1"].pressed.emit()
	check(game.state=="rush_board" and not board.message.is_empty(),"A reused pilot slot cannot silently replace the displayed rival")
	duplicate.path="bad"
	slots.write_preference(rival,second)
	board.race_buttons["1"].pressed.emit()
	check(game.state=="rush_board" and board.race_buttons.keys()==["original"],"Invalid recording isolates one rival")
	game.change_board_filter("era",1)
	check(board.era==0,"Local ghosts cannot unlock an era")
	game.profile.highest_era=Rules.DATA.available_eras-1
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			for i in range(Rules.RUSH_ORDER.size()):
				board.era=era
				board.wave=wave
				board.boss_index=i
				board.refresh()
				game.show_rush_board("boss")
				var ghost: RunState.Ghost=board.practice_opponent(slots,"original")
				check(ghost!=null and ghost.seed_value==era*10000+wave*100+Rules.RUSH_ORDER[i],"Exact local practice category %d/%d/%d"%[era,wave,i])
			await process_frame
	game.show_title()

func test() -> void:
	var folder := "res://builds/records-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	slots.directory=folder.path_join("saves")
	slots.legacy_path=folder.path_join("original.json")
	var original := Profile.new()
	original.path=slots.legacy_path
	check(slots.create_slot()=="1" and slots.create_slot()=="2" and original.save(),"Create disposable pilot slots")
	var pilot := slots.load_slot("1")
	pilot.highest_era=6
	pilot.settings.visual_era=1
	pilot.settings.volume=0
	pilot.bits=912
	pilot.record=105
	var normal := RunState.new()
	normal.run_id="campaign"
	normal.wave=4
	normal.seed_value=7765
	pilot.checkpoint=normal.checkpoint()
	check(pilot.save() and pilot.save(),"Real pilot with backup, manual era and checkpoint")
	var primary := FileAccess.get_file_as_bytes(pilot.path)
	var backup := FileAccess.get_file_as_bytes(pilot.path+".bak")
	var path := pilot.path+SaveSlots.RUSH_SUFFIX
	var board := Records.new()
	board.read(pilot.path)
	check(board.best(0,10)==0 and not FileAccess.file_exists(path),"Viewing a new pilot is read-only")
	for i in range(7):
		for wave in Rules.PRACTICE_WAVES:
			var run := clear_time(60+i+wave/100.0,i,wave)
			add_trace(run,1000+i*1000+wave)
			check(board.record(slots,pilot,run).begins_with("New personal best"),"First clear %d/%d"%[i,wave])
	var loaded := Records.new()
	loaded.read(pilot.path)
	for i in range(7):
		for wave in Rules.PRACTICE_WAVES:
			check(loaded.best(i,wave)==6000+i*100+wave,"Independent persisted time %d/%d"%[i,wave])
			check(loaded.targets(i,wave)==[1500,2500,4000,6000+i*100+wave],"Split targets persist for %d/%d"%[i,wave])
			var ghost := loaded.replay(i,wave)
			check(ghost!=null and ghost.seed_value==1000+i*1000+wave and ghost.position_at(1)==252 and ghost.levels==[1,3,7],"Separate ghost for %d/%d"%[i,wave])
	var trace := loaded.replay(0,10)
	check(trace.position_at(0)==192 and trace.position_at(0.025)==193.5 and trace.position_at(99)==282,"Interpolate positions and clamp after finish")
	check(trace.recent_cues(1)==RunState.Ghost.SHOT and trace.recent_cues(1.5)==RunState.Ghost.PULSE and trace.recent_cues(2)==0,"Visual cues replay only at their recorded times")
	var long_run := clear_time(610,2,10)
	add_trace(long_run,12)
	check(long_run.recording.stride==2 and trace.decode(long_run.recording.encode(61000),61000) and trace.position_at(608)==282 and trace.position_at(1)==252,"Long recording compacts without changing duration")
	check(loaded.best_text(1,20)=="01:01.20","Minute and centisecond display")
	var record := clear_time(59.997,1,20,2)
	add_trace(record,5800)
	check(loaded.record(slots,pilot,record).contains("Faster by 00:01.20") and record.practice_time()=="01:00.00","Rounded carry and improvement")
	var tie := clear_time(60,1,20)
	add_trace(tie,123)
	check(loaded.record(slots,pilot,tie)=="Matched personal best","Equal clear is not a new best")
	for seconds in [75,65,69,70,62,63,68]:
		loaded.record(slots,pilot,clear_time(seconds,1,20))
	var top := loaded.entries(1,20)
	check(loaded.replay(1,20).seed_value==5800 and not top[1].has("ghost") and not top[2].has("ghost"),"Fastest replay survives ties and slower attempts, displaced replay removed")
	check(top.size()==5 and top[0].rail==2 and top[1].time==6000 and top[4].time==6300,"Keep the fastest five with original rail and stable ties")
	var prior := FileAccess.get_file_as_bytes(path)
	var eliminated := clear_time(50,1,20)
	eliminated.health=0
	loaded.record(slots,pilot,eliminated)
	loaded.record(slots,pilot,normal)
	loaded.record(slots,pilot,clear_time(80,1,20))
	check(prior==FileAccess.get_file_as_bytes(path),"Loss, campaign and slower qualifiers leave the file alone")
	var other := slots.load_slot("2")
	other.highest_era=1
	other.save()
	board.record(slots,other,clear_time(59.89,1,20,3))
	board.record(slots,other,clear_time(60.12,1,20))
	original.highest_era=1
	original.save()
	board.record(slots,original,clear_time(60,1,20,1))
	var game: Control=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.saves=slots
	game.set_physics_process(false)
	game.arena.set_physics_process(false)
	game.load_save("1")
	game.practice_wave=20
	game.select_boss_rush()
	await process_frame; await process_frame
	check(game.rush_board_button.text.contains("01:00.00"),"Setup shows the target for the saved era and strength")
	game.rush_board_button.grab_focus()
	await press(JOY_BUTTON_A)
	check(game.state=="rush_board" and game.rush_board.rows.size()==5 and not game.menu_scroll.get_v_scroll_bar().visible,"Controller opens the personal top five")
	await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	var rows: Array=game.rush_board.rows
	check(rows.size()==3 and rows[0].pilot=="PILOT 2" and rows[0].time==5989 and rows[1].time==rows[2].time,"Local board includes original and each pilot once in time order")
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_RIGHT)
	await press(JOY_BUTTON_DPAD_UP)
	await press(JOY_BUTTON_DPAD_LEFT)
	check(game.rush_board.wave==30 and game.rush_board.era==0 and game.rush_board.rows.size()==1,"Change both filters independently")
	await press(JOY_BUTTON_B)
	check(game.state=="practice_setup" and game.practice_wave==20 and game.presentation_era()==1 and root.gui_get_focus_owner()==game.rush_board_button,"Back preserves setup and restores focus")
	check(not game.ghost_button.disabled and not game.menu_scroll.get_v_scroll_bar().visible,"Race option available without scrolling")
	game.practice_rail=3
	game.ghost_button.grab_focus()
	await press(JOY_BUTTON_A)
	check(game.run.ghost!=null and game.run.seed_value==5800 and game.run.rail==3 and game.run.ghost.levels==[1,3,7] and Rules.progress(game.profile.levels)==0,"Controller launches PB pattern on selected rail without adopting recorded upgrades")
	game.arena._physics_process(1.0/60)
	game.run.practice_seconds=1
	game.update_hud()
	check(game.hud.reward.begins_with("GHOST 1/4") and game.arena.shots.is_empty() and game.arena.pulse_timer==0,"Ghost shots and Pulse have no combat effect")
	game.pause_game()
	await process_frame
	check(game.run.ghost.position_at(game.run.practice_seconds)==252 and game.run.practice_seconds==1,"Paused ghost holds position")
	game.unpause()
	game.run.practice_seconds=25
	game.update_hud()
	check(game.hud.reward.begins_with("GHOST 3/4") and game.run.rush_index==0,"Ghost reaches its own splits independently")
	game.run.practice_seconds=60
	game.update_hud()
	check(game.run.ghost_finished() and game.hud.reward=="GHOST FINISHED" and game.arena.active,"Ghost finish does not end the active run")
	game.finish_practice(false)
	await process_frame; await process_frame
	await press(JOY_BUTTON_A)
	check(game.run.ghost!=null and game.run.practice_seconds==0 and game.run.recording.frames.size()==2,"Race retry restarts playback and recording together")
	game.finish_practice(false)
	game.start_practice()
	check(game.run.ghost==null and game.run.recording!=null,"Solo rush records without a visible opponent")
	check(game.run.rush_targets==[1500,2500,4000,6000] and game.hud.pace.visible and game.hud.pace_value=="00:15.00","Active pilot's own PB loaded at launch")
	game.run.practice_seconds=16.37
	game.update_hud()
	check(game.hud.past_target and game.hud.pace_value=="+00:01.37","Live overrun during first fight")
	game.encounter_cleared()
	check(game.hud.split_gap=="BEHIND +00:01.37" and game.hud.pace_value=="00:08.63","Handoff freezes gap and advances target")
	game.run.practice_seconds=25
	game.encounter_cleared()
	check(game.hud.split_gap=="EVEN" and game.run.leg_time(1)==863,"Tie at second split after recovering time")
	game.finish_practice(false)
	check(game.run.rush_splits==[1637,2500] and prior==FileAccess.get_file_as_bytes(path),"Loss retains completed splits on screen only")
	game.start_practice()
	check(game.run.rush_splits.is_empty() and game.run.rush_target(0)==1500,"Retry resets splits")
	for i in range(4):
		game.run.practice_seconds=13.2*(i+1)
		game.run.recording.capture(game.run.practice_seconds,120+i)
		game.encounter_cleared()
		if i<3: check(prior==FileAccess.get_file_as_bytes(path),"Partial rush cannot place")
	check(game.result_note.contains("New personal best") and game.result_values[1]=="00:52.80","Fourth victory compares the complete rush against its target")
	await process_frame; await process_frame
	check(game.run.rush_splits==[1320,2640,3960,5280] and game.run.split_gap(0)=="AHEAD  -00:01.80" and game.run.split_gap(1)=="BEHIND +00:01.40" and game.run.split_gap(3)=="AHEAD  -00:07.20","Compare each split to the old PB even after setting a record")
	check(not game.menu_scroll.get_v_scroll_bar().visible,"All splits and retry options fit")
	game.open_rush_board()
	check(game.rush_board.rows[0].time==5280,"Results open the newly earned record")
	await press(JOY_BUTTON_B)
	check(game.state=="practice_result" and root.gui_get_focus_owner().text=="Leaderboard","Back restores rush results")
	game.show_practice_result()
	loaded.read(pilot.path)
	check(loaded.entries(1,20)[1].time==6000,"Rendering results again never inserts a second clear")
	check(loaded.targets(1,20)==[1320,2640,3960,5280] and game.run.rush_target(3)==6000,"Opening the leaderboard keeps the comparison frozen")
	check(loaded.replay(1,20).position_at(52.8)==123,"New PB replaces the old ghost")
	game.start_practice(true)
	check(game.run.rush_targets==[1320,2640,3960,5280] and game.hud.pace_value=="00:13.20","Retry compares to the new PB")
	game.finish_practice(false)
	game.show_practice_setup()
	game.start_practice(false,true)
	var old_ghost: RunState.Ghost=game.run.ghost
	var arena: Arena=game.arena
	var dt := 1.0/60
	for index in range(4):
		arena.player_x=150+index*30
		arena._physics_process(dt)
		if index==0:
			arena.fire()
			arena.special()
		arena._physics_process(dt)
		game.encounter_cleared()
	check(game.menu_title.text=="Ghost beaten" and game.run.ghost==old_ghost and game.run.rush_targets[-1]==5280,"Winning a race compares with the original opponent through results")
	game.start_practice(false,true)
	check(game.run.ghost!=old_ghost and game.run.ghost.position_at(7*dt)==240 and game.run.ghost.position_at(dt)==150,"Retry loads the winning movement including repositioning during handoffs")
	check(game.run.ghost.recent_cues(2*dt)==(RunState.Ghost.SHOT | RunState.Ghost.PULSE),"Successful cannon and Pulse events are recorded")
	game.finish_practice(false)
	game.select_practice_boss(8)
	game.start_practice()
	check(game.run.recording==null and game.run.ghost==null,"Single practice has neither recording nor playback")
	game.finish_practice(false)
	check(primary==FileAccess.get_file_as_bytes(pilot.path) and backup==FileAccess.get_file_as_bytes(pilot.path+".bak"),"Both regular save files remain byte-identical")
	game.show_title()
	await local_races(game,original)
	await local_practice_races(game)
	game.audio.reset()
	await create_timer(0.5).timeout
	game.free()
	check(slots.delete_slot("2") and slots.create_slot()=="2","Recycle a pilot slot")
	loaded.read(slots.path("2"))
	check(loaded.times.is_empty(),"A replacement pilot never inherits records")
	var damaged := slots.path("2")+SaveSlots.RUSH_SUFFIX
	var fresh := slots.load_slot("2")
	check(loaded.targets(0,10).is_empty(),"No invented splits for a first run")
	slots.write_preference(damaged,{"version":1,"times":{"0/10":[{"time":5000,"rail":0}]}})
	loaded.read(fresh.path)
	check(loaded.targets(0,10)==[0,0,0,5000],"Older records retain a finish target")
	loaded.record(slots,fresh,clear_time(55,0,10))
	check(loaded.targets(0,10)==[0,0,0,5000],"A slower run cannot supply the best's splits")
	loaded.record(slots,fresh,clear_time(50,0,10,3))
	loaded.read(fresh.path)
	check(loaded.targets(0,10)==[1500,2500,4000,5000] and loaded.entries(0,10)[1].rail==0,"Matching a legacy record supplies splits and preserves the original")
	check(loaded.replay(0,10)==null,"Old time with splits has no fabricated replay")
	var matched := clear_time(50,0,10)
	add_trace(matched,70)
	loaded.record(slots,fresh,matched)
	loaded.read(fresh.path)
	check(loaded.replay(0,10).seed_value==70,"Matching a legacy PB adds a ghost")
	loaded.times["0/10"][0].ghost.path="AAAA"
	slots.write_preference(damaged,{"version":1,"times":loaded.times})
	loaded.read(fresh.path)
	check(loaded.replay(0,10)==null and loaded.best(0,10)==5000,"Broken replay cannot hide a valid time")
	for invalid_splits in [[1,2,3],[1,2,3,4999],[1,2,2,5000],[1,2.3,3,5000],[1,2,"3",5000]]:
		slots.write_preference(damaged,{"version":1,"times":{"0/10":[{"time":5000,"rail":0,"splits":invalid_splits}]}})
		loaded.read(fresh.path)
		check(loaded.unavailable,"Reject malformed splits")
	for invalid in ["{","{}",'{"version":2,"times":{}}','{"version":1,"times":{"0/10":[{"time":-1,"rail":0}]}}']:
		var file := FileAccess.open(damaged,FileAccess.WRITE)
		file.store_string(invalid)
		file.close()
		var warning := loaded.record(slots,slots.load_slot("2"),clear_time(40,0,10))
		check(warning.begins_with("Time not saved") and FileAccess.get_file_as_string(damaged)==invalid,"Preserve damaged or unknown leaderboard data")
	check(slots.create_slot()=="3","Create locked pilot")
	DirAccess.make_dir_absolute(slots.path("3")+SaveSlots.RUSH_SUFFIX)
	var blocked := loaded.record(slots,slots.load_slot("3"),clear_time(40,0,10))
	check(blocked.begins_with("Time not saved") and slots.load_slot("3").record==0,"Unavailable leaderboard cannot block regular progress")
	print("%d rush leaderboard checks; %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
