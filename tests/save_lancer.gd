extends SceneTree

const SAVE: String = "res://builds/save-lancer-profile.json"
var checks: int = 0
var failures: Array[String] = []

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value:
		failures.append(message)
		printerr("FAIL: "+message)

func write_text(path: String, value: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(value)
	file.close()

func _initialize() -> void:
	call_deferred("run_tests")

func setup_lancer(game: Control, rail: int) -> Actor:
	game.new_run()
	game.run.wave=22; game.run.rail=rail
	game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
	game.arena.player_x=128; game.arena.invulnerable=0
	game.arena.spawn({"kind":7,"x":128.0,"y":100.0,"path":"sine","gap":284.0})
	var enemy: Actor=game.arena.enemies[0]
	enemy.shot_timer=0
	game.arena._physics_process(1.0/60)
	return enemy

func run_tests() -> void:
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(SAVE+suffix): DirAccess.remove_absolute(SAVE+suffix)
	var p := Profile.new(); p.path=SAVE
	var run := RunState.new(); run.run_id="validation"
	var base: Dictionary=p.data().duplicate(true)
	base.checkpoint=run.checkpoint()
	verify(p.valid(base),"existing schema-1 checkpoint remains valid")
	var legacy: Dictionary=base.duplicate(true)
	legacy.checkpoint.erase("last_portal"); legacy.checkpoint.erase("pulse_cooldown"); legacy.checkpoint.erase("entry_x")
	verify(p.valid(legacy),"older schema-1 optional fields retain defaults")
	for pair: Array in [["wave",1.5],["rail",0.5],["rail",{}],["seed",1.5],["score",2.5],["health",101],["health",INF],["pulse_cooldown",-1],["pulse_cooldown",INF],["pulse_cooldown",31],["last_portal",{}],["last_portal",1.5],["last_portal",2],["entry_x",INF],["entry_x",19],["entry_x",365]]:
		var bad: Dictionary=base.duplicate(true)
		bad.checkpoint[pair[0]]=pair[1]
		verify(not p.valid(bad),"reject checkpoint %s=%s"%[str(pair[0]),str(pair[1])])
	for version: Variant in [{},"1",1.5,null]:
		var bad: Dictionary=base.duplicate(true); bad.version=version
		verify(not p.valid(bad),"reject malformed schema version %s"%str(version))
	var bad_bindings: Array=[{"unknown":[{"type":"key","code":65}]},{"fire":[]},{"fire":[{"type":"axis","code":0,"value":0}]},{"fire":[{"type":"button","code":1.5}]}]
	for bindings: Dictionary in bad_bindings:
		var bad: Dictionary=base.duplicate(true); bad.settings.bindings=bindings
		verify(not p.valid(bad),"reject invalid saved bindings %s"%str(bindings))
	# Loading an unsupported primary must not downgrade to its valid older backup.
	var future: Dictionary=base.duplicate(true); future.version=2; future.bits=500
	var original: String=JSON.stringify(future)
	write_text(SAVE,original); write_text(SAVE+".bak",JSON.stringify(base))
	p.load_profile()
	verify(p.load_blocked and not p.save(),"unsupported primary blocks writes despite a valid older backup")
	verify(FileAccess.get_file_as_string(SAVE)==original and not FileAccess.file_exists(SAVE+".tmp"),"unsupported profile remains byte-for-byte intact")
	p.bits=100
	verify(not p.buy(0) and p.bits==100 and p.levels==[0,0,0],"blocked purchase rolls back")
	# Both damaged files remain intact. Retry can load a repaired profile.
	write_text(SAVE,"{broken primary"); write_text(SAVE+".bak","{broken backup")
	p.load_profile()
	verify(p.load_blocked and not p.save(),"unrecoverable corruption blocks writes")
	verify(FileAccess.get_file_as_string(SAVE)=="{broken primary" and FileAccess.get_file_as_string(SAVE+".bak")=="{broken backup","both rejected files are preserved")
	var game: Control=load("res://scenes/main.tscn").instantiate()
	root.add_child(game); await process_frame
	game.profile=p; game.arena.profile=p; game.audio.volume=0
	game.show_title(); await process_frame; await process_frame
	verify(game.state=="profile_recovery" and not game.arena.active and root.gui_get_focus_owner() is Button,"failed load gives focused recovery screen and stops gameplay")
	var f10 := InputEventKey.new(); f10.keycode=KEY_F10; f10.physical_keycode=KEY_F10; f10.pressed=true
	Input.parse_input_event(f10); await process_frame
	f10=f10.duplicate(); f10.pressed=false; Input.parse_input_event(f10)
	verify(game.state=="profile_recovery" and FileAccess.get_file_as_string(SAVE)=="{broken primary","F10 cannot bypass failed-load protection")
	base.bits=75; write_text(SAVE,JSON.stringify(base))
	var enter := InputEventKey.new(); enter.keycode=KEY_ENTER; enter.physical_keycode=KEY_ENTER; enter.pressed=true
	Input.parse_input_event(enter); await process_frame; await process_frame
	enter=enter.duplicate(); enter.pressed=false; Input.parse_input_event(enter); await process_frame
	verify(game.state=="title" and not p.load_blocked and p.bits==75,"focused Retry load reads repaired profile")
	# A recoverable primary is archived before replacement, preserving the backup.
	write_text(SAVE,"{recoverable primary"); write_text(SAVE+".bak",JSON.stringify(base))
	p.load_profile()
	verify(not p.load_blocked and p.bits==75 and p.save(),"valid backup permits recovery save")
	verify(not p.rejected_copy.is_empty() and FileAccess.get_file_as_string(p.rejected_copy)=="{recoverable primary","rejected primary is archived without changing its bytes")
	verify(p.valid_file(SAVE) and p.valid_file(SAVE+".bak"),"recovered primary and last known good backup stay valid")
	# Numeric ranges protect every field consumed by RunState.restore.
	var restored := RunState.new(); restored.restore(legacy.checkpoint)
	verify(restored.wave==1 and restored.last_portal==-5 and restored.pulse_cooldown==0 and restored.entry_x==192,"legacy checkpoint safely restores")
	game.set_physics_process(false); game.arena.set_physics_process(false)
	game.profile.settings.auto_fire=false; game.profile.settings.volume=0; game.audio.volume=0
	for rail: int in range(4):
		var enemy: Actor=setup_lancer(game,rail)
		var lane_x: float=enemy.beam_x; var origin: Vector2=enemy.position
		var health: float=game.run.health
		verify(enemy.beam_phase=="warning" and enemy.beam_timer>=0.8,"beam begins with visible windup rail %d"%rail)
		for tick: int in range(59): game.arena._physics_process(1.0/60)
		verify(enemy.beam_phase=="warning" and enemy.position==origin and enemy.beam_x==lane_x and game.run.health==health,"warning locks lane and cannot damage rail %d"%rail)
		for tick: int in range(2): game.arena._physics_process(1.0/60)
		verify(enemy.beam_phase=="firing" and game.run.health<health,"marked beam damages player in lane rail %d"%rail)
		var damaged: float=game.run.health
		for tick: int in range(20): game.arena._physics_process(1.0/60)
		verify(game.run.health==damaged and enemy.beam_phase=="idle" and game.arena.hostile.is_empty(),"beam hits once and ends without ordinary bullets rail %d"%rail)
		# Escape using the actual screen-space input transform before ignition.
		enemy=setup_lancer(game,rail); health=game.run.health
		var screen_direction: Vector2=Vector2.RIGHT.rotated(Rules.angle(rail))
		var action: String="move_right" if screen_direction.x>0.5 else "move_left" if screen_direction.x< -0.5 else "move_down" if screen_direction.y>0.5 else "move_up"
		Input.action_press(action)
		for tick: int in range(12): game.arena._physics_process(1.0/60)
		Input.action_release(action)
		for tick: int in range(70): game.arena._physics_process(1.0/60)
		verify(game.run.health==health and absf(game.arena.player_x-enemy.beam_x)>30,"player can escape marked lane with rail controls rail %d"%rail)
		# An actual pause must freeze windup before physics is manually resumed.
		enemy=setup_lancer(game,rail)
		var timer: float=enemy.beam_timer
		game.arena.set_physics_process(true); game.pause_game()
		await physics_frame; await physics_frame
		verify(enemy.beam_timer==timer and game.state=="pause","pause freezes beam warning rail %d"%rail)
		game.arena.set_physics_process(false); game.unpause()
		# Leave the Lancer alive through pulse, proving cancellation is independent of a kill.
		enemy.hp=1000; game.arena.pulse_timer=0; game.arena.special()
		verify(enemy in game.arena.enemies and enemy.beam_phase=="idle" and enemy.shot_timer>1,"pulse cancels surviving Lancer windup rail %d"%rail)
		enemy.beam_phase="firing"; enemy.beam_timer=0.25; game.arena.pulse_timer=0; game.arena.special()
		verify(enemy.beam_phase=="idle","pulse also cancels active beam rail %d"%rail)
		game.arena.spawn({"kind":4,"x":enemy.position.x,"y":enemy.position.y})
		var guardian: Actor=game.arena.enemies[-1]
		var shielded_hp: float=enemy.hp
		game.arena.damage_enemy(enemy,10)
		verify(is_equal_approx(enemy.hp,shielded_hp-3.5),"Guardian shields Lancer without changing its attack rail %d"%rail)
		game.arena.damage_enemy(guardian,10000)
		# Recycling clears attack state and retains the damaged target.
		var hp: float=enemy.hp
		game.arena.recycle_enemy(enemy)
		verify(enemy.hp==hp and enemy.beam_phase=="idle" and enemy.position.y==-20,"missed Lancer returns without healing or stale attack rail %d"%rail)
		game.arena.damage_enemy(enemy,10000)
		verify(game.arena.targets_remaining()==0,"destroying Lancer removes its attack and last target rail %d"%rail)
	# Generated mixes preserve caps, safe space and reproducibility across seeds.
	var plans_ok: bool=true; var combinations: bool=false
	for seed_value: int in range(16):
		for wave: int in range(11,121):
			var plan: Array[Dictionary]=Rules.plan(wave,seed_value)
			var count: int=0; var guardian: bool=false; var splitter: bool=false; var threat: int=0
			for spec: Dictionary in plan:
				threat+=int(Rules.DATA.director.threat_costs[int(spec.kind)])
				if int(spec.kind)==4: guardian=true
				if int(spec.kind)==5: splitter=true
				if int(spec.kind)==7:
					count+=1
					for age: float in [0.0,2.0,5.0,10.0]:
						var pos: Vector2=WaveDirector.position_at(spec,age,18)
						if absf(pos.x-float(spec.gap))<float(Rules.DATA.lancer.width)/2+40: plans_ok=false
			if count>2 or (wave<22 and count>0) or (wave==22 and int(plan[0].kind)!=7): plans_ok=false
			if plan.size()>40 or threat>WaveDirector.budget(wave) or plan!=Rules.plan(wave,seed_value): plans_ok=false
			if count>0 and guardian and splitter: combinations=true
	verify(plans_ok and combinations,"1760 seeded mixes: Lancer introduction, cap, budget, safe lane, Guardian/Splitter combinations")
	verify((float(Rules.DATA.lancer.width)+18)/float(Rules.DATA.player_speed)<float(Rules.DATA.lancer.windup),"escape time across beam and player width fits windup")
	# Complete mixed generated encounters through the actual arena and settlement.
	game.profile.levels[0]=100000 # Test health capacity only; base cannon and pulse.
	var retention_ok: bool=true; var combat_ok: bool=true
	for rail: int in range(4):
		for wave: int in range(22,28):
			game.new_run(); game.run.seed_value=4242; game.run.wave=wave; game.run.rail=rail
			game.run.last_portal=wave; game.profile.settings.auto_fire=false; game.start_encounter()
			var count: int=game.arena.plan.size()
			for tick: int in range(3600): game.arena._physics_process(1.0/60)
			if not game.arena.active or game.run.wave!=wave or game.arena.targets_remaining()!=count or game.run.pending!=0: retention_ok=false
			game.profile.settings.auto_fire=true
			var ticks: int=0
			while game.run.wave==wave and game.arena.active and ticks<9000:
				if not game.arena.enemies.is_empty():
					var target: Actor=game.arena.enemies[0]
					for enemy: Actor in game.arena.enemies:
						if enemy.kind==4: target=enemy; break
					game.arena.player_x=move_toward(game.arena.player_x,target.position.x,230.0/60)
				if game.arena.enemies.size()>3 and game.arena.pulse_timer<=0: game.arena.special()
				game.arena._physics_process(1.0/60); ticks+=1
			if game.run.wave!=wave+1 or game.state=="save_error": combat_ok=false
			await process_frame
	verify(retention_ok,"24 Lancer-era no-fire encounters retain every target on all rails")
	verify(combat_ok,"24 Lancer-era cannon/pulse encounters settle and save on all rails (test health raised)")
	verify(game.arena.high_water.x<=40 and game.arena.high_water.y<=200 and game.arena.high_water.z<=300,"mixed combat retains all entity caps")
	game.queue_free(); await process_frame
	var report: String="%d save/Lancer checks; %d failures\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
