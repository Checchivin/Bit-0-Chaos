extends SceneTree
var checks: int=0
var failures: Array[String]=[]
func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("run_tests")
func mask(frame: Image) -> String:
	var bits: String=""
	for y: int in range(32):
		for x: int in range(32): bits+="1" if frame.get_pixel(x,y).a>0 else "0"
	return bits
func run_tests() -> void:
	verify(Rules.ENEMY_NAMES.slice(0,3)==["Fault","Shunt","Splice"],"report identities use the new fleet names")
	for era: int in range(int(Rules.DATA.available_eras)):
		var identities: Dictionary={}
		for kind: int in range(3):
			var family: String=["drone","diver","weaver"][kind]
			var frames: SpriteFrames=Visuals.frames(era,family)
			var first: String=mask(frames.get_frame_texture("idle",0).get_image())
			identities[first]=true
			verify(first!=mask(frames.get_frame_texture("idle",Visuals.frame_count(era)-1).get_image()),"functional poses differ in silhouette for %s era %d"%[family,era])
			var actor:=Actor.new(); actor.setup(kind,era); root.add_child(actor)
			actor.position=Vector2(192,120); actor.age=1.5; actor.shot_timer=0.1
			var state: String=str([actor.position,actor.age,actor.shot_timer,actor.hp,actor.motion_rng.state,actor.boss_rng.state])
			actor.update_pose(); var frozen: int=actor.sprite.frame
			for tick: int in range(60): actor._process(1.0/60)
			verify(actor.sprite.frame==frozen and not actor.sprite.is_playing(),"unchanged simulation clocks freeze the pose for %s era %d"%[family,era])
			verify(str([actor.position,actor.age,actor.shot_timer,actor.hp,actor.motion_rng.state,actor.boss_rng.state])==state,"rendering does not mutate combat or RNG for %s era %d"%[family,era])
			if kind==0:
				verify(frozen==Visuals.frame_count(era)-1,"Fault seats its key before an eligible real shot era %d"%era)
				actor.position.y= -20; actor.update_pose()
				verify(actor.sprite.frame!=Visuals.frame_count(era)-1,"offscreen Fault does not pretend to fire era %d"%era)
			if kind==1:
				actor.age=2.01; actor.update_pose()
				verify(actor.sprite.frame==Visuals.frame_count(era)-1,"Shunt unfolds at its actual acceleration threshold era %d"%era)
			if kind==2:
				actor.age=0; actor.update_pose(); var start: int=actor.sprite.frame
				actor.age=0.26; actor.update_pose()
				verify(actor.sprite.frame!=start,"Splice shears using simulation time era %d"%era)
			actor.queue_free()
		verify(identities.size()==3,"all three enemies are distinguishable by shape alone era %d"%era)
	# Actual collision, rewards and alternate rails exercise the new runtime actors.
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile=Profile.new(); game.profile.path="res://builds/chaos-identity-profile.json"; game.arena.profile=game.profile; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	for rail: int in range(4):
		game.new_run(); game.run.rail=rail; game.start_encounter(); game.arena.clear_transients()
		for kind: int in range(3):
			game.arena.spawn({"kind":kind,"x":192.0})
			var actor: Actor=game.arena.enemies[-1]; actor.position=Vector2(192,160)
			actor.update_pose(); var original: int=actor.get_instance_id(); var hp: float=actor.hp
			for era: int in range(int(Rules.DATA.available_eras)):
				actor.apply_art(era)
				verify(actor.get_instance_id()==original and actor.hp==hp and actor.position==Vector2(192,160),"live era swap preserves %s on rail %d era %d"%[Rules.ENEMY_NAMES[kind],rail,era])
			game.arena.shots.append({"pos":Vector2(192,200),"damage":10000.0,"life":2.0})
			game.arena._physics_process(0.15)
			verify(not actor in game.arena.enemies,"same centered swept shot destroys %s on rail %d"%[Rules.ENEMY_NAMES[kind],rail])
	game.queue_free(); await process_frame; await create_timer(0.5).timeout
	var result: String="%d Chaos identity checks; %d failures\nDistinct monochrome silhouettes, real firing/dive pose timing, frozen simulation poses, RNG isolation, seven live eras, four rails and centered swept collision. Headless only.\n"%[checks,failures.size()]+"\n".join(failures)
	print(result)
	quit(0 if failures.is_empty() else 1)
