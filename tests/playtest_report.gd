extends SceneTree

const SAVE: String="res://builds/report-test-profile.json"
const REPORTS: String="res://builds/report-tests"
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

func press(event: InputEvent) -> void:
	event.pressed=true; Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func run_tests() -> void:
	# Bags contain each regular boss once; super slots consume no bag entries.
	var no_repeats: bool=true; var complete_bags: bool=true; var stable: bool=true
	var signatures: Dictionary={}
	for seed_value: int in range(128):
		var previous: int=10; var bag: Array[int]=[]; var signature: Array[int]=[]
		for wave: int in range(40,2001,10):
			if Rules.boss_after(wave)=="super": continue
			var boss: int=Rules.regular_boss(wave,seed_value)
			if boss==previous: no_repeats=false
			if boss!=Rules.regular_boss(wave,seed_value): stable=false
			bag.append(boss); signature.append(boss); previous=boss
			if bag.size()==3:
				bag.sort()
				if bag!=[8,9,10]: complete_bags=false
				bag.clear()
		signatures[str(signature)]=true
	verify(no_repeats,"128 seeds have no adjacent boss repeats, including introduction, bag and super-slot boundaries")
	verify(complete_bags,"every complete three-slot bag includes all regular bosses exactly once")
	verify(stable and signatures.size()>120,"boss bags reproduce exactly and vary between seeds")
	for wave: int in [10,20,30,90,100,110,190,200,210,999990,1000000]:
		verify(Rules.boss_after(wave)==("super" if wave%100==0 else "regular"),"scheduling remains correct at wave %d"%wave)
	verify(Rules.regular_boss(10,11)==8 and Rules.regular_boss(20,11)==9 and Rules.regular_boss(30,11)==10,"authored introductions are preserved")
	verify(Rules.regular_boss(999990,11) in [8,9,10],"late-wave selection remains bounded without replaying run history")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.volume=0
	verify(not game.reports.enabled,"headless suites do not silently record gameplay samples")
	game.profile=Profile.new(); game.arena.profile=game.profile; game.profile.path=SAVE
	game.reports=PlaytestReport.new(); game.reports.directory=REPORTS; game.reports.initialize(game.profile); game.reports.enabled=true; game.arena.reports=game.reports
	var recorder: PlaytestReport=game.reports
	verify(recorder.baseline.fresh_profile,"baseline identifies a fresh profile before play")
	game.new_run(); var seed_value: int=game.run.seed_value
	var plan: Array[Dictionary]=game.arena.plan.duplicate(true)
	game.arena._physics_process(0.5)
	verify(is_equal_approx(recorder.regular_seconds,0.5) and is_equal_approx(float(recorder.current.seconds),game.arena.elapsed),"report clock follows actual fixed-step simulation")
	game.arena.invulnerable=0; game.arena.hit_player(12,"Drone projectile")
	game.arena.hit_player(12,"Drone projectile")
	verify(recorder.current.hits==1 and recorder.current.damage["Drone projectile"]==12 and game.run.health==88,"only accepted damage is counted; invulnerability is excluded")
	game.arena.fire(); game.arena.special(); game.arena.special()
	verify(recorder.current.volleys==1 and recorder.current.pulses==1,"cannon and accepted pulse use are recorded")
	game.arena.spawn({"kind":0,"x":48.0}); game.arena.recycle_enemy(game.arena.enemies[-1])
	verify(recorder.current.returns==1,"returning targets contribute to pacing observations")
	game.pause_game(); var elapsed: float=recorder.regular_seconds
	game.arena.set_physics_process(true); await physics_frame; await physics_frame; game.arena.set_physics_process(false)
	verify(recorder.regular_seconds==elapsed,"pauses exclude report simulation time")
	var primary: PackedByteArray=FileAccess.get_file_as_bytes(SAVE)
	find_button(game,"Settings").pressed.emit()
	find_button(game,"Playtest reporting").pressed.emit(); await process_frame; await process_frame
	verify(game.state=="playtest_report" and paused and root.gui_get_focus_owner() is Button,"pause report has visible focus while combat stays paused")
	verify(FileAccess.get_file_as_bytes(SAVE)==primary,"viewing or writing reports does not touch the progression save")
	var back := InputEventKey.new(); back.keycode=KEY_ESCAPE; back.physical_keycode=KEY_ESCAPE
	await press(back)
	await press(back)
	verify(game.state=="pause" and paused,"keyboard Back returns to pause without resuming combat")
	game.unpause(); game.resume_run()
	verify(recorder.encounters[-1].outcome=="boundary_restart" and recorder.encounters[-1].health_end==88,"boundary restart closes a distinct attempt with its real remaining Hull")
	verify(game.run.seed_value==seed_value and game.arena.plan==plan,"reporting does not reroll gameplay plans")
	# Failed settlement remains pending in the report until Retry save succeeds.
	game.run.pending=17; game.profile.path="res://builds/no-report-save/profile.json"
	game.encounter_cleared()
	var row: Dictionary=recorder.encounters[-1]
	verify(game.state=="save_error" and not row.reward_committed and recorder.totals.banked_bits==0,"a failed save cannot appear as banked playtest income")
	game.profile.path=SAVE; find_button(game,"Retry save").pressed.emit()
	verify(row.reward_committed and row.banked_bits==29 and recorder.totals.banked_bits==29,"retry commits exactly the actual encounter reward")
	recorder.settlement(int(row.attempt),29,game.profile)
	verify(recorder.totals.banked_bits==29 and recorder.milestones.has("first_affordable_upgrade_seconds"),"settlement retry never duplicates report income and records affordability")
	game.show_title(); game.show_shop(true); var bits: int=game.profile.bits
	game.purchase(0,true)
	verify(recorder.purchases.size()==1 and recorder.purchases[0].cost==25 and recorder.purchases[0].rank==1 and game.profile.bits==bits-25,"successful permanent purchase records price, rank and remaining currency")
	game.purchase(1,true)
	verify(recorder.purchases.size()==1,"unaffordable purchases do not enter the report")
	game.profile.bits=100; game.profile.path="res://builds/no-report-save/profile.json"; game.purchase(1,true)
	verify(recorder.purchases.size()==1 and game.profile.levels[1]==0,"failed purchase saves produce no false purchase observation")
	game.profile.path=SAVE; game.profile.completed_boss_wave=10; game.profile.levels=[1,2,2]; game.profile.bits=1000; game.purchase(0,true)
	verify(recorder.milestones.has("era_1_unlock_seconds") and recorder.purchases[-1].rendered_era==1,"the first visible era unlock is timed after committed purchases")
	game.profile.levels[0]=1
	game.new_run(); game.arena._physics_process(0.1); game.arena.invulnerable=0; game.arena.hit_player(10000,"Diver contact")
	row=recorder.encounters[-1]
	verify(game.state=="death" and row.outcome=="died" and row.death_source=="Diver contact" and row.health_end==0,"death retains its damage source and resulting Hull")
	verify(row.damage["Diver contact"]==115 and recorder.totals.deaths==1,"overkill records only Hull actually lost")
	# Beam and projectile sources are supplied by real arena attack code.
	game.new_run(); game.run.wave=22; game.start_encounter(); game.arena.clear_transients()
	game.arena.spawn({"kind":7,"x":192.0,"y":100.0}); var lancer: Actor=game.arena.enemies[0]
	lancer.beam_phase="firing"; lancer.beam_x=192; lancer.beam_y=100; lancer.beam_timer=0.2
	game.arena.invulnerable=0; game.arena._physics_process(0.02)
	verify(recorder.current.damage.has("Lancer beam"),"Lancer's real beam records its attack source")
	game.arena.clear_transients(); game.arena.spawn({"kind":0,"x":192.0,"y":100.0}); game.arena.enemies[0].shot_timer=0
	game.arena._physics_process(0.02)
	verify(game.arena.hostile[0].source=="Fault projectile","ordinary shots carry their origin through travel")
	game.arena.clear_transients(); game.arena.hostile.append({"pos":Vector2(192,350),"vel":Vector2(0,180),"life":2.0,"source":"Swarm Mother projectile"})
	game.arena.invulnerable=0; game.arena._physics_process(0.02)
	verify(recorder.current.damage.has("Swarm Mother projectile"),"swept projectile collision retains the original attack source")
	# Practice remains separately timed and cannot change progression with reporting on.
	game.show_title(); primary=FileAccess.get_file_as_bytes(SAVE); var before: String=JSON.stringify(game.profile.data())
	game.practice_era=0; game.practice_boss=11; game.practice_wave=100; game.practice_rail=3; game.start_practice(); game.arena._physics_process(0.1)
	var regular_time: float=recorder.regular_seconds
	game.arena.invulnerable=0; game.arena.hit_player(5,"Chaos Engine beam / phase 3")
	game.arena.damage_enemy(game.arena.boss_actor(),10000000); game.arena._physics_process(0.02)
	row=recorder.encounters[-1]
	verify(game.state=="practice_result" and row.practice and row.boss=="Chaos Engine" and row.rail=="RIGHT" and row.outcome=="cleared","practice reports identify boss, strength, orientation and outcome")
	verify(row.era==0 and game.profile.display_era()==1,"Reports identify the practice era independently of the pilot")
	verify(recorder.regular_seconds==regular_time and recorder.practice_seconds>0 and row.banked_bits==0,"practice timing and rewards stay separate from regular runs")
	verify(FileAccess.get_file_as_bytes(SAVE)==primary and JSON.stringify(game.profile.data())==before,"recorded practice victory preserves the real save byte for byte")
	game.start_practice(true); game.arena._physics_process(0.02); var retry_seed: int=game.run.seed_value
	game.arena.invulnerable=0; game.arena.hit_player(10000,"Chaos Engine projectile / phase 1")
	verify(recorder.encounters[-1].seed==retry_seed and recorder.totals.practice_deaths==1 and recorder.totals.deaths==1,"practice retries and deaths form distinct samples without inflating run deaths")
	verify(FileAccess.get_file_as_bytes(SAVE)==primary,"practice death also leaves progression bytes intact")
	find_button(game,"Settings").pressed.emit()
	find_button(game,"Playtest reporting").pressed.emit(); await process_frame; await process_frame
	var confirm := InputEventJoypadButton.new(); confirm.button_index=JOY_BUTTON_A
	await press(confirm)
	await press(back)
	verify(game.state=="practice_result","gamepad confirms the focused report Back action")
	# Report storage failures are recoverable and cannot block a game save or reward.
	game.show_title(); game.new_run()
	var blocker: String=REPORTS.path_join("blocked-folder")
	var file := FileAccess.open(blocker,FileAccess.WRITE); file.store_string("blocker"); file.close()
	recorder.directory=blocker; game.encounter_cleared()
	verify(not recorder.error.is_empty() and game.state in ["combat","transition"] and game.profile.valid_file(SAVE),"report write failure leaves encounter progression and its save working")
	recorder.directory=REPORTS
	verify(recorder.flush() and recorder.error.is_empty(),"report output can recover without touching progression")
	var json_path: String=REPORTS.path_join(recorder.session_id+".json")
	var exported: Variant=JSON.parse_string(FileAccess.get_file_as_string(json_path))
	verify(exported is Dictionary and exported.report_version==1 and exported.totals==JSON.parse_string(JSON.stringify(recorder.totals)),"JSON report round-trips all cumulative counters")
	var readable: String=FileAccess.get_file_as_string(REPORTS.path_join(recorder.session_id+".txt"))
	verify(readable.contains("Diver contact") and readable.contains("Chaos Engine") and readable.contains("Purchases:"),"readable report includes deaths, bosses and purchases")
	game.show_title(); game.show_playtest_report(); game.toggle_playtest_reports()
	verify(not recorder.enabled and not game.profile.settings.playtest_reports,"recording toggle persists through the normal settings transaction")
	var loaded := Profile.new(); loaded.path=SAVE; loaded.load_profile()
	verify(not loaded.settings.playtest_reports,"recording preference survives reloading the save")
	var count: int=recorder.attempts; game.close_playtest_report(); game.new_run(); game.arena._physics_process(0.1)
	verify(recorder.attempts==count and recorder.current.is_empty(),"disabled recording creates no new attempts")
	var legacy: Dictionary=loaded.data().duplicate(true); legacy.settings.erase("playtest_reports")
	verify(loaded.valid(legacy),"legacy schema-1 settings remain compatible")
	legacy.settings.playtest_reports="yes"
	verify(not loaded.valid(legacy),"malformed recording settings are rejected")
	# Long sessions retain bounded detail while aggregate totals continue.
	recorder.enabled=true
	for i: int in range(PlaytestReport.LIMIT+5):
		recorder.start(game.run,game.profile,-1); recorder.tick(0.01)
		recorder.current.last_damage_source="Chaos Engine projectile / phase 3"; recorder.finish("died",0)
	verify(recorder.encounters.size()==PlaytestReport.LIMIT and recorder.totals.deaths>PlaytestReport.LIMIT,"long sessions cap detailed history without truncating aggregate outcomes")
	game.show_title(); game.show_playtest_report(); await process_frame; await process_frame
	verify(game.menu_box.get_minimum_size().y<=500,"long-session report overview and controls fit without keyboard-inaccessible text (%s)"%str(game.menu_box.get_minimum_size()))
	game.queue_free(); await process_frame
	var report: String="%d playtest/boss-bag checks; %d failures\n128 seeded boss sequences through wave 2000; real damage, pause/input, save retries, purchases, era timing, practice isolation, local files and storage recovery.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
