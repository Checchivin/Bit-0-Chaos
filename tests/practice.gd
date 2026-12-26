extends SceneTree

const SAVE: String="res://builds/practice-profile.json"
const EMPTY_SAVE: String="res://builds/practice-empty-profile.json"
var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func find_button(game: Control, prefix: String) -> Button:
	for child: Node in game.menu_nodes():
		if child is Button and child.text.begins_with(prefix): return child
	return null

func press_key(key: Key) -> void:
	var event := InputEventKey.new(); event.keycode=key; event.physical_keycode=key; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func press_pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new(); event.button_index=code; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func unchanged(game: Control, expected: String, primary: PackedByteArray, backup: PackedByteArray) -> bool:
	return JSON.stringify(game.profile.data())==expected and FileAccess.get_file_as_bytes(SAVE)==primary and FileAccess.get_file_as_bytes(SAVE+".bak")==backup

func launch(game: Control, kind: int, wave: int, rail: int) -> Actor:
	game.practice_boss=kind; game.practice_wave=wave; game.practice_rail=rail; game.start_practice()
	game.arena._physics_process(1.0/60)
	return game.arena.boss_actor()

func win(game: Control) -> void:
	for actor: Actor in game.arena.enemies.duplicate():
		if actor.kind==8: actor.boss_phase="open"
		if actor.kind==10:
			for part: int in range(3): game.arena.damage_enemy(actor,100000000,part)
		else: game.arena.damage_enemy(actor,100000000)
	game.arena._physics_process(1.0/60)

func check_eras(game: Control) -> void:
	game.show_title()
	game.profile.highest_era=6
	game.profile.settings.visual_era=1
	game.profile.settings.volume=0.3
	game.audio.configure(game.profile.settings)
	verify(game.profile.save() and game.profile.save(),"Set up a pinned First Signal pilot")
	var expected := JSON.stringify(game.profile.data())
	var primary := FileAccess.get_file_as_bytes(SAVE)
	var backup := FileAccess.get_file_as_bytes(SAVE+".bak")
	game.show_practice_menu()
	game.select_practice_boss(10)
	await process_frame; await process_frame
	verify(game.pilot_art.boss_era==1 and game.audio.music_key=="1/music_boss","Setup opens in the pinned era with its boss music")
	await press_key(KEY_LEFT)
	verify(root.gui_get_focus_owner()==find_button(game,"Start practice") and game.presentation_era()==0,"Left previews Monochrome without moving Start focus")
	await press_pad(JOY_BUTTON_DPAD_LEFT)
	verify(game.presentation_era()==6 and game.pilot_art.boss_era==6 and game.audio.music_key=="6/music_boss","D-pad wraps to the last unlocked era")
	await press_pad(JOY_BUTTON_DPAD_RIGHT)
	verify(game.presentation_era()==0 and not game.menu_scroll.get_v_scroll_bar().visible,"D-pad wraps forward and all setup choices fit")
	for era in range(7):
		if era>0: game.cycle_practice_era()
		verify(game.title_art.preview_era==era and game.pilot_art.boss_era==era and game.audio.music_key=="%d/music_boss"%era,"Preview portrait, backdrop and boss track for era %d"%era)
		for kind: int in Rules.PRACTICE_BOSSES:
			game.audio.reset()
			var boss := launch(game,kind,30,2)
			var context := "era %d, boss %d"%[era,kind]
			verify(game.arena.era==era and game.arena.starfield.era==era and game.hud.current_era==era and boss.art_era==era and game.arena.player.sprite_frames==Visuals.component(era,"player",game.profile.levels[0]),"Ship, sky, HUD and boss match "+context)
			verify(game.audio.music_key=="%d/music_boss"%era and game.audio.music_players[game.audio.active_music].stream==game.audio.clip("music_boss"),"Boss score matches "+context)
			game.arena.fire()
			game.arena.cue.emit("boss_fire")
			for cue in ["shot","boss_fire"]:
				var played := false
				for voice: Dictionary in game.audio.voices:
					if voice.cue==cue and voice.player.stream.resource_path=="res://assets/audio/era_%02d/%s.wav"%[era,cue]: played=true
				verify(played,"Effect %s matches "%cue+context)
			verify(game.profile.display_era()==1 and unchanged(game,expected,primary,backup),"Practice keeps pinned settings and both files intact for "+context)
		game.finish_practice(false)
		verify(game.result_summary.contains(Rules.DATA.era_names[era]) and game.audio.music_key=="%d/music_menu"%era,"Result retains practice era %d"%era)
		game.show_practice_setup()
		await process_frame
	game.start_practice()
	game.pause_game()
	game.show_settings("pause")
	game.profile.settings.background_detail=1
	game.save_settings()
	var disk := Profile.new()
	disk.path=SAVE
	disk.load_profile()
	verify(game.audio.era==6 and game.arena.starfield.era==6 and game.arena.starfield.detail==1 and disk.settings.visual_era==1 and disk.checkpoint==JSON.parse_string(expected).checkpoint,"Saving settings while paused retains the practice sky and the real pilot era and run")
	game.settings_back()
	game.unpause()
	verify(game.audio.music_key=="6/music_boss" and game.hud.current_era==6,"Unpausing restores the practice score and HUD")
	game.finish_practice(false)
	find_button(game,"Return to menu").pressed.emit()
	verify(game.practice_era== -1 and game.audio.music_key=="1/music_menu" and game.arena.era==1,"Title restores the pinned era and menu music")
	game.audio.reset()
	game.audio.volume=0
	await create_timer(0.5).timeout

