extends SceneTree

const SAVE: String="res://builds/mother-profile.json"
var checks: int=0
var failures: Array[String]=[]
var durations: Array[float]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value:
		failures.append(message)
		printerr("FAIL: "+message)

func _initialize() -> void:
	call_deferred("run_tests")

func start_boss(game: Control, rail: int, wave: int=10) -> Actor:
	game.profile.settings.auto_fire=false
	game.new_run(); game.run.seed_value=4242; game.run.wave=wave; game.run.kind="regular"; game.run.rail=rail
	if wave>30:
		while Rules.regular_boss(wave,game.run.seed_value)!=8: game.run.seed_value+=1
	game.start_encounter(); game.arena._physics_process(1.0/60)
	return game.arena.boss_actor()

func advance_to(game: Control, boss: Actor, phase: String) -> bool:
	var ticks: int=0
	while boss.boss_phase!=phase and ticks<900 and game.arena.active:
		game.arena._physics_process(1.0/60); ticks+=1
	return boss.boss_phase==phase

func run_tests() -> void:
	var game: Control=load("res://scenes/main.tscn").instantiate()
	root.add_child(game); await process_frame
	game.profile.path=SAVE; game.audio.volume=0; game.profile.settings.volume=0
	game.profile.levels=[0,0,0]; game.profile.checkpoint={}; game.profile.bits=0
	game.arena.set_physics_process(false); game.set_physics_process(false)
	for rail: int in range(4):
		var boss: Actor=start_boss(game,rail)
		verify(boss!=null and boss.kind==8 and boss.max_hp==450*(1+0.045*9),"regular slot spawns scaled Swarm Mother rail %d"%rail)
		verify(boss.sprite.scale==Vector2.ONE and boss.sprite.sprite_frames.get_frame_texture("idle",0).get_size()==Vector2(96,96),"native boss frame loads without stretching a Drone rail %d"%rail)
		var hp: float=boss.hp
		game.arena.damage_enemy(boss,10000); game.arena.special()
		verify(boss.hp==hp,"armor blocks cannon and pulse damage rail %d"%rail)
		verify(advance_to(game,boss,"warning") and boss.summoned in [2,3],"launch warning produces two or three random escorts rail %d"%rail)
		verify(game.arena.enemies.size()==boss.summoned+1 and game.arena.targets_remaining()==boss.summoned+1,"boss plus all escorts count as required targets rail %d"%rail)
		verify(game.arena.hostile.is_empty() and boss.boss_timer>=1.2,"volley telegraph precedes hostile fire rail %d"%rail)
		var fixed: Vector2=boss.position
		var warned: Array[Dictionary]=boss.attack.duplicate(true)
		for tick: int in range(60): game.arena._physics_process(1.0/60)
		verify(boss.boss_phase=="warning" and boss.position==fixed and boss.attack==warned and game.arena.hostile.is_empty(),"full one-second warning holds position and does no damage rail %d"%rail)
		verify(advance_to(game,boss,"volley"),"warning enters volley rail %d"%rail)
		verify(game.arena.hostile.size()==boss.attack.size(),"warned burst fires exactly once rail %d"%rail)
		var matches: bool=true
		for i: int in range(boss.attack.size()):
			if game.arena.hostile[i].vel!=warned[i].vel: matches=false
		verify(matches,"fired directions match the locked warning rays rail %d"%rail)
		var changed: bool=advance_to(game,boss,"warning") and boss.attack!=warned
		verify(changed and boss.boss_timer>=1.2,"next burst chooses and warns different trajectories rail %d"%rail)
		verify(advance_to(game,boss,"open"),"core opens after randomized bursts rail %d"%rail)
		game.arena.damage_enemy(boss,10)
		verify(is_equal_approx(boss.hp,hp-10),"open core takes full cannon damage rail %d"%rail)
		game.arena.pulse_timer=0; game.arena.special()
		verify(is_equal_approx(boss.hp,hp-10-Rules.pulse(game.profile.levels)),"open core takes pulse damage rail %d"%rail)
		game.update_hud(); await process_frame
		verify(game.boss_bar.visible and game.boss_bar.value==boss.hp and game.sidebar.text.contains("CORE OPEN"),"upright health bar and phase status update rail %d"%rail)
		verify(game.boss_bar.rotation==0 and game.boss_bar.get_rect().end.y<=game.display.position.y,"health bar stays upright above rotating arena rail %d"%rail)
		verify(game.sidebar.get_rect().end.y<game.hint.position.y,"boss status fits above control hints rail %d"%rail)
		var remaining: float=boss.boss_timer; var pos: Vector2=boss.position
		game.arena.set_physics_process(true); game.pause_game()
		await physics_frame; await physics_frame
		verify(boss.boss_timer==remaining and boss.position==pos,"pause freezes boss phase and movement rail %d"%rail)
		game.arena.set_physics_process(false); game.unpause()
		verify(advance_to(game,boss,"summon"),"core recloses on schedule rail %d"%rail)
		hp=boss.hp; game.arena.damage_enemy(boss,10)
		verify(boss.hp==hp,"closed core becomes protected again rail %d"%rail)
		# The phase restarts at the saved boundary; escort rewards never bank mid-fight.
		var banked: int=game.profile.bits
		game.arena.summon_escorts(boss)
		for enemy: Actor in game.arena.enemies.duplicate():
			if enemy.kind!=8: game.arena.damage_enemy(enemy,10000)
		verify(game.profile.bits==banked and game.run.pending>0,"escort rewards stay pending until encounter clear rail %d"%rail)
		game.resume_run(); game.arena._physics_process(1.0/60); boss=game.arena.boss_actor()
		verify(boss.kind==8 and boss.hp==boss.max_hp and boss.summoned==0 and game.run.pending==0 and game.profile.bits==banked,"boundary resume restarts boss without retaining uncommitted rewards rail %d"%rail)
	# Artificial health for prolonged cap/completion tests; weapon and pulse stay at base power.
	game.profile.levels[0]=100000
	# Reproducible RNG streams still vary every burst and escort route within a fight.
	var patterns: Dictionary={}; var paths: Dictionary={}; var random_ok: bool=true
	for seed_value: int in range(24):
		var sample := Actor.new(); var repeat := Actor.new()
		SwarmMother.initialize(sample,seed_value,10); SwarmMother.initialize(repeat,seed_value,10)
		var previous: String=""
		for burst: int in range(8):
			SwarmMother.prepare_attack(sample,10); SwarmMother.prepare_attack(repeat,10)
			var signature: String=str(sample.attack)
			if sample.attack!=repeat.attack or signature==previous: random_ok=false
			patterns[signature]=true; previous=signature
			var endpoints: Array[float]=[]
			for shot: Dictionary in sample.attack:
				endpoints.append(shot.target.x)
				var t: float=(352-shot.pos.y)/shot.vel.y
				if (shot.pos+shot.vel*t).distance_to(shot.target)>0.001 or not shot.vel.is_finite(): random_ok=false
			endpoints.sort()
			for i: int in range(1,endpoints.size()):
				if endpoints[i]-endpoints[i-1]<32: random_ok=false
			var spec: Dictionary=SwarmMother.escort_spec(sample)
			SwarmMother.escort_spec(repeat)
			paths[spec.path]=true
			if spec.x<40 or spec.x>344 or spec.y>140: random_ok=false
		sample.free(); repeat.free()
	verify(random_ok and patterns.size()==192 and paths.size()==6,"192 unique warned bursts, accurate trajectories, spaced targets and all six random escort paths")
	var boss: Actor=start_boss(game,0)
	for attempt: int in range(30): game.arena.summon_escorts(boss)
	verify(game.arena.enemies.size()==7 and boss.summoned==6,"live escort cap holds under repeated summon attempts")
	for enemy: Actor in game.arena.enemies.duplicate():
		if enemy.kind!=8: game.arena.damage_enemy(enemy,10000)
	for attempt: int in range(30): game.arena.summon_escorts(boss)
	verify(game.arena.enemies.size()==7 and boss.summoned==12,"second escort group reaches lifetime budget")
	for enemy: Actor in game.arena.enemies.duplicate():
		if enemy.kind!=8: game.arena.damage_enemy(enemy,10000)
	game.arena.summon_escorts(boss)
	verify(game.arena.enemies.size()==1 and boss.summoned==12,"lifetime budget prevents endless escort farming")
	# A long unattended encounter remains bounded even after every cycle repeats.
	for tick: int in range(18000): game.arena._physics_process(1.0/60)
	verify(game.arena.active and game.arena.boss_actor()==boss and boss.summoned==12 and game.arena.enemies.size()==1,"five-minute no-fire boss session cannot farm or auto-clear")
	verify(game.arena.high_water.x<=40 and game.arena.high_water.z<=300,"five-minute session keeps bounded enemies and projectiles")
	# Global capacity leaves summons available for a later cycle, without queue growth.
	boss=start_boss(game,0)
	for index: int in range(39): game.arena.spawn({"kind":0,"x":40.0})
	game.arena.summon_escorts(boss)
	verify(game.arena.enemies.size()==40 and boss.summoned==0 and game.arena.reinforcements.is_empty(),"global entity cap defers summons without losing budget")
	game.arena.damage_enemy(game.arena.enemies[-1],10000); game.arena.summon_escorts(boss)
	verify(game.arena.enemies.size()==40 and boss.summoned==1,"freed capacity accepts only the available escort slot")
	# Returning escorts retain identity and damage, but choose a new entrance and route.
	boss=start_boss(game,0); game.arena.summon_escorts(boss)
	var escort: Actor=game.arena.enemies[-1]; var path: String=str(escort.spec.path)
	game.arena.damage_enemy(escort,1)
	var escort_hp: float=escort.hp; var pending: int=game.run.pending
	game.arena.recycle_enemy(escort)
	verify(escort.spec.path!=path and escort.hp==escort_hp and game.run.pending==pending and escort.position.y==-20,"missed escort rerolls route without healing, rewards or replacement")
	# Guardians cannot armor a boss's exposed core, and player power cannot scale boss HP.
	boss=start_boss(game,0); boss.boss_phase="open"
	game.arena.spawn({"kind":4,"x":boss.position.x,"y":70.0})
	var hp: float=boss.hp; game.arena.damage_enemy(boss,10)
	verify(boss.hp==hp-10,"Guardian cannot protect Swarm Mother")
	game.profile.levels[1]=100
	var stronger: Actor=start_boss(game,0)
	verify(stronger.max_hp==hp,"purchased weapon power does not change boss health")
	game.profile.levels[1]=0
	# Existing escorts remain required when the Mother dies. Failed settlement retries once.
	boss=start_boss(game,0); game.arena.summon_escorts(boss); boss.boss_phase="open"
	game.arena.damage_enemy(boss,100000)
	game.arena._physics_process(1.0/60); game.update_hud()
	verify(game.arena.active and game.run.wave==10 and game.arena.targets_remaining() in [2,3] and not game.boss_bar.visible and game.sidebar.text.contains("CLEAR ESCORTS"),"boss death stops spawning but surviving escorts keep encounter active")
	var banked: int=game.profile.bits
	game.profile.path="res://builds/missing-mother-save/profile.json"
	for enemy: Actor in game.arena.enemies.duplicate(): game.arena.damage_enemy(enemy,10000)
	game.arena._physics_process(1.0/60)
	verify(game.state=="save_error" and not game.arena.active and paused,"boss settlement save failure blocks progression")
	var paid: int=game.profile.bits
	game.profile.path=SAVE
	for child: Node in game.menu_box.get_children():
		if child is Button: child.pressed.emit(); break
	verify(game.state in ["shop","era_reveal"] and game.run.wave==11 and game.profile.bits==paid and paid>banked,"retry banks regular boss reward once and continues to shop")
	var disk := Profile.new(); disk.path=SAVE; disk.load_profile()
	verify(disk.bits==paid and disk.checkpoint.wave==11 and disk.checkpoint.kind=="normal","boss reward and next encounter persist together")
	# Fight to completion using cannon and pulse on every rail, including a later milestone.
	for rail: int in range(4):
		boss=start_boss(game,rail,10 if rail<3 else 40)
		var wave: int=game.run.wave; var ticks: int=0
		game.profile.settings.auto_fire=true
		while game.arena.active and game.run.wave==wave and ticks<18000:
			if not game.arena.enemies.is_empty():
				var target: Actor=game.arena.enemies[0]
				game.arena.player_x=move_toward(game.arena.player_x,target.position.x,230.0/60)
			if game.arena.pulse_timer<=0 and (boss not in game.arena.enemies or boss.boss_phase=="open"): game.arena.special()
			game.arena._physics_process(1.0/60); ticks+=1
		durations.append(ticks/60.0)
		verify(game.run.wave==wave+1 and game.state in ["shop","era_reveal"] and ticks<18000,"cannon/pulse finish Mother and escorts on rail %d"%rail)
		verify(game.arena.high_water.x<=40 and game.arena.high_water.z<=300,"boss encounter respects global caps rail %d"%rail)
		await process_frame
	# The hundredth slot contains one Chaos Engine instead of a regular boss.
	game.new_run(); game.run.wave=100; game.run.kind="super"; game.start_encounter(); game.arena._physics_process(1.0/60)
	verify(game.arena.enemies.size()==1 and game.arena.boss_actor().kind==11,"super slot does not spawn Mother alongside Chaos Engine")
	game.on_death()
	verify(game.profile.checkpoint.is_empty() and game.state=="death","boss death clears resumable checkpoint")
	game.queue_free(); await process_frame
	var report: String="%d Swarm Mother checks; %d failures\nFunctional fight durations (raised test health, base weapons/pulse): %s seconds.\n"%[checks,failures.size(),str(durations)]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
