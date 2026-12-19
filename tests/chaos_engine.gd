extends SceneTree

const SAVE: String="res://builds/chaos-profile.json"
var checks: int=0
var failures: Array[String]=[]
var durations: Array[float]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func launch(game: Control, rail: int=0, wave: int=100) -> Actor:
	game.profile.settings.auto_fire=false; game.new_run()
	game.run.wave=wave; game.run.kind="super"; game.run.rail=rail; game.run.seed_value=4242+rail
	game.start_encounter(); game.arena._physics_process(1.0/60)
	return game.arena.boss_actor()

func release_directions() -> void:
	for action: String in ["move_left","move_right","move_up","move_down"]: Input.action_release(action)

func follow(game: Control, goal: float) -> void:
	release_directions()
	var diff: float=goal-game.arena.player_x
	if absf(diff)<2: return
	var screen: Vector2=Vector2(signf(diff),0).rotated(Rules.angle(game.run.rail))
	Input.action_press("move_right" if screen.x>0.5 else "move_left" if screen.x< -0.5 else "move_down" if screen.y>0.5 else "move_up")

func formation_gap(boss: Actor) -> float:
	var edges: Array[float]=[12.0]
	for shot: Dictionary in boss.attack: edges.append(float(shot.target.x))
	edges.append(372); edges.sort()
	var width: float=0; var center: float=192
	for i: int in range(edges.size()-1):
		if edges[i+1]-edges[i]>width: width=edges[i+1]-edges[i]; center=(edges[i]+edges[i+1])/2
	return center

