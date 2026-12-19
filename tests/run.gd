extends SceneTree
var checks: int = 0
var failures: Array[String] = []
func check(condition: bool, description: String) -> void:
	checks+=1
	if not condition: failures.append(description); printerr("FAIL: "+description)
func _initialize() -> void:
	call_deferred("run_tests")
func run_tests() -> void:
	InputRouter.setup()
	for wave: int in [0,9,10,20,90,99,100,110,200]:
		var expected: String = "none" if wave==0 or wave%10!=0 else "super" if wave%100==0 else "regular"
		check(Rules.boss_after(wave)==expected,"boss classification %d"%wave)
	for source: int in range(4):
		for target: int in range(4):
			for p: Vector2 in [Vector2(20,352),Vector2(364,352),Vector2(192,0)]:
				check(Rules.to_world(Rules.to_screen(p,target),target).distance_to(p)<0.001,"inverse mapping %d to %d"%[source,target])
				var via: Vector2 = Rules.to_screen(Rules.to_world(Rules.to_screen(p,source),source),target)
				check(via.distance_to(Rules.to_screen(p,target))<0.001,"transition once")
	for rail: int in range(4):
		var positive: Vector2 = Vector2.RIGHT if rail%2==0 else Vector2.DOWN
		var axis_value: float = Rules.axis(positive,rail)
		var displacement: Vector2 = Vector2(axis_value,0).rotated(Rules.angle(rail))
		check(displacement.dot(positive)>0.99,"screen positive rail %d"%rail)
		check(Rules.axis(Vector2.ZERO,rail)==0,"opposites neutral")
		var fire: Vector2 = Vector2.UP.rotated(Rules.angle(rail))
		check(fire.distance_to([Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT][rail])<0.001,"fire rail %d"%rail)
	check(Rules.plan(10,42)==Rules.plan(10,42),"seed reproducibility")
	check(Rules.plan(10,42)!=Rules.plan(10,43),"different seed changes decisions")
	for pair: Array in [[[0,0,0],0],[[2,2,2],1],[[6,6,6],2],[[11,11,11],3],[[14,14,14],4],[[17,17,17],5],[[28,28,28],6],[[50,50,50],6]]:
		check(Rules.era(pair[0],200)==pair[1],"era threshold "+str(pair))
	check(Rules.progress([100,0,0])==28,"branch visual cap")
	check(Rules.damage([0,100,0])>Rules.damage([0,10,0]),"post cap strength")
	check(Rules.cooldown([0,0,1000])==12,"bounded cooldown")
	var profile := Profile.new(); profile.path="res://builds/test-profile.json"
	for suffix: String in ["",".bak",".tmp"]: if FileAccess.file_exists(profile.path+suffix): DirAccess.remove_absolute(profile.path+suffix)
	check(not profile.buy(0),"insufficient purchase rejected")
	profile.bits=100; check(profile.buy(0),"purchase succeeds")
	check(profile.bits==75 and profile.levels==[1,0,0],"exact cost and rank")
	check(profile.bank("encounter-1",20),"first reward banked")
	check(not profile.bank("encounter-1",20) and profile.bits==95,"duplicate rejected")
	profile.checkpoint={"wave":100,"kind":"super","rail":3,"seed":42,"run_id":"test","health":100,"score":20}
	check(profile.save(),"save round trip write")
	var loaded := Profile.new(); loaded.path=profile.path; loaded.load_profile()
	check(JSON.parse_string(JSON.stringify(loaded.data()))==JSON.parse_string(JSON.stringify(profile.data())),"save round trip values")
	check(loaded.checkpoint.kind=="super","pending hundred boss retained")
	check(not loaded.bank("encounter-1",20),"duplicate after reload")
	var malformed: Dictionary = profile.data().duplicate(true); malformed.bits=-1
	check(not loaded.valid(malformed),"negative currency rejected")
	malformed=profile.data().duplicate(true); malformed.levels=[0,-1,0]
	check(not loaded.valid(malformed),"negative rank rejected")
	var bad := Profile.new(); bad.path="res://builds/no-such-dir/save.json"; bad.bits=100
	check(not bad.buy(0) and bad.bits==100 and bad.levels==[0,0,0],"storage error rolls back")
	check(profile.save(),"backup created")
	var broken := FileAccess.open(profile.path,FileAccess.WRITE); broken.store_string("{broken"); broken.close()
	loaded.load_profile(); check(loaded.bits==95,"corrupt primary recovered backup")
	var game: Control = load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile.path="res://builds/integration-profile.json"; game.profile.settings.volume=0; game.audio.volume=0
	game.new_run(); game.arena.set_physics_process(false)
	check(game.state=="combat" and game.arena.active,"launch combat")
	# Actual swept shot crossing an enemy in a single tick.
	game.arena.spawn({"kind":0,"x":192.0}); var enemy: Actor=game.arena.enemies[0]; enemy.position=Vector2(192,160)
	game.arena.shots.append({"pos":Vector2(192,200),"damage":100.0,"life":2.0})
	game.arena._physics_process(0.15)
	check(not enemy in game.arena.enemies,"swept fast shot collision")
	game.arena.invulnerable=0; var before: float=game.run.health
	game.arena.hit_player(10); game.arena.hit_player(10)
	check(game.run.health==before-10,"damage invulnerability")
	# Future spawns must keep the wave active.
	game.arena.clear_transients(); game.arena.elapsed=0; game.arena.spawn_index=1
	game.arena._physics_process(0.01); check(game.arena.active,"queue exhaustion required for clear")
	game.arena.pulse_timer=20; game.arena.set_physics_process(true); game.pause_game()
	var elapsed: float=game.arena.elapsed
	await physics_frame; await physics_frame
	check(game.arena.elapsed==elapsed and game.arena.pulse_timer==20,"pause freezes simulation and cooldown")
	game.unpause(); game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.state=="pause" and paused,"focus loss pauses")
	game.unpause(); game.active_controller=5; game.controller_changed(5,false)
	check(game.state=="pause","active disconnect pauses")
	game.unpause(); game.arena.set_physics_process(false)
	# Ten teaching waves, regular boss before 11, shop after boss.
	for w: int in range(1,11):
		game.run.wave=w; game.run.kind="normal"; game.run.pending=3; game.encounter_cleared()
		if w==5: check(game.state=="shop","shop after fifth wave")
	check(game.state=="boss_ready" and game.run.wave==10 and game.run.kind=="regular","boss between 10 and 11")
	game.run.pending=0; game.encounter_cleared()
	check(game.state=="shop" and game.run.wave==11,"shop after boss; next wave 11")
	game.run.wave=100; game.run.kind="normal"; game.encounter_cleared()
	check(game.run.kind=="super" and game.state=="boss_ready","single super replaces regular")
	game.encounter_cleared(); check(game.run.wave==101 and game.state=="shop","super continues to 101")
	for w: int in [1000,10000]:
		game.run.wave=w; game.run.kind="normal"; game.start_encounter(); game.arena._physics_process(0.02)
		check(game.arena.enemies.size()<=40 and is_finite(game.arena.enemies[0].hp),"late wave finite bounded %d"%w)
	# Input maps reach correct movement in the live arena; rail clamps.
	for rail: int in range(4):
		game.run.rail=rail; game.arena.player_x=192; game.arena.movement_armed=true
		var action: String="move_right" if rail%2==0 else "move_down"
		Input.action_press(action); game.arena.move_player(0.1); Input.action_release(action)
		check(Rules.to_screen(Vector2(game.arena.player_x,352),rail).distance_to(Rules.to_screen(Vector2(192,352),rail))>20,"live input rail %d"%rail)
		game.arena.move_player(0); check(game.arena.player_x>=20 and game.arena.player_x<=364,"rail bounds")
	game.run.rail=0; game.open_portal(2)
	check(game.state=="transition" and game.run.rail==2 and game.arena.hostile.is_empty(),"automatic shift commits rail and clears combat")
	Input.action_press("move_right"); Input.action_press("fire"); game._physics_process(2)
	check(game.state=="transition" and not game.arena.active,"completed animation waits for held directions and fire")
	Input.action_release("move_right"); Input.action_release("fire"); game._physics_process(0.02)
	check(game.state=="combat" and game.arena.invulnerable==1,"safe automatic shift resume")
	for source: int in range(4):
		for destination: int in range(4):
			game.run.rail=source; game.open_portal(destination); game._physics_process(1.3)
			check(game.state=="combat" and game.run.rail==destination and is_equal_approx(game.display.rotation,Rules.angle(destination)),"automatic transition %d to %d"%[source,destination])
			check(game.hud.rotation==0 and game.arena.rotation==0,"HUD and simulation stay upright")
	game.new_run(); game.run.wave=6
	for source: int in range(4):
		game.run.rail=source
		var destinations: Dictionary={}; var all_other: bool=true; var repeatable: bool=true; var positions: Dictionary={}
		for seed_value: int in range(64):
			game.run.seed_value=seed_value
			var choice: Dictionary=game.portal_choice()
			destinations[choice.rail]=true; positions[int(choice.x)]=true
			if int(choice.rail)==source or int(choice.rail) not in range(4) or choice.x<48 or choice.x>336: all_other=false
			if choice!=game.portal_choice(): repeatable=false
		check(all_other and destinations.size()==3 and positions.size()>20,"shift varies rail and entry position, never stays on current rail %d"%source)
		check(repeatable,"shift choice stable before commit rail %d"%source)
		game.offer_or_continue(); game.update_hud()
		var selected: int=game.portal_destination; var entry: float=game.run.entry_x
		check(game.state=="transition" and game.transition_overlay.visible and not game.menu.visible and not game.arena.active,"wave-five offer starts automatic animation rail %d"%source)
		var confirm := InputEventAction.new(); confirm.action="confirm"; confirm.pressed=true
		game._input(confirm)
		check(game.state=="transition" and game.run.rail==selected,"Space/Confirm cannot skip or cancel switch rail %d"%source)
		game._physics_process(0.5)
		check(game.transition_overlay.progress>0 and game.display.scale.x<1 and not is_equal_approx(game.display.rotation,Rules.angle(source)),"screen animates while combat is stopped rail %d"%source)
		game.pause_game(); var remaining: float=game.transition_time; game._physics_process(0.5)
		check(game.transition_time==remaining,"pause freezes shift animation rail %d"%source)
		game.unpause(); game._physics_process(1.3)
		check(game.state=="combat" and game.run.rail==selected and game.arena.player_x==entry and game.arena.invulnerable==1,"random rail and entry position resume safely rail %d"%source)
		check(game.display.scale==Vector2.ONE and game.display.modulate==Color.WHITE and not game.transition_overlay.visible,"transition restores normal display rail %d"%source)
		game.run.wave=6
	game.open_random_portal(); var committed: Dictionary=game.profile.checkpoint.duplicate(true)
	game.show_title(); game.resume_run()
	check(game.run.rail==int(committed.rail) and game.arena.player_x==float(committed.entry_x),"title and resume cannot evade committed random switch")
	var key := InputEventKey.new(); key.physical_keycode=KEY_Q
	check(InputRouter.bind("fire",key,game.profile.settings.bindings),"remap accepted")
	check(not InputRouter.bind("special",key,game.profile.settings.bindings),"binding conflict detected")
	game.show_settings("title"); await process_frame
	check(root.gui_get_focus_owner() is Button,"settings explicit focus")
	game.on_death(); check(game.profile.checkpoint.is_empty(),"death clears checkpoint")
	var retained: Array=game.profile.levels.duplicate(); game.new_run()
	check(game.run.wave==1 and game.profile.levels==retained,"restart retains progression")
	game.queue_free(); await process_frame
	# Validate grids, transparent edges, palette and frame continuity for every sheet.
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json"))
	var contact := Image.create_empty(576,ceili(manifest.size()/3.0)*96,false,Image.FORMAT_RGBA8)
	for i: int in range(manifest.size()):
		var entry: Dictionary=manifest[i]; var image := Image.new(); image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://"+entry.path))
		var frame_size: int=int(entry.frame_size[0]); var frame_count: int=int(entry.grid[0])
		var imported: Image = load("res://"+entry.path).get_image(); imported.convert(Image.FORMAT_RGBA8)
		var import_matches: bool = true
		for y: int in range(frame_size):
			for px: int in range(frame_size*frame_count):
				if image.get_pixel(px,y).a!=imported.get_pixel(px,y).a: import_matches=false
		check(import_matches,"import alpha mask "+entry.path)
		check(image.get_size()==Vector2i(frame_size*frame_count,frame_size),"sheet grid "+entry.path)
		var colors: Dictionary={}; var empty_edges: bool=true
		for y: int in range(frame_size):
			for px: int in range(frame_size*frame_count):
				var color: Color=image.get_pixel(px,y)
				if color.a>0: colors[color.to_html()]=true
				if (y==0 or y==frame_size-1 or px%frame_size==0 or px%frame_size==frame_size-1) and color.a>0: empty_edges=false
		check(colors.size()<= [1,3,15,31,63,63,63][int(entry.era)],"palette limit "+entry.path)
		var palette: Dictionary={}
		for rgba: Array in entry.palette: palette[Color8(int(rgba[0]),int(rgba[1]),int(rgba[2]),int(rgba[3])).to_html()]=true
		var listed: bool=true
		for color: String in colors:
			if not palette.has(color): listed=false
		check(listed,"colors match manifest palette "+entry.path)
		check(empty_edges,"frame boundaries transparent "+entry.path)
		contact.blit_rect(image,Rect2i(0,0,frame_size*2,frame_size),Vector2i((i%3)*192,(i/3)*96))
	contact.save_png("res://builds/art-contact-sheet.png")
	var summary: String="%d checks; %d failures\n"%[checks,failures.size()]+"\n".join(failures)
	print(summary)
	quit(0 if failures.is_empty() else 1)
