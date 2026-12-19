extends SceneTree

const SAVE: String="res://builds/colossus-profile.json"
var checks: int=0
var failures: Array[String]=[]
var durations: Array[float]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func start_boss(game: Control, rail: int) -> Actor:
	game.profile.settings.auto_fire=false; game.new_run()
	game.run.wave=30; game.run.kind="regular"; game.run.rail=rail; game.run.seed_value=4242+rail
	game.start_encounter(); game.arena._physics_process(1.0/60)
	return game.arena.boss_actor()

func shoot_part(game: Control, boss: Actor, part: int, damage: float) -> void:
	var pos: Vector2=ScrapColossus.position_of(boss,part)
	game.arena.shots.append({"pos":pos+Vector2(0,46),"damage":damage,"life":2.0})
	game.arena._physics_process(0.15)

func run_tests() -> void:
	verify(Rules.regular_boss(10,0)==8 and Rules.regular_boss(20,0)==9 and Rules.regular_boss(30,0)==10,"three bosses have guaranteed first introductions")
	var roster: Dictionary={}; var roster_ok: bool=true
	for seed_value: int in range(64):
		for wave: int in [40,50,90,110,2000]:
			var kind: int=Rules.regular_boss(wave,seed_value); roster[kind]=true
			if kind not in [8,9,10] or kind!=Rules.regular_boss(wave,seed_value): roster_ok=false
	verify(roster_ok and roster.size()==3,"later regular selection reaches the full reproducible roster")
	var signatures: Dictionary={}; var modes: Dictionary={}; var random_ok: bool=true
	for seed_value: int in range(64):
		var a := Actor.new(); var b := Actor.new(); a.max_hp=600; b.max_hp=600
		ScrapColossus.initialize(a,seed_value,30); ScrapColossus.initialize(b,seed_value,30)
		for attack: int in range(8):
			ScrapColossus.prepare_attack(a,30); ScrapColossus.prepare_attack(b,30)
			signatures[str(a.colossus_mode)+str(a.attack)]=true; modes[a.colossus_mode]=true
			if a.attack!=b.attack or a.colossus_mode!=b.colossus_mode: random_ok=false
			if a.colossus_mode==1:
				if a.attack.size()!=1 or a.attack[0].x<40 or a.attack[0].x>344 or a.attack[0].target_x<40 or a.attack[0].target_x>344: random_ok=false
			else:
				if a.attack.size()!=4: random_ok=false
				for shot: Dictionary in a.attack:
					var t: float=(352-shot.pos.y)/shot.vel.y
					if not shot.vel.is_finite() or (shot.pos+shot.vel*t).distance_to(shot.target)>0.001: random_ok=false
		a.free(); b.free()
	verify(random_ok and signatures.size()==512 and modes.size()==2,"512 unique seeded attacks: exact warned rays, finite shots and bounded lance")
	verify(float(ScrapColossus.DATA.core_warning)>=0.8 and float(ScrapColossus.DATA.warning)>=0.8,"every attack has at least 0.8 seconds of warning")
	var probe := Actor.new(); probe.max_hp=600; ScrapColossus.initialize(probe,42,30)
	for part: int in range(3):
		var pos: Vector2=ScrapColossus.position_of(probe,part)
		verify(ScrapColossus.hit_part(probe,pos+Vector2(0,200),pos-Vector2(0,200))==part,"long swept shot selects exact section %d"%part)
	verify(ScrapColossus.hit_part(probe,Vector2(20,300),Vector2(20,0))==-1,"shot outside boss misses all sections")
	probe.free()
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile.path=SAVE; game.profile.levels=[0,0,0]; game.profile.settings.volume=0; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	for rail: int in range(4):
		for first: int in [0,1]:
			var boss: Actor=start_boss(game,rail); var second: int=1-first
			var bits: int=game.profile.bits; var id: String=game.run.encounter_id()
			verify(boss.kind==10 and boss.parts.size()==3 and boss.sprite.sprite_frames.get_frame_texture("idle",0).get_size()==Vector2(96,96),"three-section Colossus and native art load rail %d order %d"%[rail,first])
			var hp: float=boss.hp; shoot_part(game,boss,2,100000)
			verify(boss.hp==hp and game.arena.shots.is_empty(),"shielded center absorbs cannon without harming weapons rail %d order %d"%[rail,first])
			var part_hp: float=boss.parts[first].hp; shoot_part(game,boss,first,10)
			verify(is_equal_approx(float(boss.parts[first].hp),part_hp-10) and is_equal_approx(boss.hp,hp-10),"swept cannon damages only aimed weapon rail %d order %d"%[rail,first])
			var core_hp: float=boss.parts[2].hp; var weapon0: float=boss.parts[0].hp; var weapon1: float=boss.parts[1].hp
			game.arena.special()
			verify(is_equal_approx(float(boss.parts[0].hp),weapon0-80) and is_equal_approx(float(boss.parts[1].hp),weapon1-80) and boss.parts[2].hp==core_hp,"pulse damages both live weapons, never shielded core rail %d order %d"%[rail,first])
			while boss.colossus_mode!=first: ScrapColossus.prepare_attack(boss,30)
			if first==1: boss.boss_phase="firing"; boss.boss_timer=1.1
			shoot_part(game,boss,first,100000)
			verify(float(boss.parts[first].hp)==0 and float(boss.parts[second].hp)>0 and boss.parts[2].hp==core_hp,"targeted weapon breaks without spillover rail %d order %d"%[rail,first])
			verify(boss.boss_phase=="recovery" and boss.attack.is_empty(),"destroying an active pod immediately cancels its warning or beam rail %d order %d"%[rail,first])
			var after: float=boss.hp; game.arena.damage_enemy(boss,100000,first); game.arena.damage_enemy(boss,100000,2)
			verify(boss.hp==after and game.run.score==0 and game.run.pending==0 and game.profile.bits==bits,"broken pod cannot be farmed and one weapon still shields core rail %d order %d"%[rail,first])
			var remaining_only: bool=true
			for attack: int in range(16):
				ScrapColossus.prepare_attack(boss,30)
				if boss.colossus_mode!=second: remaining_only=false
			verify(remaining_only,"only surviving weapon appears in attack pool rail %d order %d"%[rail,first])
			game.update_hud(); await process_frame
			verify(game.sidebar.text.contains(str(boss.parts[first].name)+" BROKEN") and game.sidebar.text.contains("SCRAP COLOSSUS"),"HUD identifies destroyed weapon and aggregate health rail %d order %d"%[rail,first])
			verify(game.hint.get_rect().end.y<=860 and game.sidebar.get_rect().end.y<game.hint.position.y,"section health and controls fit the desktop layout rail %d order %d"%[rail,first])
			game.arena.damage_enemy(boss,100000,second)
			verify(ScrapColossus.weapons(boss).is_empty() and is_equal_approx(boss.hp,core_hp),"both weapons down exposes existing core health rail %d order %d"%[rail,first])
			ScrapColossus.prepare_attack(boss,30)
			verify(boss.colossus_mode==2 and boss.attack.size()==6 and boss.boss_timer==float(ScrapColossus.DATA.core_warning),"final phase uses faster randomized core volley rail %d order %d"%[rail,first])
			shoot_part(game,boss,2,10)
			verify(is_equal_approx(boss.hp,core_hp-10),"exposed core takes full targeted damage rail %d order %d"%[rail,first])
			game.arena.damage_enemy(boss,100000,2); game.arena._physics_process(1.0/60)
			verify(game.state=="shop" and game.run.wave==31 and game.profile.bits==bits+700 and game.run.score==1100 and game.profile.settled.count(id)==1,"only final core kill settles one boss reward rail %d order %d"%[rail,first])
			await process_frame
	# A pulse snapshots eligible sections, so killing both pods never also hits the core.
	var boss: Actor=start_boss(game,0); var core_hp: float=boss.parts[2].hp
	game.arena.damage_enemy(boss,float(boss.parts[0].hp)-10,0); game.arena.damage_enemy(boss,float(boss.parts[1].hp)-10,1)
	game.arena.pulse_timer=0; game.arena.special()
	verify(ScrapColossus.weapons(boss).is_empty() and boss.parts[2].hp==core_hp,"pulse that breaks both weapons does not also damage newly exposed core")
	game.arena.pulse_timer=0; game.arena.special()
	verify(is_equal_approx(float(boss.parts[2].hp),core_hp-80),"next pulse damages exposed core")
	# Destroyed weapon slots no longer absorb shots; Guardian cannot protect any section.
	var destroyed: Vector2=ScrapColossus.position_of(boss,0)
	verify(ScrapColossus.hit_part(boss,destroyed+Vector2(0,100),destroyed-Vector2(0,100))==-1,"shots pass through destroyed weapon slot")
	game.arena.spawn({"kind":4,"x":boss.position.x,"y":72.0}); var hp: float=boss.hp
	game.arena.damage_enemy(boss,10,2)
	verify(is_equal_approx(boss.hp,hp-10),"Guardian cannot shield Colossus core")
	# Live lance respects invulnerability, swept motion, pause and destruction.
	boss=start_boss(game,0)
	while boss.colossus_mode!=1: ScrapColossus.prepare_attack(boss,30)
	boss.boss_phase="firing"; boss.boss_timer=1.1; game.arena.invulnerable=0; game.arena.player_x=float(boss.attack[0].x)
	game.arena._physics_process(1.0/60); var health: float=game.run.health
	verify(health<100,"active lance damages player inside beam")
	game.arena._physics_process(1.0/60); verify(game.run.health==health,"lance respects player invulnerability")
	var timer: float=boss.boss_timer; var plan: Array[Dictionary]=boss.attack.duplicate(true)
	game.arena.set_physics_process(true); game.pause_game(); await physics_frame; await physics_frame
	verify(boss.boss_timer==timer and boss.attack==plan,"pause freezes active beam and phase")
	game.arena.set_physics_process(false); game.unpause(); game.arena.damage_enemy(boss,100000,1)
	game.arena.invulnerable=0; game.arena._physics_process(1.0/60)
	verify(game.run.health==health and boss.attack.is_empty(),"destroyed lance stops damaging immediately")
	# Bursts skip at capacity and fire again later without a backlog.
	boss=start_boss(game,0)
	while boss.colossus_mode!=0: ScrapColossus.prepare_attack(boss,30)
	boss.boss_timer=0
	for i: int in range(300): game.arena.hostile.append({"pos":Vector2(10,-100),"vel":Vector2.ZERO,"life":1.0})
	game.arena._physics_process(1.0/60)
	verify(game.arena.hostile.size()==300 and boss.boss_phase=="recovery","cannon burst cannot exceed full hostile cap")
	game.arena.hostile.clear()
	while boss.colossus_mode!=0 or boss.boss_phase!="warning": ScrapColossus.prepare_attack(boss,30)
	boss.boss_timer=0; game.arena._physics_process(1.0/60)
	verify(game.arena.hostile.size()==4,"later cannon burst fires normally after capacity frees")
	# Boundary reload resets every section and retains encounter identity without rewards.
	boss=start_boss(game,2); game.arena.damage_enemy(boss,100000,0); game.arena.damage_enemy(boss,10,1)
	var bits: int=game.profile.bits; game.resume_run(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
	verify(boss.kind==10 and boss.hp==boss.max_hp and ScrapColossus.weapons(boss).size()==2 and game.profile.bits==bits,"resume restores complete uncommitted Colossus, not partial section progress")
	# Natural introduction and failed settlement use the same transactional path as other bosses.
	game.new_run(); game.run.wave=30; game.encounter_cleared()
	verify(game.state=="boss_ready" and game.pilot_art.mode=="boss" and game.pilot_art.boss==10,"wave-30 briefing introduces the right boss before wave 31")
	game.start_encounter(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
	for part: int in range(3): game.arena.damage_enemy(boss,100000,part)
	game.profile.path="res://builds/no-colossus-save/profile.json"; game.arena._physics_process(1.0/60)
	verify(game.state=="save_error" and paused and not game.arena.active,"failed final settlement blocks progression")
	var paid: int=game.profile.bits; game.profile.path=SAVE
	for child: Node in game.menu_box.get_children():
		if child is Button: child.pressed.emit(); break
	verify(game.state=="shop" and game.run.wave==31 and game.profile.bits==paid,"retry completes boss settlement without duplicate payment")
	# Practice exposes the new boss immediately, keeps section damage transient and pays nothing.
	var snapshot: String=JSON.stringify(game.profile.data())
	game.practice_boss=10; game.practice_wave=30; game.practice_rail=3; game.start_practice(); game.arena._physics_process(1.0/60)
	boss=game.arena.boss_actor(); var seed_value: int=game.run.seed_value
	for part: int in range(3): game.arena.damage_enemy(boss,100000,part)
	game.arena._physics_process(1.0/60)
	verify(game.state=="practice_result" and game.practice_won and game.run.score==0 and game.run.pending==0 and JSON.stringify(game.profile.data())==snapshot,"practice section/core destruction awards nothing and preserves regular profile")
	game.start_practice(true); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
	verify(boss.kind==10 and boss.hp==boss.max_hp and ScrapColossus.weapons(boss).size()==2 and game.run.seed_value==seed_value,"same-pattern practice retry repairs all sections")
	game.show_title(); game.profile.levels[0]=100000
	# Real cannon/pulse practice completion on every rail and each destruction strategy.
	for rail: int in range(4):
		game.profile.highest_era=rail%2; game.practice_rail=rail; game.start_practice(); game.arena._physics_process(1.0/60)
		boss=game.arena.boss_actor(); var ticks: int=0; game.profile.settings.auto_fire=true
		while game.arena.active and ticks<12000:
			var target: int=2; var preferred: int=rail%2
			if float(boss.parts[preferred].hp)>0: target=preferred
			elif float(boss.parts[1-preferred].hp)>0: target=1-preferred
			game.arena.player_x=move_toward(game.arena.player_x,ScrapColossus.position_of(boss,target).x,230.0/60)
			if game.arena.pulse_timer<=0: game.arena.special()
			game.arena._physics_process(1.0/60); ticks+=1
		durations.append(ticks/60.0)
		verify(game.state=="practice_result" and game.practice_won and game.run.score==0 and game.run.pending==0,"real cannon and pulse complete chosen section strategy rail %d"%rail)
		verify(game.arena.high_water.x<=40 and game.arena.high_water.y<=200 and game.arena.high_water.z<=300,"section battle respects global entity caps rail %d"%rail)
		await process_frame
	game.show_title(); game.new_run(); game.run.wave=100; game.run.kind="super"; game.start_encounter(); game.arena._physics_process(1.0/60)
	verify(game.arena.enemies.size()==1 and game.arena.boss_actor().kind==11,"single Chaos Engine replaces regular roster at wave 100")
	game.on_death(); verify(game.profile.checkpoint.is_empty(),"normal death still clears resumable encounter")
	game.queue_free(); await process_frame
	var report: String="%d Scrap Colossus checks; %d failures\nFunctional practice completion (base cannon/pulse, raised Hull): %s seconds.\n"%[checks,failures.size(),str(durations)]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
