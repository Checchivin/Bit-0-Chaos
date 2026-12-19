extends SceneTree

const SAVE: String="res://builds/prism-profile.json"
var checks: int=0
var failures: Array[String]=[]
var durations: Array[float]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func start_boss(game: Control, rail: int, mode: String="") -> Actor:
	game.profile.settings.auto_fire=false; game.new_run()
	game.run.wave=20; game.run.kind="regular"; game.run.rail=rail; game.run.seed_value=4242+rail
	game.start_encounter(); game.arena._physics_process(1.0/60)
	var boss: Actor=game.arena.boss_actor()
	while not mode.is_empty() and boss.prism_mode!=mode: PrismWarden.prepare_attack(boss)
	return boss

func release_directions() -> void:
	for action: String in ["move_left","move_right","move_up","move_down"]: Input.action_release(action)

func follow_gap(game: Control, boss: Actor) -> void:
	release_directions()
	var goal: float=float(boss.attack[0].x) if boss.prism_mode=="gate" else (float(boss.attack[0].x)+float(boss.attack[1].x))/2
	var diff: float=goal-game.arena.player_x
	if absf(diff)<=1: return
	var screen: Vector2=Vector2(signf(diff),0).rotated(Rules.angle(game.run.rail))
	var action: String="move_right" if screen.x>0.5 else "move_left" if screen.x< -0.5 else "move_down" if screen.y>0.5 else "move_up"
	Input.action_press(action)