func check_rush(game: Control) -> void:
	var expected := JSON.stringify(game.profile.data())
	var primary := FileAccess.get_file_as_bytes(SAVE)
	var backup := FileAccess.get_file_as_bytes(SAVE+".bak")
	var arena: Arena=game.arena
	game.audio.configure(game.profile.settings)
	game.show_practice_menu()
	await process_frame; await process_frame
	find_button(game,"Chaos Engine").grab_focus()
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	verify(root.gui_get_focus_owner()==find_button(game,"Boss Rush") and game.pilot_art.mode=="rush" and not game.menu_scroll.get_v_scroll_bar().visible,"Controller reaches the full roster without scrolling")
	await press_pad(JOY_BUTTON_A)
	await process_frame; await process_frame
	verify(game.state=="practice_setup" and game.practice_rush and root.gui_get_focus_owner()==find_button(game,"Start rush"),"Rush setup focuses Start rush")
	await press_key(KEY_LEFT)
	var dt := 1.0/60
	for era in range(7):
		if era>0:
			find_button(game,"Change rush setup").pressed.emit()
			game.cycle_practice_era()
		find_button(game,"Starting rail").pressed.emit()
		find_button(game,"Strength").pressed.emit()
		await process_frame; await process_frame
		verify(game.pilot_art.mode=="rush" and game.pilot_art.boss_era==era,"Rush previews all four bosses in era %d"%era)
		find_button(game,"Start rush").pressed.emit()
		var run: RunState=game.run
		var full := Rules.max_health(game.profile.levels)
		verify(run.practice and run.rush_index==0 and run.health==full and run.practice_seconds==0 and arena.pulse_timer==0,"Fresh rush in era %d"%era)
		var total := 0.0
		for index in range(4):
			var kind := 8+index
			var context := "rush era %d boss %d"%[era,kind]
			if index>0:
				verify(game.state=="combat" and game.run==run and arena.active and arena.shots.is_empty() and arena.hostile.is_empty() and arena.enemies.is_empty(),context+" advances automatically with hazards removed")
				verify(game.hud.rush_banner.visible and game.hud.incoming==Rules.ENEMY_NAMES[kind].to_upper() and run.health==full-7*index and is_equal_approx(arena.pulse_timer,6-dt) and arena.player_x==109,context+" announces incoming boss and carries Hull, Pulse and position")
				if index==1:
					game.pause_game()
					arena.set_physics_process(true)
					await physics_frame; await physics_frame
					arena.set_physics_process(false)
					verify(is_equal_approx(run.practice_seconds,total) and arena.elapsed==0 and game.run==run and run.rush_splits==[roundi(total*100)],"Pause freezes rush time, splits and handoff")
					game.unpause()
				arena._physics_process(Arena.RUSH_INTRO-dt)
				total+=Arena.RUSH_INTRO-dt
				verify(arena.boss_actor()==null and arena.shots.is_empty(),context+" allows repositioning before spawn")
			arena._physics_process(dt)
			total+=dt
			game.update_hud()
			var actor := arena.boss_actor()
			verify(actor!=null and actor.kind==kind and run.rush_index==index and run.kind==("super" if kind==11 else "regular") and run.wave==game.practice_wave and run.rail==game.practice_rail,context+" correct boss, strength and rail")
			verify(actor.art_era==era and arena.era==era and game.hud.current_era==era and game.audio.music_key=="%d/music_boss"%era and not game.hud.rush_banner.visible and game.hud.rush_progress=="RUSH %d/4"%(index+1),context+" selected presentation and progress")
			if index==0:
				arena.summon_escorts(actor)
				actor.boss_phase="open"
				arena.damage_enemy(actor,1000000)
				arena._physics_process(dt)
				total+=dt
				verify(run.rush_index==0 and arena.targets_remaining()>0 and run.rush_splits.is_empty(),"Swarm Mother escorts must be cleared before recording a split")
			arena.invulnerable=0
			arena.hit_player(7)
			arena.pulse_timer=6
			arena.player_x=109
			arena.hostile.append({"pos":Vector2(10,50),"vel":Vector2.DOWN,"life":1.0})
			win(game)
			total+=dt
			verify(run.rush_splits.size()==index+1 and run.rush_splits[index]==roundi(total*100),context+" one cumulative split per clear including introductions")
			verify(is_equal_approx(run.practice_seconds,total) and run.pending==0 and run.score==0 and unchanged(game,expected,primary,backup),context+" elapsed time and isolated progress")
		verify(game.state=="practice_result" and game.practice_won and game.menu_title.text=="Rush complete" and game.result_values[0]=="4 / 4" and game.result_values[1]==run.practice_time(),"Results after all four bosses in era %d"%era)
	var first_seed: int=game.run.seed_value
	await process_frame; await process_frame
	await press_key(KEY_ENTER)
	verify(game.run.rush_index==0 and game.run.seed_value==first_seed and game.run.health==Rules.max_health(game.profile.levels) and game.run.practice_seconds==0 and arena.pulse_timer==0,"Same-pattern retry starts a full fresh rush")
	arena._physics_process(dt)
	win(game)
	arena._physics_process(Arena.RUSH_INTRO)
	arena.invulnerable=0
	arena.hit_player(99999)
	verify(game.state=="practice_result" and not game.practice_won and game.result_values[0]=="1 / 4" and game.result_note.contains("Prism Warden"),"Loss ends the rush and counts only defeated bosses")
	find_button(game,"Retry rush / New").pressed.emit()
	verify(game.run.rush_index==0 and game.run.seed_value!=first_seed and arena.era==6,"New-pattern retry keeps the era and rerolls the rush")
	game.pause_game()
	find_button(game,"Exit practice").pressed.emit()
	verify(not game.run.practice and game.run.rush_index== -1 and game.run.checkpoint()==game.profile.checkpoint and arena.era==1 and game.audio.music_key=="1/music_menu","Exit restores pilot era and regular checkpoint")
	game.select_practice_boss(9)
	game.start_practice()
	arena._physics_process(dt)
	win(game)
	verify(game.state=="practice_result" and game.run.rush_index== -1 and game.menu_title.text=="Boss defeated","Single-boss practice remains independent after a rush")
	verify(game.run.rush_splits.is_empty() and game.run.rush_targets.is_empty() and not game.hud.pace.visible,"Single practice has no split panel or PB targets")
	game.show_title()
	verify(unchanged(game,expected,primary,backup),"Rush wins, loss, retries, pause exit and single practice preserve both files and all progression")
	game.audio.reset()
	game.audio.volume=0
	await create_timer(0.5).timeout

