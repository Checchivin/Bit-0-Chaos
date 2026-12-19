extends SceneTree

var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func prepare(boss: Actor, wave: int) -> void:
	match boss.kind:
		8: SwarmMother.prepare_attack(boss,wave)
		9: PrismWarden.prepare_attack(boss)
		10: ScrapColossus.prepare_attack(boss,wave)
		11: ChaosEngine.prepare_attack(boss,wave)

func sample(kind: int, wave: int, seed_value: int, fraction: float) -> Actor:
	var boss := Actor.new(); boss.kind=kind; boss.max_hp=100; boss.hp=100*fraction
	match kind:
		8: SwarmMother.initialize(boss,seed_value,wave); SwarmMother.prepare_attack(boss,wave)
		9: PrismWarden.initialize(boss,seed_value,wave)
		10: ScrapColossus.initialize(boss,seed_value,wave)
		11: ChaosEngine.initialize(boss,seed_value,wave)
	return boss

func release() -> void:
	for action: String in ["move_left","move_right","move_up","move_down"]: Input.action_release(action)

func follow(game: Control, target: float) -> void:
	release()
	var diff: float=target-game.arena.player_x
	if absf(diff)<2: return
	var direction: Vector2=Vector2(signf(diff),0).rotated(Rules.angle(game.run.rail))
	Input.action_press("move_right" if direction.x>0.5 else "move_left" if direction.x< -0.5 else "move_down" if direction.y>0.5 else "move_up")

func clear_lane(boss: Actor) -> float:
	var endpoints: Array[float]=[12,372]
	for shot: Dictionary in boss.attack: endpoints.append(float(shot.target.x))
	endpoints.sort()
	var width: float=0; var target: float=192
	for i: int in range(endpoints.size()-1):
		if endpoints[i+1]-endpoints[i]>width:
			width=endpoints[i+1]-endpoints[i]; target=(endpoints[i]+endpoints[i+1])/2
	return target