func run_tests() -> void:
	verify(Rules.regular_boss(10,1)==8 and Rules.regular_boss(20,1)==9,"Mother and Warden have guaranteed wave-10/20 introductions")
	var selection_ok: bool=true; var pool: Dictionary={}
	for seed_value: int in range(64):
		for wave: int in [40,50,90,110,190]:
			var selected: int=Rules.regular_boss(wave,seed_value); pool[selected]=true
			if selected not in [8,9,10] or selected!=Rules.regular_boss(wave,seed_value): selection_ok=false
	verify(selection_ok and pool.size()==3,"later regular milestones randomly select all three bosses reproducibly")
	var patterns: Dictionary={}; var modes: Dictionary={}; var generation_ok: bool=true
	for seed_value: int in range(64):
		var a := Actor.new(); var b := Actor.new()
		PrismWarden.initialize(a,seed_value,20); PrismWarden.initialize(b,seed_value,20)
		for attack: int in range(8):
			PrismWarden.prepare_attack(a); PrismWarden.prepare_attack(b)
			patterns[str(a.attack)]=true; modes[a.prism_mode]=true
			if a.attack!=b.attack or a.prism_mode!=b.prism_mode: generation_ok=false
			if a.prism_mode=="gate":
				var beam: Dictionary=a.attack[0]
				if beam.x<76 or beam.x>308 or beam.target_x<76 or beam.target_x>308 or absf(float(beam.x)-float(beam.target_x))<39: generation_ok=false
			else:
				for i: int in range(a.attack.size()):
					if a.attack[i].target_x<32 or a.attack[i].target_x>352: generation_ok=false
					if i>0 and float(a.attack[i].x)-float(a.attack[i-1].x)<52: generation_ok=false
			for band: Vector2 in PrismWarden.bands(a):
				if band.x<12 or band.y>372 or band.x>=band.y: generation_ok=false
		a.free(); b.free()
	verify(generation_ok and patterns.size()==512 and modes.size()==2,"512 distinct beam layouts are seeded, bounded, spaced and include both families")
	verify(float(PrismWarden.DATA.warning)*float(Rules.DATA.player_speed)>344,"warning gives enough time to cross the whole playable rail")
	verify(float(PrismWarden.DATA.gap_speed)<float(Rules.DATA.player_speed) and float(PrismWarden.DATA.lance_speed)<float(Rules.DATA.player_speed),"both moving gap families are slower than player travel")
	var before: Array[Dictionary]=[{"x":100.0}]; var after: Array[Dictionary]=[{"x":200.0}]
	verify(PrismWarden.contact("lances",before,after,150,150),"swept beam catches a stationary player between endpoints")
	verify(PrismWarden.contact("lances",before,before,50,150),"swept player cannot tunnel across a thin beam")
	verify(not PrismWarden.contact("gate",before,after,100,200),"player following moving gap remains safe")
	verify(PrismWarden.contact("gate",before,after,150,200),"entering gap from hazard still registers prior exposure")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile.path=SAVE; game.audio.volume=0; game.profile.settings.volume=0; game.profile.levels=[0,0,0]
	game.arena.set_physics_process(false); game.set_physics_process(false)
	for rail: int in range(4):
		for mode: String in ["gate","lances"]:
			var boss: Actor=start_boss(game,rail,mode)
			verify(boss.kind==9 and boss.sprite.sprite_frames.get_frame_texture("idle",0).get_size()==Vector2(96,96),"native Warden sprite loads rail %d %s"%[rail,mode])
			var hp: float=boss.hp; game.arena.damage_enemy(boss,40)
			verify(is_equal_approx(boss.hp,hp-10),"shell reduces cannon damage to one quarter rail %d %s"%[rail,mode])
			var warned: Array[Dictionary]=boss.attack.duplicate(true); var ticks: int=0
			while boss.boss_phase=="warning" and ticks<200:
				follow_gap(game,boss); game.arena._physics_process(1.0/60); ticks+=1
			verify(ticks>=96 and boss.attack==warned and game.run.health==100,"warning locks aim and cannot damage rail %d %s"%[rail,mode])
			var firing_start: float=float(boss.attack[0].x)
			while boss.boss_phase=="firing" and ticks<500:
				follow_gap(game,boss); game.arena._physics_process(1.0/60); ticks+=1
			release_directions()
			verify(boss.boss_phase=="open" and game.run.health==100,"normal-health player follows moving clear space using real rail inputs rail %d %s"%[rail,mode])
			verify(boss.attack.is_empty() and game.arena.hostile.is_empty(),"beam expiration removes all attack hazards rail %d %s"%[rail,mode])
			hp=boss.hp; game.arena.damage_enemy(boss,40)
			verify(is_equal_approx(boss.hp,hp-40),"exposed core takes full damage rail %d %s"%[rail,mode])
			game.update_hud(); await process_frame
			verify(game.boss_bar.visible and game.sidebar.text.contains("CORE EXPOSED") and game.boss_bar.rotation==0,"Warden health bar and phase stay upright rail %d %s"%[rail,mode])
			verify(game.sidebar.get_rect().end.y<game.hint.position.y,"Warden status fits above control hints rail %d %s"%[rail,mode])
			# Pulse can interrupt actual active beams, even if the boss survives.
			PrismWarden.prepare_attack(boss); boss.boss_phase="firing"; boss.boss_timer=2.4
			hp=boss.hp; game.arena.pulse_timer=0; game.arena.special()
			verify(boss.boss_phase=="open" and boss.attack.is_empty() and is_equal_approx(boss.hp,hp-20),"pulse deals shielded damage and breaks active beams rail %d %s"%[rail,mode])
			var timer: float=boss.boss_timer; game.arena.pulse_timer=0; hp=boss.hp; game.arena.special()
			verify(is_equal_approx(boss.hp,hp-80) and boss.boss_timer==timer,"pulse deals full core damage without extending exposure rail %d %s"%[rail,mode])
			PrismWarden.prepare_attack(boss); var snapshot: Array[Dictionary]=boss.attack.duplicate(true); timer=boss.boss_timer
			game.arena.set_physics_process(true); game.pause_game(); await physics_frame; await physics_frame
			verify(boss.boss_timer==timer and boss.attack==snapshot,"pause freezes warning and beam plan rail %d %s"%[rail,mode])
			game.arena.set_physics_process(false); game.unpause()
			game.resume_run(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
			verify(boss.kind==9 and boss.hp==boss.max_hp and boss.boss_phase=="warning","boundary resume retains Warden identity and resets uncommitted fight rail %d %s"%[rail,mode])
	# Danger zones deal damage, obey invulnerability, and stop immediately on interruption.
	var boss: Actor=start_boss(game,0,"gate")
	boss.boss_phase="firing"; boss.boss_timer=2.4; game.arena.player_x=20; game.arena.invulnerable=0
	game.arena._physics_process(1.0/60); var damaged: float=game.run.health
	verify(damaged<100,"active gate damages player outside clear gap")
	game.arena._physics_process(1.0/60)
	verify(game.run.health==damaged,"beam damage respects player invulnerability")
	game.arena.special(); game.arena.invulnerable=0; game.arena._physics_process(1.0/60)
	verify(game.run.health==damaged and boss.boss_phase=="open","interrupted beams cannot continue damaging player")
	# Shields do not stack through Guardian, and boss HP ignores purchased weapon power.
	game.arena.spawn({"kind":4,"x":boss.position.x,"y":72.0})
	var hp: float=boss.hp; game.arena.damage_enemy(boss,40)
	verify(is_equal_approx(boss.hp,hp-40),"Guardian cannot armor Warden core")
	var max_hp: float=boss.max_hp; game.profile.levels[1]=100
	boss=start_boss(game,0)
	verify(boss.max_hp==max_hp,"weapon upgrades do not change Warden HP")
	game.profile.levels[1]=0
	# Natural milestone flow names the correct boss and commits its reward once.
	game.new_run(); game.run.wave=20; game.encounter_cleared()
	verify(game.state=="boss_ready" and game.run.kind=="regular" and game.pilot_art.mode=="boss" and game.pilot_art.boss==9,"wave-20 clear introduces Warden before wave 21")
	game.start_encounter(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
	var id: String=game.run.encounter_id(); var bits: int=game.profile.bits
	game.profile.path="res://builds/no-prism-save/profile.json"; PrismWarden.expose(boss,3); game.arena.damage_enemy(boss,100000)
	game.arena._physics_process(1.0/60)
	verify(game.state=="save_error" and not game.arena.active and paused,"Warden settlement failure blocks progression")
	var paid: int=game.profile.bits; game.profile.path=SAVE
	for child: Node in game.menu_box.get_children():
		if child is Button: child.pressed.emit(); break
	verify(game.state in ["shop","era_reveal"] and game.run.wave==21 and paid==bits+500 and game.profile.bits==paid and game.profile.settled.count(id)==1,"retry banks boss reward once and opens next shop")
	var disk := Profile.new(); disk.path=SAVE; disk.load_profile()
	verify(disk.bits==paid and disk.checkpoint.wave==21,"boss payment and next encounter survive reload")
	# Functional completion at base damage on all rails. Raised Hull isolates completion.
	game.profile.levels[0]=100000
	for rail: int in range(4):
		game.profile.highest_era=rail%2; boss=start_boss(game,rail)
		game.profile.settings.auto_fire=true; var ticks: int=0
		while game.arena.active and game.run.wave==20 and ticks<12000:
			game.arena.player_x=move_toward(game.arena.player_x,boss.position.x,230.0/60)
			if game.arena.pulse_timer<=0: game.arena.special()
			game.arena._physics_process(1.0/60); ticks+=1
		durations.append(ticks/60.0)
		verify(game.run.wave==21 and game.state in ["shop","era_reveal"],"base cannon/pulse complete Warden rail %d"%rail)
		verify(game.arena.high_water.x<=40 and game.arena.high_water.y<=200 and game.arena.high_water.z<=300,"Warden keeps global entity caps rail %d"%rail)
		await process_frame
	game.new_run(); game.run.wave=100; game.run.kind="super"; game.start_encounter(); game.arena._physics_process(1.0/60)
	verify(game.arena.enemies.size()==1 and game.arena.boss_actor().kind==11,"hundredth super slot is not replaced or accompanied by Warden")
	game.on_death(); verify(game.profile.checkpoint.is_empty(),"boss death clears run checkpoint")
	game.queue_free(); await process_frame
	var report: String="%d Prism Warden checks; %d failures\nFunctional base-weapon fights with raised test health: %s seconds.\n"%[checks,failures.size(),str(durations)]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