func run_tests() -> void:
	var reproducible: bool=true; var geometry: bool=true; var signatures: Dictionary={}; var modes: Dictionary={}
	for seed_value: int in range(64):
		for stage: int in [1,2,3]:
			var a := Actor.new(); var b := Actor.new(); a.max_hp=800; b.max_hp=800
			ChaosEngine.initialize(a,seed_value,100); ChaosEngine.initialize(b,seed_value,100)
			a.engine_stage=stage; b.engine_stage=stage
			for cycle: int in range(8):
				ChaosEngine.prepare_attack(a,100); ChaosEngine.prepare_attack(b,100)
				if a.attack!=b.attack or a.engine_mode!=b.engine_mode: reproducible=false
				modes[str(stage)+a.engine_mode]=true; signatures[str(stage)+str(a.attack)]=true
				if a.boss_timer<1.5: geometry=false
				if a.engine_mode=="formation":
					var gap: float=formation_gap(a)
					if a.attack.size()>10 or a.attack.is_empty(): geometry=false
					for shot: Dictionary in a.attack:
						var time: float=(352-shot.pos.y)/shot.vel.y
						if not shot.vel.is_finite() or (shot.pos+shot.vel*time).distance_to(shot.target)>0.001 or absf(gap-shot.target.x)<40: geometry=false
				else:
					for band: Vector2 in ChaosEngine.bands(a):
						if band.x<12 or band.y>372 or band.x>=band.y: geometry=false
					for beam: Dictionary in a.attack:
						if beam.target_x<32 or beam.target_x>352: geometry=false
			a.free(); b.free()
	verify(reproducible and signatures.size()>1400,"1536 plans reproduce exactly with varied seeded layouts")
	verify(geometry and modes.size()==5,"all five stage/attack combinations keep bounded geometry, exact rays and safe gaps")
	verify(float(ChaosEngine.DATA.final_warning)*float(Rules.DATA.player_speed)>344,"even final warning permits crossing the whole player rail")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile.path=SAVE; game.audio.volume=0; game.profile.settings.volume=0; game.profile.levels=[0,0,0]
	game.set_physics_process(false); game.arena.set_physics_process(false)
	for rail: int in range(4):
		var boss: Actor=launch(game,rail)
		verify(boss.kind==11 and game.arena.enemies.size()==1 and boss.sprite.sprite_frames.get_frame_texture("idle",0).get_size()==Vector2(96,96),"single native-art super boss on rail %d"%rail)
		var hp: float=boss.hp; game.arena.damage_enemy(boss,40)
		verify(is_equal_approx(boss.hp,hp-40),"core always takes full cannon damage rail %d"%rail)
		game.arena.spawn({"kind":4,"x":192.0,"y":72.0}); hp=boss.hp; game.arena.damage_enemy(boss,40)
		verify(is_equal_approx(boss.hp,hp-40),"Guardian cannot protect Engine rail %d"%rail)
		game.arena.damage_enemy(game.arena.enemies[1],100000); game.run.pending=0; game.run.score=0
		for stage: int in [2,3]:
			boss.hp=boss.max_hp*(2.0/3 if stage==2 else 1.0/3)+1
			game.arena.hostile.append({"pos":Vector2(192,330),"vel":Vector2.ZERO,"life":5.0})
			game.arena.damage_enemy(boss,2)
			verify(boss.engine_stage==stage and boss.boss_phase=="transition" and boss.attack.is_empty() and game.arena.hostile.is_empty(),"threshold cancels outgoing attacks and projectiles rail %d stage %d"%[rail,stage])
			verify(game.run.pending==0 and game.run.score==0,"phase change awards nothing rail %d stage %d"%[rail,stage])
			game.update_hud(); await process_frame
			verify(game.sidebar.text.contains("PHASE %d"%stage) and game.boss_bar.visible and game.boss_bar.rotation==0,"upright health and phase label rail %d stage %d"%[rail,stage])
			verify(game.sidebar.get_rect().end.y<game.hint.position.y and game.hint.get_rect().end.y<=860,"phase HUD fits desktop rail %d stage %d"%[rail,stage])
			var health: float=game.run.health
			game.arena._physics_process(1.0)
			verify(game.run.health==health and boss.boss_phase=="transition","transition grants hazard-free announcement rail %d stage %d"%[rail,stage])
		# Test each attack at normal health using actual rotated rail input.
		for mode: String in ["formation","gate","lances"]:
			boss=launch(game,rail); boss.engine_stage=3; boss.hp=boss.max_hp/3
			while boss.engine_mode!=mode: ChaosEngine.prepare_attack(boss,100)
			game.arena.player_x=20 if rail%2==0 else 364; game.arena.movement_armed=true; game.arena.invulnerable=0
			var warned: Array[Dictionary]=boss.attack.duplicate(true); var gap: float=formation_gap(boss) if mode=="formation" else 192
			var ticks: int=0
			while boss.boss_phase=="warning" and ticks<200:
				var goal: float=gap if mode=="formation" else float(boss.attack[0].x) if mode=="gate" else (float(boss.attack[0].x)+float(boss.attack[1].x))/2
				follow(game,goal); game.arena._physics_process(1.0/60); ticks+=1
			verify(boss.attack==warned and game.run.health==100,"warning locks exact aim without damage rail %d %s"%[rail,mode])
			# Stop the next attack after this one so only the warned layout is tested.
			while ticks<290:
				if boss.boss_phase=="firing":
					follow(game,float(boss.attack[0].x) if mode=="gate" else (float(boss.attack[0].x)+float(boss.attack[1].x))/2)
				elif boss.boss_phase=="recovery": boss.boss_timer=10
				game.arena._physics_process(1.0/60); ticks+=1
			release_directions()
			verify(game.run.health==100 and game.arena.hostile.is_empty() and boss.boss_phase=="recovery","normal-health input avoids entire attack rail %d %s"%[rail,mode])
			ChaosEngine.prepare_attack(boss,100); var hp_before: float=boss.hp; game.arena.pulse_timer=0; game.arena.special()
			verify(is_equal_approx(boss.hp,hp_before-80) and boss.attack.is_empty() and boss.boss_phase=="recovery","pulse damages and interrupts warning rail %d %s"%[rail,mode])
			var timer: float=boss.boss_timer; game.arena.pulse_timer=0; game.arena.special()
			verify(boss.boss_timer==timer,"repeat pulse cannot extend recovery rail %d %s"%[rail,mode])
	# Active beam danger, swept collision, invulnerability, interruption and pause.
	var boss: Actor=launch(game); boss.engine_stage=2; ChaosEngine.prepare_attack(boss,100)
	boss.boss_phase="firing"; boss.boss_timer=2.4; game.arena.player_x=20; game.arena.invulnerable=0
	game.arena._physics_process(1.0/60); var health: float=game.run.health
	verify(health<100,"active beam wall damages unsafe player")
	game.arena._physics_process(1.0/60); verify(game.run.health==health,"beams respect invulnerability")
	var timer: float=boss.boss_timer; var layout: Array[Dictionary]=boss.attack.duplicate(true)
	game.arena.set_physics_process(true); game.pause_game(); await physics_frame; await physics_frame
	verify(boss.boss_timer==timer and boss.attack==layout,"pause freezes active super beam")
	game.arena.set_physics_process(false); game.unpause(); game.arena.special(); game.arena.invulnerable=0; game.arena._physics_process(1.0/60)
	verify(game.run.health==health and boss.attack.is_empty(),"pulse removes active beam collision immediately")
	var before: Array[Dictionary]=[{"x":100.0}]; var after: Array[Dictionary]=[{"x":200.0}]
	verify(PrismWarden.contact("lances",before,after,150,150),"shared swept geometry catches moving beam tunnelling")
	# Shot cap, cleanup and no pending attack backlog.
	boss=launch(game); boss.boss_timer=0
	for i: int in range(300): game.arena.hostile.append({"pos":Vector2(10,-100),"vel":Vector2.ZERO,"life":1.0})
	game.arena._physics_process(1.0/60)
	verify(game.arena.hostile.size()==300 and boss.boss_phase=="recovery","formation skips at projectile capacity without exceeding cap")
	game.arena.hostile.clear(); ChaosEngine.prepare_attack(boss,100); var count: int=boss.attack.size(); boss.boss_timer=0
	game.arena._physics_process(1.0/60); verify(game.arena.hostile.size()==count,"later formation fires normally without backlog")
	game.arena.damage_enemy(boss,1000000)
	verify(game.arena.hostile.is_empty() and game.arena.boss_actor()==null,"death clears every Engine-owned hazard")
	# Natural 100/200 introductions, boundary replay and atomic settlement retry.
	for wave: int in [100,200]:
		game.new_run(); game.run.wave=wave; game.encounter_cleared()
		verify(game.state=="boss_ready" and game.run.kind=="super" and game.pilot_art.mode=="boss" and game.pilot_art.boss==11,"normal wave %d opens Engine briefing"%wave)
		game.start_encounter(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
		var opening: Array[Dictionary]=boss.attack.duplicate(true); var hp: float=boss.max_hp
		game.arena.damage_enemy(boss,hp*0.7); game.resume_run(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
		verify(boss.kind==11 and boss.hp==hp and boss.engine_stage==1 and boss.attack==opening,"resume restarts same boundary and RNG at wave %d"%wave)
		var bits: int=game.profile.bits; var id: String=game.run.encounter_id()
		game.arena.damage_enemy(boss,1000000); game.profile.path="res://builds/no-chaos-save/profile.json"; game.arena._physics_process(1.0/60)
		verify(game.state=="save_error" and paused and game.profile.bits==bits+25*(10+2*wave),"failed super settlement blocks with correct reward wave %d"%wave)
		game.profile.path=SAVE
		for child: Node in game.menu_box.get_children():
			if child is Button: child.pressed.emit(); break
		verify(game.state=="shop" and game.run.wave==wave+1 and game.run.kind=="normal" and game.profile.bits==bits+25*(10+2*wave) and game.profile.settled.count(id)==1,"retry commits super once and continues wave %d"%(wave+1))
	# Health scales with wave, never with owned DPS.
	boss=launch(game); var base_hp: float=boss.max_hp; game.profile.levels[1]=100
	boss=launch(game); verify(boss.max_hp==base_hp,"purchased weapon power never changes super health")
	boss=launch(game,0,200); verify(boss.max_hp>base_hp,"later Engine encounters scale by wave")
	game.profile.levels=[0,0,0]
	# Practice uses real super HP, isolates disk state and restarts the same pattern.
	var snapshot: String=JSON.stringify(game.profile.data()); var primary: PackedByteArray=FileAccess.get_file_as_bytes(SAVE); var backup: PackedByteArray=FileAccess.get_file_as_bytes(SAVE+".bak")
	game.practice_boss=11; game.practice_wave=100; game.practice_rail=3; game.start_practice(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
	var opening: Array[Dictionary]=boss.attack.duplicate(true); var seed_value: int=game.run.seed_value
	verify(game.run.kind=="super" and boss.max_hp==base_hp,"practice defaults to actual wave-100 super stats")
	game.arena.damage_enemy(boss,1000000); game.arena._physics_process(1.0/60)
	verify(game.state=="practice_result" and game.practice_won and game.run.score==0 and game.run.pending==0 and JSON.stringify(game.profile.data())==snapshot and FileAccess.get_file_as_bytes(SAVE)==primary and FileAccess.get_file_as_bytes(SAVE+".bak")==backup,"Engine practice win has no profile or disk progression writes")
	game.start_practice(true); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
	verify(boss.engine_stage==1 and boss.hp==boss.max_hp and boss.attack==opening and game.run.seed_value==seed_value,"same-pattern retry resets health, phases and RNG")
	game.start_practice(); game.arena._physics_process(1.0/60)
	verify(game.run.seed_value!=seed_value and game.arena.boss_actor().attack!=opening,"new-pattern retry chooses different formation")
	game.arena.invulnerable=0; game.arena.hit_player(1000000)
	verify(game.state=="practice_result" and not game.practice_won and JSON.stringify(game.profile.data())==snapshot,"practice death preserves regular super checkpoint")
	game.show_title(); game.resume_run(); game.arena._physics_process(1.0/60)
	verify(not game.run.practice and game.run.wave==200 and game.arena.boss_actor().kind==11,"regular Engine resumes after practice")
	# Functional full fights use real cannon/pulse; raised Hull isolates completion.
	game.profile.levels=[100000,0,0]; game.practice_boss=11; game.practice_wave=100
	for rail: int in range(4):
		game.profile.highest_era=rail%2; game.practice_rail=rail; game.start_practice(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
		game.profile.settings.auto_fire=true; var ticks: int=0; var stages: Dictionary={}
		while game.arena.active and ticks<18000:
			stages[boss.engine_stage]=true
			game.arena.player_x=move_toward(game.arena.player_x,boss.position.x,230.0/60)
			if game.arena.pulse_timer<=0: game.arena.special()
			game.arena._physics_process(1.0/60); ticks+=1
		durations.append(ticks/60.0)
		verify(game.state=="practice_result" and game.practice_won and stages.size()==3 and game.run.score==0,"real cannon/pulse completes all three phases rail %d"%rail)
		verify(game.arena.high_water.x<=40 and game.arena.high_water.y<=200 and game.arena.high_water.z<=300,"full super fight respects all entity caps rail %d"%rail)
		await process_frame
	game.show_title(); game.queue_free(); await process_frame
	var report: String="%d Chaos Engine checks; %d failures\n1536 seeded plans, normal-health avoidance on every rail, phase cleanup, pulse, pause, 100/200 settlement, practice isolation and full fights.\nBase cannon/pulse, raised Hull completion: %s seconds.\n"%[checks,failures.size(),str(durations)]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