func run_tests() -> void:
	var safe: bool=true; var reproducible: bool=true; var both_sides: bool=false; var positions: Dictionary={}
	for seed_value: int in range(64):
		for gap: float in [100.0,192.0,284.0]:
			var a := RandomNumberGenerator.new(); var b := RandomNumberGenerator.new(); a.seed=seed_value; b.seed=seed_value
			var previous: float=80
			for pass_index: int in range(24):
				var next: float=WaveDirector.return_x(previous,{"gap":gap},a)
				if next!=WaveDirector.return_x(previous,{"gap":gap},b): reproducible=false
				if absf(next-previous)<48-0.001 or absf(next-gap)<52-0.001 or next<48 or next>336: safe=false
				if (previous-gap)*(next-gap)<0: both_sides=true
				positions[roundi(next)]=true; previous=next
	verify(safe,"4608 randomized returns keep a 48px displacement, entrance bounds and the shared safe lane")
	verify(reproducible and both_sides and positions.size()>200,"seeded returns reproduce, cover the entrance and can cross to the other side of a safe lane")
	verify(is_equal_approx(BossPressure.factor(100,100,10),1) and is_equal_approx(BossPressure.factor(0,100,200),1.5),"health and wave pressure have explicit bounded endpoints")
	verify(BossPressure.factor(1,100,1000000)<=1.5,"late-wave pressure caps independently of existing wave health/damage scaling")
	for kind: int in [8,9,10,11]:
		for wave: int in [10,100,200]:
			var full: Actor=sample(kind,wave,4242,1); var half: Actor=sample(kind,wave,4242,0.5); var low: Actor=sample(kind,wave,4242,0.01)
			verify(full.attack_speed<half.attack_speed and half.attack_speed<low.attack_speed and full.attack_interval>half.attack_interval and half.attack_interval>low.attack_interval,"boss %d wave %d accelerates monotonically at the same seeded draw"%[kind,wave])
			var repeated: Actor=sample(kind,wave,4242,0.01)
			verify(low.attack_speed==repeated.attack_speed and low.attack_interval==repeated.attack_interval and low.attack==repeated.attack,"health-scaled attack plans reproduce for boss %d wave %d"%[kind,wave])
			var speed: float=low.attack_speed; var interval: float=low.attack_interval; var plan: Array[Dictionary]=low.attack.duplicate(true); var timer: float=low.boss_timer
			low.hp=0.001
			match kind:
				8: SwarmMother.tick(low,1.0/60,wave)
				9: PrismWarden.step(low,1.0/60,192,192)
				10: ScrapColossus.tick(low,1.0/60,wave,192,192)
				11: ChaosEngine.tick(low,1.0/60,wave,192,192)
			verify(low.attack_speed==speed and low.attack_interval==interval and low.attack==plan and is_equal_approx(low.boss_timer,timer-1.0/60),"warning ticks retain the locked plan and pace after health changes: boss %d wave %d"%[kind,wave])
			full.free(); half.free(); low.free(); repeated.free()
		var variants: Dictionary={}; var bounded: bool=true
		var boss: Actor=sample(kind,200,11,0.01)
		for cycle: int in range(64):
			prepare(boss,200); variants[str(boss.attack_speed)+str(boss.attack_interval)]=true
			if boss.attack_speed>1.59 or BossPressure.recovery(boss,0.1)<0.35: bounded=false
			var minimum: float=1.6 if kind in [9,11] else 1.2
			if boss.boss_timer<minimum: bounded=false
		verify(bounded and variants.size()==64,"boss %d varies attack pace while preserving reaction warnings and recovery floors"%kind)
		boss.free()
	verify(float(PrismWarden.DATA.gap_speed)*1.59<float(Rules.DATA.player_speed) and float(ChaosEngine.DATA.gap_speed)*1.59<float(Rules.DATA.player_speed),"even maximum-pressure moving gaps remain slower than the ship")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile=Profile.new(); game.profile.path="res://builds/variety-profile.json"; game.arena.profile=game.profile; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	for rail: int in range(4):
		for kind: int in [0,1,2,4,5,6,7]:
			game.new_run(); game.run.wave=22; game.run.rail=rail; game.start_encounter()
			game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
			game.arena.spawn({"kind":kind,"x":80.0,"path":"sine","gap":192.0})
			var enemy: Actor=game.arena.enemies[0]; enemy.hp-=1
			var hp: float=enemy.hp; var identity: int=enemy.get_instance_id(); var valid: bool=true
			for pass_index: int in range(8):
				var previous: float=enemy.origin_x
				enemy.position.y=409; enemy.age=60
				game.arena._physics_process(1.0/60)
				if game.arena.enemies.size()!=1 or enemy.get_instance_id()!=identity or enemy.hp!=hp or enemy.position.y!=-20 or absf(enemy.origin_x-previous)<48-0.001 or absf(enemy.origin_x-192)<52-0.001 or enemy.beam_phase!="idle": valid=false
			var screen: Vector2=Rules.to_screen(enemy.position,rail)
			if not screen.is_finite() or game.run.pending!=0 or game.run.score!=0 or enemy.passes!=8 or not game.arena.active: valid=false
			verify(valid,"real returns reuse damaged actor without rewards or lingering beams: rail %d kind %d"%[rail,kind])
	# Replaying a boundary reconstructs the exact per-actor return stream.
	game.new_run(); game.run.wave=12; game.run.seed_value=4242; game.start_encounter(); game.arena._physics_process(0.02)
	var original: Array[float]=[]
	for i: int in range(8):
		game.arena.recycle_enemy(game.arena.enemies[0]); original.append(game.arena.enemies[0].origin_x)
	game.resume_run(); game.arena._physics_process(0.02)
	var replay: Array[float]=[]
	for i: int in range(8):
		game.arena.recycle_enemy(game.arena.enemies[0]); replay.append(game.arena.enemies[0].origin_x)
	verify(original==replay,"actual saved-boundary replay reproduces all eight return positions")
	# Follow actual telegraphs at normal Hull, lowest HP, capped wave pressure.
	for rail: int in range(4):
		for kind: int in [9,11]:
			var modes: Array[String]=["gate","lances"]
			if kind==11: modes.append("formation")
			for mode: String in modes:
				game.new_run(); game.run.wave=200; game.run.rail=rail; game.run.practice=true; game.run.practice_boss=kind; game.run.kind="regular" if kind==9 else "super"
				game.begin_saved_encounter(); game.arena._physics_process(1.0/60)
				var boss: Actor=game.arena.boss_actor()
				game.arena.damage_enemy(boss,boss.max_hp*0.99)
				for attempt: int in range(100):
					prepare(boss,200)
					if (boss.prism_mode if kind==9 else boss.engine_mode)==mode: break
				game.arena.player_x=20; game.arena.invulnerable=0; game.arena.movement_armed=true
				var lane: float=clear_lane(boss) if mode=="formation" else 192
				for tick: int in range(330):
					var goal: float=lane
					if mode!="formation" and not boss.attack.is_empty(): goal=float(boss.attack[0].x) if mode=="gate" else (float(boss.attack[0].x)+float(boss.attack[1].x))/2
					follow(game,goal)
					if boss.boss_phase in ["open","recovery"]: boss.boss_timer=10
					game.arena._physics_process(1.0/60)
				release()
				verify(game.run.health==100 and boss.boss_phase in ["open","recovery"] and game.arena.hostile.is_empty(),"normal-Hull player avoids maximum-pressure boss %d %s on rail %d"%[kind,mode,rail])
	game.queue_free(); await process_frame
	var report: String="%d combat-variety checks; %d failures\n4608 seeded return samples, damaged-actor reuse across all rails, boundary replay, bounded health/wave pressure, locked telegraphs and normal-Hull peak-pressure avoidance.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
