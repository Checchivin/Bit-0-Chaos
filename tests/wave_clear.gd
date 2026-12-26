extends SceneTree
var checks: int=0
var failures: Array[String]=[]
func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("run_tests")
func run_tests() -> void:
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile.path="res://builds/wave-clear-profile.json"; game.audio.volume=0; game.profile.settings.volume=0
	game.arena.set_physics_process(false); game.set_physics_process(false)
	game.profile.levels[0]=100000 # Keep raised test health valid at save boundaries.
	# Introductory and generated movement must reuse the same damaged target.
	for rail: int in range(4):
		for kind: int in [0,1,2,4,5,6]:
			for generated: bool in [false,true]:
				game.new_run(); game.run.rail=rail; game.run.wave=16; game.run.health=1000000
				game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
				var spec: Dictionary={"kind":kind,"x":128.0}
				if generated: spec.merge({"path":"sine","gap":284.0})
				game.arena.spawn(spec)
				var enemy: Actor=game.arena.enemies[0]
				game.arena.damage_enemy(enemy,1); var hp: float=enemy.hp
				var returns_ok: bool=true
				for pass_index: int in range(3):
					# Generated paths derive position from age; legacy paths from position.
					enemy.position.y=409; enemy.age=60
					game.arena._physics_process(1.0/60)
					if game.arena.enemies.size()!=1 or game.arena.enemies[0]!=enemy or enemy.position.y!=-20 or enemy.hp!=hp or enemy.passes!=pass_index+1: returns_ok=false
					game.arena._physics_process(1.0/60)
					var screen: Vector2=Rules.to_screen(enemy.position,rail)
					if not screen.is_finite() or enemy.age<=0 or enemy.position.y<=-20: returns_ok=false
				verify(returns_ok and game.arena.active and game.run.wave==16 and game.run.pending==0,"same target returns without healing or rewards: rail %d kind %d generated %s"%[rail,kind,str(generated)])
	# Queue exhaustion alone cannot clear a wave; a kill is required.
	game.new_run(); game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
	game.arena.spawn({"kind":0,"x":100.0}); var target: Actor=game.arena.enemies[0]
	target.position.y=409; game.arena._physics_process(0.02)
	verify(game.run.wave==1 and game.arena.active and game.arena.targets_remaining()==1,"missed final target keeps wave active")
	var sky_time: float=game.arena.starfield.seconds
	game.arena.damage_enemy(target,1000); game.arena._physics_process(0.02)
	verify(is_equal_approx(game.arena.starfield.seconds,sky_time+0.02),"the last kill carries sky motion into the next wave")
	verify(game.run.wave==2 and game.profile.settled.count(game.run.run_id+":1:normal")==1,"destroying final target settles exactly once")
	verify(game.arena.effects.size()==1 and game.arena.effects[0].get("destroyed",false),"final debris survives the seamless wave boundary")
	game.arena._physics_process(0.42)
	verify(game.arena.effects.is_empty() and game.run.wave==2,"carried debris expires without another settlement")
	# Pending authored spawns survive recycling and keep the encounter active.
	game.new_run(); game.arena.clear_transients(); game.arena.plan.clear(); game.arena.plan.append({"kind":0,"x":100.0,"delay":5.0}); game.arena.spawn_index=0
	game.arena.spawn({"kind":0,"x":200.0}); game.arena.enemies[0].position.y=409
	game.arena._physics_process(0.02)
	verify(game.arena.targets_remaining()==2 and game.run.wave==1,"returning enemy does not consume scheduled spawn")
	game.arena.elapsed=5; game.arena._physics_process(0.02)
	verify(game.arena.enemies.size()==2 and game.arena.spawn_index==1,"scheduled top spawns continue alongside returning targets")
	# Both split children survive live-cap pressure and remain required targets.
	for rail: int in range(4):
		game.new_run(); game.run.rail=rail; game.run.wave=16; game.run.health=1000000
		game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
		game.arena.spawn({"kind":5,"x":100.0,"path":"sine","gap":284.0})
		var parent: Actor=game.arena.enemies[0]; parent.position.y=120
		for index: int in range(39): game.arena.spawn({"kind":0,"x":200.0})
		game.arena.damage_enemy(parent,10000)
		var reward: int=game.run.pending
		game.arena.damage_enemy(parent,10000)
		verify(game.arena.enemies.size()==39 and game.arena.reinforcements.size()==2 and game.run.pending==reward,"split parent dies and rewards once rail %d"%rail)
		game.arena._physics_process(0.02)
		verify(game.arena.enemies.size()==40 and game.arena.reinforcements.size()==1 and game.arena.targets_remaining()==41,"split waits at cap without losing child rail %d"%rail)
		for enemy: Actor in game.arena.enemies.duplicate(): game.arena.damage_enemy(enemy,10000)
		game.arena._physics_process(0.02)
		verify(game.run.wave==16 and game.arena.enemies.size()==1 and game.arena.enemies[0].kind==6,"pending fragment prevents early clear rail %d"%rail)
		var fragment: Actor=game.arena.enemies[0]; var fragment_hp: float=fragment.hp
		fragment.age=60; game.arena._physics_process(0.02)
		verify(fragment.passes==1 and fragment.hp==fragment_hp and game.arena.active,"split fragment returns with remaining HP rail %d"%rail)
		game.arena.damage_enemy(fragment,10000); game.arena._physics_process(0.02)
		verify(game.run.wave==17 and game.arena.reinforcements.is_empty(),"wave settles only after last fragment rail %d"%rail)
		await process_frame
	# Splitting at the player rail sends fragments to the top, away from contact.
	game.new_run(); game.arena.clear_transients(); game.arena.spawn({"kind":5,"x":192.0})
	game.arena.enemies[0].position.y=350; game.arena.damage_enemy(game.arena.enemies[0],10000)
	verify(game.arena.reinforcements.size()==2 and game.arena.reinforcements[0].y==-20 and game.arena.reinforcements[1].y==-20,"fragments never spawn on the player rail")
	game.arena.clear_transients()
	verify(game.arena.reinforcements.is_empty(),"new encounter cleanup removes queued fragments")
	game.run.kind="regular"; game.arena.spawn({"kind":3,"x":192.0}); game.update_hud(); await process_frame
	verify(game.sidebar.get_rect().end.y<game.hint.position.y,"targets counter and boss details fit above control hints")
	game.queue_free(); await process_frame
	var report: String="%d wave-clear/Splitter checks; %d failures\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
