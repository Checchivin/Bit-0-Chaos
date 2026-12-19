extends SceneTree
var game: Control
var failures: Array[String] = []
var checks: int = 0
func verify(value: bool, text_value: String) -> void:
	checks+=1
	if not value: failures.append(text_value); printerr("FAIL "+text_value)
func _initialize() -> void: call_deferred("test_play")
func press_key(key: Key) -> void:
	var event := InputEventKey.new(); event.physical_keycode=key; event.keycode=key; event.pressed=true; Input.parse_input_event(event)
	await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame
func press_pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new(); event.button_index=code; event.pressed=true; Input.parse_input_event(event)
	await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame
func test_play() -> void:
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame; await process_frame
	game.profile.path="res://builds/playthrough-profile.json"; game.profile.checkpoint={}; game.profile.bits=100; game.profile.levels=[0,0,0]; game.show_title()
	game.audio.volume=0; await process_frame; await process_frame
	verify(root.gui_get_focus_owner() is Button,"title focus")
	await press_key(KEY_DOWN); await press_key(KEY_ENTER)
	verify(game.state=="hangar","keyboard opens hangar")
	var bits: int=game.profile.bits
	await press_key(KEY_ENTER)
	verify(game.profile.bits==bits and root.gui_get_focus_owner().text.begins_with("Buy Hull"),"track activation focuses Buy without spending Bits")
	await press_key(KEY_ENTER)
	verify(game.profile.bits==bits-25 and int(game.profile.levels[0])==1,"keyboard purchases")
	await press_key(KEY_ESCAPE); verify(game.state=="title","keyboard back restores the Hangar action")
	await press_pad(JOY_BUTTON_DPAD_UP); await press_pad(JOY_BUTTON_A); verify(game.state=="combat","synthetic gamepad confirm launches")
	await press_pad(JOY_BUTTON_START); verify(game.state=="pause","synthetic gamepad pause")
	await press_pad(JOY_BUTTON_A); verify(game.state=="combat","synthetic gamepad resumes focused menu")
	# A seeded accelerated combat session with base cannon and pulse. Bot follows enemies.
	game.arena.set_physics_process(false); game.set_physics_process(false)
	game.profile.levels[0]=100000; game.run.seed_value=4242; game.profile.settings.auto_fire=true; game.arena.fire_armed=true; game.run.health=1000000
	var total_ticks: int=0; var peaks := Vector3i.ZERO; var escaped: int=0
	for wave: int in range(1,11):
		game.run.wave=wave; game.run.kind="normal"; game.start_encounter()
		game.arena.fire_armed=true
		var tick: int=0
		while game.arena.active and tick<15000:
			if not game.arena.enemies.is_empty():
				var target: Actor=game.arena.enemies[0]
				game.arena.player_x=move_toward(game.arena.player_x,target.position.x,230.0/60)
			if game.arena.enemies.size()>=5 and game.arena.pulse_timer<=0: game.arena.special()
			game.arena._physics_process(1.0/60)
			tick+=1
		verify(tick<15000,"combat wave %d terminates"%wave)
		total_ticks+=tick
		await process_frame
	verify(game.state=="boss_ready" and game.run.kind=="regular","natural wave10 clear schedules boss")
	game.start_encounter(); game.arena.fire_armed=true
	var boss_ticks: int=0
	while game.arena.active and boss_ticks<20000:
		if not game.arena.enemies.is_empty(): game.arena.player_x=move_toward(game.arena.player_x,game.arena.enemies[0].position.x,230.0/60)
		if game.arena.elapsed>1 and game.arena.pulse_timer<=0: game.arena.special()
		game.arena._physics_process(1.0/60); boss_ticks+=1
	verify(boss_ticks<20000 and game.run.wave==11 and game.state=="era_reveal" and game.profile.highest_era==1,"cannon and pulse defeat Swarm Mother and escorts, revealing earned First Signal")
	verify(game.profile.bits>100,"encounter rewards earned")
	verify(game.arena.high_water.x<=40 and game.arena.high_water.y<=200 and game.arena.high_water.z<=300,"bounded session entities")
	var report: String="%d checks; %d failures\nAccelerated fixed-step combat: %.1f simulated seconds.\nPeak enemies/friendly/hostile: %s\nSynthetic keyboard/gamepad events exercised Godot Control focus and activation.\nNo physical controller or human playtest. Bot health raised to isolate encounter completion.\n" % [checks,failures.size(),(total_ticks+boss_ticks)/60.0,str(game.arena.high_water)]
	print(report+"\n".join(failures))
	game.queue_free(); await process_frame; quit(0 if failures.is_empty() else 1)