func run_tests() -> void:
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.volume=0
	game.profile=Profile.new(); game.arena.profile=game.profile; game.profile.path=SAVE
	game.profile.levels=[4,3,2]; game.profile.bits=12345; game.profile.record=90; game.profile.highest_era=2
	game.profile.settled=["normal-run:19:normal"]; game.profile.settings.volume=0
	var regular := RunState.new(); regular.wave=20; regular.kind="regular"; regular.run_id="normal-run"; regular.seed_value=4242
	regular.rail=2; regular.entry_x=112; regular.health=73; regular.score=4400; regular.pulse_cooldown=8; regular.last_portal=17
	game.profile.checkpoint=regular.checkpoint()
	verify(game.profile.save() and game.profile.save(),"create regular checkpoint and valid backup for isolation checks")
	var expected: String=JSON.stringify(game.profile.data())
	var primary: PackedByteArray=FileAccess.get_file_as_bytes(SAVE); var backup: PackedByteArray=FileAccess.get_file_as_bytes(SAVE+".bak")
	var checkpoint: Dictionary=game.profile.checkpoint.duplicate(true)
	game.show_title(); await process_frame; await process_frame
	find_button(game,"Boss practice").grab_focus(); await press_key(KEY_ENTER)
	await process_frame; await process_frame
	verify(game.state=="practice_menu" and root.gui_get_focus_owner() is Button,"keyboard opens focused boss practice menu from title")
	verify(find_button(game,"Swarm Mother")!=null and find_button(game,"Prism Warden")!=null and find_button(game,"Scrap Colossus")!=null,"all implemented bosses available without run unlocks")
	verify(game.title_art.screen=="practice_menu" and game.title_art.visible and not game.menu_scroll.get_v_scroll_bar().visible,"Boss selector and Back fit on the arcade screen")
	await press_key(KEY_DOWN)
	verify(game.pilot_art.boss==9 and game.practice_boss==8,"Focus previews the Warden before committing the selection")
	await press_key(KEY_ENTER)
	verify(game.state=="practice_setup" and game.practice_boss==9 and game.practice_wave==20,"keyboard selects Warden and its default strength")
	verify(game.menu_box.get_child(1).text.contains("Hull 4 / Weapons 3 / Chaos Core 2"),"setup displays actual owned build")
	verify(game.presentation_era()==2,"Auto starts practice with the latest earned era")
	# The setup screen defers Start focus until the new controls have been laid out.
	await process_frame; await process_frame
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	await press_pad(JOY_BUTTON_DPAD_DOWN)
	verify(root.gui_get_focus_owner()==find_button(game,"Era"),"Controller reaches Era from Start")
	await press_pad(JOY_BUTTON_A)
	verify(game.presentation_era()==0 and game.profile.display_era()==2 and game.pilot_art.boss_era==0,"Confirm wraps the last earned era to Monochrome and skips locked ones")
	find_button(game,"Strength").pressed.emit()
	verify(game.practice_wave==30,"strength control cycles to next preset")
	find_button(game,"Starting rail").pressed.emit()
	verify(game.title_art.screen=="practice_setup" and not game.pilot_art.briefing and game.pilot_art.boss==9,"Practice setup keeps its selected boss portrait")
	verify(game.practice_rail==1,"rail control selects another starting orientation")
	await process_frame; await process_frame
	await press_pad(JOY_BUTTON_DPAD_UP); await press_pad(JOY_BUTTON_DPAD_UP); await press_pad(JOY_BUTTON_A)
	verify(game.state=="combat" and game.run.practice and game.run.rail==1,"gamepad launches practice from focused Start control")
	game.arena._physics_process(1.0/60)
	verify(game.arena.boss_actor().kind==9 and game.run.wave==30,"chosen boss overrides random regular-boss selection")
	verify(game.arena.era==0 and game.hud.current_era==0 and game.audio.era==0 and game.audio.music_key.is_empty(),"Strength and rail changes retain the practice era and respect mute")
	verify(game.run.health==160 and game.arena.pulse_timer==0,"practice starts at full upgraded health with ready pulse")
	game.arena.fire(); var volley: float=0
	for shot: Dictionary in game.arena.shots: volley+=float(shot.damage)
	verify(game.arena.shots.size()==2 and is_equal_approx(volley,Rules.damage(game.profile.levels)),"practice cannon uses owned weapon rank and volley count")
	var pulse_target: Actor=game.arena.boss_actor(); var pulse_hp: float=pulse_target.hp
	game.arena.pulse_timer=0; game.arena.special()
	verify(is_equal_approx(pulse_hp-pulse_target.hp,Rules.pulse(game.profile.levels)*float(PrismWarden.DATA.shield_multiplier)),"practice pulse damage uses owned Core rank through normal boss shield")
	verify(game.arena.pulse_timer==Rules.cooldown(game.profile.levels),"practice pulse uses owned Chaos Core cooldown")
	verify(unchanged(game,expected,primary,backup),"menu, start, cannon and pulse leave progression and both files unchanged")
	game.update_hud(); await process_frame
	verify(game.hud.text.begins_with("PRACTICE") and game.flight_value.text.contains("Score    0"),"HUD clearly identifies practice and no rewards")
	verify(game.sidebar.get_rect().end.y<game.hint.position.y,"practice HUD fits above controls")
	# All bosses, every strength preset and all rails use the real fight and owned stats.
	for kind: int in Rules.PRACTICE_BOSSES:
		for wave: int in Rules.PRACTICE_WAVES:
			for rail: int in range(4):
				var boss: Actor=launch(game,kind,wave,rail)
				verify(boss.kind==kind and game.run.rail==rail and game.run.wave==wave and game.run.health==160 and is_equal_approx(boss.max_hp,float(Rules.DATA.enemy_health[kind])*(1+0.045*(wave-1))) and unchanged(game,expected,primary,backup),"isolated real boss/build/scale: kind %d wave %d rail %d"%[kind,wave,rail])
	# Mother and her escorts cannot generate transient or banked rewards.
	var mother: Actor=launch(game,8,100,2); game.arena.summon_escorts(mother)
	var escorts: int=game.arena.enemies.size()-1
	mother.boss_phase="open"; game.arena.damage_enemy(mother,100000000); game.arena._physics_process(1.0/60)
	verify(game.state=="combat" and game.run.practice and game.arena.targets_remaining()==escorts,"Mother practice requires surviving escorts after boss death")
	verify(game.run.score==0 and game.run.pending==0,"practice boss kill awards neither score nor pending Bits")
	for actor: Actor in game.arena.enemies.duplicate(): game.arena.damage_enemy(actor,100000000)
	verify(game.run.score==0 and game.run.pending==0,"practice escort kills also award no score or Bits")
	game.arena._physics_process(1.0/60)
	verify(game.state=="practice_result" and game.practice_won and game.run.wave==100,"practice win shows result instead of advancing waves or shop")
	verify(unchanged(game,expected,primary,backup),"Mother victory changes no Bits, records, ledger, checkpoint or files")
	var warden: Actor=launch(game,9,10,3); win(game)
	verify(game.state=="practice_result" and game.practice_won and game.run.score==0 and game.run.pending==0,"Warden practice wins are reward-free at chosen strength")
	verify(unchanged(game,expected,primary,backup),"Warden victory also preserves full profile and files")
	# Death through actual projectile collision must not clear the saved regular run.
	launch(game,9,20,0); game.run.health=1; game.arena.invulnerable=0
	game.arena.hostile.append({"pos":Vector2(game.arena.player_x,350),"vel":Vector2(0,180),"life":2.0})
	game.arena._physics_process(1.0/60)
	verify(game.state=="practice_result" and not game.practice_won and game.run.health==0,"real practice death shows session result")
	verify(game.title_art.screen=="practice_result" and game.result_values[2]=="0 / 160" and not game.pilot_art.visible,"Practice loss displays remaining hull and hides the portrait")
	verify(game.arena.enemies.is_empty() and game.arena.hostile.is_empty() and not game.arena.active,"death stops simulation and clears hazards immediately")
	verify(unchanged(game,expected,primary,backup),"practice death leaves regular checkpoint and progress untouched")
	# Retry uses full health/cooldown and can reproduce or reroll patterns explicitly.
	warden=launch(game,9,20,1); var seed_value: int=game.run.seed_value; var pattern: Array[Dictionary]=warden.attack.duplicate(true)
	win(game); await process_frame; await process_frame
	verify(game.title_art.screen=="practice_result" and game.menu_title.text=="Boss defeated" and not game.menu_scroll.get_v_scroll_bar().visible,"Victory results and all retry options fit")
	await press_key(KEY_ENTER)
	game.arena._physics_process(1.0/60); warden=game.arena.boss_actor()
	verify(game.run.practice and game.run.seed_value==seed_value and warden.attack==pattern,"focused keyboard Retry repeats the same attack pattern")
	verify(game.run.health==160 and game.arena.pulse_timer==0 and game.run.score==0,"retry restores full build health and ready pulse without score")
	game.finish_practice(false); find_button(game,"Retry new pattern").pressed.emit(); game.arena._physics_process(1.0/60)
	verify(game.run.seed_value!=seed_value and game.arena.boss_actor().attack!=pattern,"new-pattern retry chooses a fresh seeded fight")
	verify(game.arena.era==0 and game.audio.era==0 and game.hud.current_era==0,"Retries use the practice presentation")
	verify(unchanged(game,expected,primary,backup),"both retry routes are isolated from progression and disk")
	game.pause_game(); var elapsed: float=game.arena.elapsed
	game.arena.set_physics_process(true); await physics_frame; await physics_frame; game.arena.set_physics_process(false)
	verify(game.arena.elapsed==elapsed and find_button(game,"Exit practice")!=null and find_button(game,"Return to menu")==null,"practice pause freezes combat and offers a safe exit")
	find_button(game,"Exit practice").pressed.emit()
	verify(game.state=="practice_menu" and not game.run.practice and game.run.health==73 and game.arena.pulse_timer==8,"exiting practice restores the regular boundary in memory")
	verify(unchanged(game,expected,primary,backup),"pause exit writes nothing")
	verify(game.practice_era== -1 and game.arena.era==2 and game.audio.era==2,"Exit practice restores Auto")
	# Settings may save normally, but must never serialize the practice encounter.
	launch(game,8,100,1); game.pause_game(); game.show_settings("pause")
	game.profile.settings.auto_fire=true; game.save_settings()
	var disk := Profile.new(); disk.path=SAVE; disk.load_profile()
	verify(disk.checkpoint==JSON.parse_string(JSON.stringify(checkpoint)) and disk.bits==12345 and disk.record==90 and disk.settings.auto_fire,"settings persist while preserving the real run and progression")
	game.profile.path="res://builds/no-practice-settings/profile.json"; game.save_settings()
	verify(game.state=="save_error" and paused and game.run.practice,"practice settings save failure blocks safely")
	game.profile.path=SAVE
	for child: Node in game.menu_nodes():
		if child is Button: child.pressed.emit(); break
	verify(game.state=="settings" and game.run.practice and game.profile.checkpoint==checkpoint,"settings retry returns to practice without replacing checkpoint")
	game.settings_back(); find_button(game,"Exit practice").pressed.emit(); await press_key(KEY_ESCAPE)
	verify(game.state=="title" and not game.run.practice and find_button(game,"Continue boss encounter")!=null,"Back returns to title with regular Resume intact")
	game.resume_run(); game.arena._physics_process(1.0/60)
	verify(not game.run.practice and game.run.wave==20 and game.run.health==73 and game.run.score==4400 and game.run.rail==2 and game.arena.player_x==112,"normal Resume restores actual run after practice")
	# Reward guards end with practice; a normal boss kill still awards its real reward.
	game.arena.damage_enemy(game.arena.boss_actor(),100000000); game.arena._physics_process(1.0/60)
	verify(game.state=="shop" and game.run.wave==21 and game.profile.bits==12845 and game.run.score==5400,"regular run still earns boss Bits and score after practice")
	await check_eras(game)
	await check_rush(game)
	# A fresh player must not gain a resume slot or a save file by practicing.
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(EMPTY_SAVE+suffix): DirAccess.remove_absolute(EMPTY_SAVE+suffix)
	game.profile=Profile.new(); game.arena.profile=game.profile; game.profile.path=EMPTY_SAVE
	game.show_practice_setup()
	verify(find_button(game,"Era").disabled and find_button(game,"Era").focus_mode==Control.FOCUS_NONE,"A new pilot only has Monochrome")
	game.practice_era=6
	launch(game,8,10,0)
	verify(game.arena.era==0 and game.audio.era==0,"A stale selection cannot use an unearned era")
	win(game); game.show_title()
	verify(game.profile.checkpoint.is_empty() and not FileAccess.file_exists(EMPTY_SAVE) and find_button(game,"Continue boss encounter")==null,"fresh-profile practice creates no checkpoint or save file")
	game.practice_boss=9; game.practice_wave=20; game.start_practice(); game.arena._physics_process(1.0/60)
	# quit() returns synchronously before the SceneTree stops; inspect disk immediately.
	game.quit_game()
	verify(not FileAccess.file_exists(EMPTY_SAVE) and game.profile.checkpoint.is_empty(),"actual quit from practice performs no profile write")
	game.free()
	var report: String="%d boss-practice checks; %d failures\nOwned build, 80 boss/strength/rail combinations, 28 boss/era combinations, seven full rushes, no rewards, byte-identical saved runs, input, retries, settings and quit.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
