extends SceneTree
var checks: int = 0
var failures: Array[String] = []
const SAVE: String = "res://builds/expansion-profile.json"
func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("run_tests")
func retry_button(game: Control) -> void:
	for child: Node in game.menu_box.get_children():
		if child is Button:
			child.pressed.emit(); return
func run_tests() -> void:
	for suffix: String in ["",".bak",".tmp",".bak.tmp"]:
		if FileAccess.file_exists(SAVE+suffix): DirAccess.remove_absolute(SAVE+suffix)
	var p := Profile.new(); p.path=SAVE; p.bits=100
	verify(p.save(),"first profile save")
	p.bits=120; verify(p.save(),"backup created")
	var broken := FileAccess.open(SAVE,FileAccess.WRITE); broken.store_string("{broken"); broken.close()
	var recovered := Profile.new(); recovered.path=SAVE; recovered.load_profile()
	verify(recovered.bits==100,"recover last valid backup")
	verify(recovered.save() and recovered.valid_file(SAVE+".bak"),"recovery save preserves good backup")
	# Simulate a backup destination failure; the primary must remain untouched.
	DirAccess.make_dir_absolute(SAVE+".bak.tmp")
	recovered.bits=150
	verify(not recovered.save(),"backup failure propagates")
	var disk := Profile.new(); disk.path=SAVE; disk.load_profile()
	verify(disk.bits==100,"backup failure preserves primary")
	DirAccess.remove_absolute(SAVE+".bak.tmp")
	var run := RunState.new(); run.run_id="atomic-hull"; run.health=60
	recovered.checkpoint=run.checkpoint(); recovered.bits=100
	verify(recovered.buy(0),"hull purchase commits")
	disk.load_profile()
	verify(disk.bits==75 and int(disk.levels[0])==1 and disk.checkpoint.health==75,"hull health and upgrade persist together")
	var bad_path: String="res://builds/missing-save-directory/profile.json"
	recovered.path=bad_path
	verify(not recovered.buy(0) and recovered.bits==75 and int(recovered.levels[0])==1 and recovered.checkpoint.health==75,"failed purchase rolls back checkpoint as well")
	# Save-error UI must hold progression and retry only the pending write.
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.audio.volume=0; game.profile=Profile.new(); game.arena.profile=game.profile
	game.profile.settings.volume=0
	game.profile.path=bad_path; game.new_run(); game.arena.set_physics_process(false)
	verify(game.state=="save_error" and paused and not game.arena.active,"failed launch blocks combat")
	# Use the actual focused retry Control while the simulation is paused.
	await process_frame; await process_frame
	verify(root.gui_get_focus_owner() is Button,"save error gives retry visible UI focus")
	game.profile.path=SAVE
	var key := InputEventKey.new(); key.keycode=KEY_ENTER; key.physical_keycode=KEY_ENTER; key.pressed=true
	Input.parse_input_event(key); await process_frame; await process_frame
	key=key.duplicate(); key.pressed=false; Input.parse_input_event(key); await process_frame
	verify(game.state=="combat" and not paused and game.arena.active,"retry starts saved encounter")
	game.run.wave=10; game.run.kind="normal"; game.run.pending=8
	var id: String=game.run.encounter_id()
	game.profile.path=bad_path; game.encounter_cleared()
	var bits: int=game.profile.bits
	verify(game.state=="save_error" and game.run.kind=="regular" and not game.arena.active,"failed settlement blocks pending boss")
	game.profile.path=SAVE; retry_button(game)
	verify(game.state=="boss_ready" and game.profile.bits==bits and game.profile.settled.count(id)==1,"retry does not duplicate reward")
	disk.load_profile()
	verify(disk.checkpoint.kind=="regular" and disk.bits==bits,"reward and pending boss saved together")
	game.run.wave=11; game.run.kind="normal"; game.run.last_portal=10
	game.start_encounter(); game.run.pending=4; game.profile.path=bad_path; game.encounter_cleared()
	bits=game.profile.bits; game.profile.path=SAVE; retry_button(game)
	verify(game.run.wave==12 and game.state=="combat" and game.profile.bits==bits,"normal clear retry advances once")
	game.profile.path=bad_path; game.on_death()
	verify(game.state=="save_error" and paused,"death checkpoint removal waits for save")
	game.profile.path=SAVE; retry_button(game)
	verify(game.state=="death" and not paused and game.profile.checkpoint.is_empty(),"death save retry resumes death screen")
	game.show_settings("title"); game.profile.path=bad_path; game.save_settings()
	verify(game.state=="save_error","settings cannot bypass failed save")
	game.profile.path=SAVE; retry_button(game)
	verify(game.state=="settings" and not paused,"settings retry returns to settings")
	game.new_run(); game.pause_game(); game.show_settings("pause"); game.profile.path=bad_path; game.save_settings()
	game.profile.path=SAVE; retry_button(game); game.settings_back(); game.unpause()
	verify(game.state=="combat" and game.arena.active and not paused,"settings retry preserves paused combat activity")
	game.profile.path=bad_path; game.restore_controls(); game.profile.path=SAVE; retry_button(game)
	verify(game.state=="combat" and game.arena.active and not game.menu.visible,"restore-controls retry restores combat and hides error panel")
	game.run.wave=6; game.run.last_portal=-5; game.run.rail=0
	var choice: Dictionary=game.portal_choice()
	game.profile.path=bad_path; game.offer_or_continue()
	verify(game.state=="save_error" and not game.arena.active,"failed automatic shift blocks until checkpoint is saved")
	game.profile.path=SAVE; retry_button(game)
	verify(game.state=="transition" and not game.menu.visible and game.run.rail==int(choice.rail),"shift save retry animates the committed random rail")
	game.profile.path=bad_path; game.open_portal(2,123)
	verify(game.state=="save_error" and game.run.rail==2,"failed destination checkpoint waits before animation")
	game.profile.path=SAVE; retry_button(game); game._physics_process(1.3)
	verify(game.state=="combat" and game.run.rail==2 and game.arena.player_x==123 and game.arena.active,"shift retry preserves destination and position")
	game.show_title(); game.profile.path=bad_path; game.restore_controls(); game.profile.path=SAVE; retry_button(game)
	verify(game.state=="title" and game.menu.visible and game.menu_box.get_child_count()>3,"restore-controls retry rebuilds title menu")
	game.show_title(); game.profile.path=bad_path; game.quit_game()
	verify(game.state=="save_error" and paused,"failed quit stays in game")
	# Avoid calling the successful quit continuation in the test process.
	paused=false; game.state="title"; game.profile.path=SAVE
	# Sample generated plans and every entrance at both ordinary and late waves.
	var families: Dictionary={}
	var plans_ok: bool=true
	var paths_ok: bool=true
	for seed_value: int in range(8):
		var previous: String=""
		for wave: int in range(11,151):
			var plan: Array[Dictionary]=Rules.plan(wave,seed_value)
			var family: String=str(plan[0].path); families[family]=true
			if family==previous or plan!=Rules.plan(wave,seed_value): plans_ok=false
			previous=family
			var threat: int=0; var guardians: int=0; var splitters: int=0; var last_delay: float=-1
			for spec: Dictionary in plan:
				threat+=int(Rules.DATA.director.threat_costs[int(spec.kind)])
				if int(spec.kind)==4: guardians+=1
				if int(spec.kind)==5: splitters+=1
				if float(spec.delay)<last_delay: plans_ok=false
				last_delay=float(spec.delay)
				for age: float in [0.0,0.5,2.0,5.0,10.0,30.0]:
					var pos: Vector2=WaveDirector.position_at(spec,age,24)
					if not pos.is_finite() or pos.x<20 or pos.x>364 or absf(pos.x-float(spec.gap))<52: paths_ok=false
			if plan.size()>40 or threat>WaveDirector.budget(wave) or guardians>2 or splitters>2: plans_ok=false
			if wave==11 and guardians!=0: plans_ok=false
			if wave<16 and splitters!=0: plans_ok=false
			if wave==16 and int(plan[0].kind)!=5: plans_ok=false
			if wave==12 and int(plan[0].kind)!=4: plans_ok=false
	verify(plans_ok,"1120 plans: deterministic, budgeted, sorted, no adjacent entrance repeats, guardian/splitter introduction and caps")
	verify(paths_ok and families.size()==6,"all six paths preserve shared safe lane and bounds")
	verify(Rules.plan(23,1)!=Rules.plan(23,2),"seed changes generated content")
	for wave: int in [1000,10000,1000000]:
		var late: Array[Dictionary]=Rules.plan(wave,42)
		verify(late.size()<=40 and float(late[-1].delay)<32 and WaveDirector.budget(wave)==160,"late generation bounded at %d"%wave)
	# Verify Guardian mechanics through combat on every rail, including no stacking.
	for rail: int in range(4):
		game.run.rail=rail; game.run.wave=12; game.run.kind="normal"; game.start_encounter()
		game.arena.clear_transients()
		game.arena.spawn({"kind":4,"x":100.0}); game.arena.spawn({"kind":0,"x":130.0})
		game.arena.spawn({"kind":4,"x":160.0})
		var guardian: Actor=game.arena.enemies[0]; var drone: Actor=game.arena.enemies[1]; var second: Actor=game.arena.enemies[2]
		guardian.position.y=100; drone.position.y=100; second.position.y=100
		var hp: float=drone.hp
		game.arena.damage_enemy(drone,10)
		verify(is_equal_approx(drone.hp,hp-3.5),"guardian protection does not stack rail %d"%rail)
		hp=guardian.hp; game.arena.damage_enemy(guardian,10)
		verify(is_equal_approx(guardian.hp,hp-10),"guardian never protects another guardian rail %d"%rail)
		game.arena.damage_enemy(guardian,10000); game.arena.damage_enemy(second,10000)
		hp=drone.hp; game.arena.damage_enemy(drone,10)
		verify(is_equal_approx(drone.hp,hp-10),"killing guardians removes shield immediately rail %d"%rail)
	game.profile.levels[0]=100000 # Test-only health capacity; cannon and pulse remain unchanged.
	# With no shooting, every generated target must remain part of its wave.
	var encounters_ok: bool=true
	for rail: int in range(4):
		for wave: int in range(11,17):
			game.run.rail=rail; game.run.wave=wave; game.run.kind="normal"; game.run.health=1000000
			game.profile.settings.auto_fire=false; game.start_encounter()
			var count: int=game.arena.plan.size()
			for tick: int in range(3600): game.arena._physics_process(1.0/60)
			var has_returns: bool=false
			for enemy: Actor in game.arena.enemies:
				if enemy.passes>0: has_returns=true
			if not game.arena.active or game.run.wave!=wave or game.arena.targets_remaining()!=count or game.run.pending!=0 or not has_returns: encounters_ok=false
			await process_frame
	verify(encounters_ok,"24 no-fire encounters retain all targets and cannot clear through escapes")
	var combat_ok: bool=true
	var kills: int=0
	for rail: int in range(4):
		for wave: int in range(11,17):
			game.run.rail=rail; game.run.wave=wave; game.run.kind="normal"; game.run.health=1000000
			game.run.last_portal=wave; game.profile.settings.auto_fire=true; game.start_encounter()
			var score_before: int=game.run.score
			var ticks: int=0
			while game.run.wave==wave and game.arena.active and ticks<6000:
				if not game.arena.enemies.is_empty():
					var target: Actor=game.arena.enemies[0]
					for enemy: Actor in game.arena.enemies:
						if enemy.kind==4: target=enemy; break
					game.arena.player_x=move_toward(game.arena.player_x,target.position.x,230.0/60)
				if game.arena.enemies.size()>3 and game.arena.pulse_timer<=0: game.arena.special()
				game.arena._physics_process(1.0/60); ticks+=1
			if game.run.wave!=wave+1 or game.run.score<=score_before: combat_ok=false
			kills+=game.run.score-score_before
			await process_frame
	verify(combat_ok and kills>0,"24 cannon/pulse encounters finish across all rails and entrance families (test health raised)")
	verify(game.arena.high_water.x<=40 and game.arena.high_water.y<=200 and game.arena.high_water.z<=300,"generated combat retains all entity caps")
	game.queue_free(); await process_frame
	var report: String="%d expansion checks; %d failures\n1120 sampled plans; 24 no-fire retention and 24 cannon/pulse encounters on all rails.\nTest health raised: functional completion, not balance validation.\nBackup write failure is deliberately injected; its engine diagnostic is expected.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
