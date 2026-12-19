extends SceneTree

const SAVE: String="res://builds/chaos-shift-profile.json"
var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func key_event(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new(); event.physical_keycode=key; event.keycode=key; event.pressed=pressed
	Input.parse_input_event(event)
	await process_frame; await process_frame

func _initialize() -> void: call_deferred("run_tests")

func run_tests() -> void:
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile.path=SAVE; game.profile.levels=[0,0,0]; game.profile.settings.volume=0; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	for rail: int in range(4):
		game.new_run(); game.run.rail=rail; game.run.wave=5; game.encounter_cleared()
		verify(game.state=="shop","fifth wave retains upgrade shop rail %d"%rail)
		await process_frame; await process_frame
		var button: Button=game.menu_box.get_children()[-1] as Button
		button.grab_focus()
		await key_event(KEY_SPACE,true); await key_event(KEY_SPACE,false)
		var selected: int=game.run.rail; var entry: float=game.run.entry_x
		verify(game.state=="transition" and selected!=rail and not game.menu.visible,"actual Space on Continue begins required shift rail %d"%rail)
		var disk := Profile.new(); disk.path=SAVE; disk.load_profile()
		verify(int(disk.checkpoint.rail)==selected and float(disk.checkpoint.entry_x)==entry,"destination is on disk before animation finishes rail %d"%rail)
		await key_event(KEY_SPACE,false); await key_event(KEY_SPACE,true)
		verify(game.state=="transition" and game.run.rail==selected and not game.arena.active,"tapping Space again cannot skip switch rail %d"%rail)
		game._physics_process(0.6)
		verify(is_equal_approx(game.transition_overlay.progress,0.5) and is_equal_approx(game.display.scale.x,0.78) and game.arena.player_x==entry,"animation midpoint transforms arena and relocates player rail %d"%rail)
		game._physics_process(1)
		verify(game.state=="transition" and game.transition_time==0 and not game.arena.active,"holding Space after animation cannot fire into next wave rail %d"%rail)
		await key_event(KEY_SPACE,false); game._physics_process(1.0/60)
		verify(game.state=="combat" and game.run.rail==selected and game.arena.player_x==entry and game.arena.invulnerable==1,"release resumes only on assigned rail and position rail %d"%rail)
		game.run.wave=6; game.open_random_portal(); selected=game.run.rail; entry=game.run.entry_x
		game.pause_game(); game.show_title(); game.resume_run()
		verify(game.run.rail==selected and game.arena.player_x==entry,"pause/title/resume cannot restore old rail rail %d"%rail)
	# Failed saves must hold the animation, preserving its committed assignment in memory.
	game.new_run(); game.run.wave=6
	var choice: Dictionary=game.portal_choice()
	game.profile.path="res://builds/no-shift-save-directory/profile.json"; game.open_random_portal()
	verify(game.state=="save_error" and paused and not game.transition_overlay.visible,"failed destination save blocks animation")
	game.profile.path=SAVE
	await process_frame; await process_frame
	await key_event(KEY_ENTER,true); await key_event(KEY_ENTER,false)
	verify(game.state=="transition" and game.run.rail==int(choice.rail) and game.run.entry_x==float(choice.x),"actual Retry save retains assigned rail and position")
	var progress: float=game.transition_overlay.progress
	game.pause_game(); game._physics_process(1)
	verify(game.transition_overlay.progress==progress,"paused shift does not advance animation")
	game.unpause(); game._physics_process(1.3)
	verify(game.state=="combat" and game.display.scale==Vector2.ONE and game.display.modulate==Color.WHITE,"retry and pause leave no visual transform after completion")
	# Synthetic gamepad Confirm also has no route to a same-direction next wave.
	game.run.wave=6; var before: int=game.run.rail; game.open_random_portal()
	var pad := InputEventJoypadButton.new(); pad.button_index=JOY_BUTTON_A; pad.pressed=true
	Input.parse_input_event(pad); await process_frame
	verify(game.state=="transition" and game.run.rail!=before,"gamepad Confirm cannot skip assigned switch")
	pad=pad.duplicate(); pad.pressed=false; Input.parse_input_event(pad); await process_frame
	game._physics_process(1.3)
	verify(game.state=="combat" and game.run.rail!=before,"gamepad release resumes at the new rail")
	game.queue_free(); await process_frame
	var report: String="%d automatic-shift checks; %d failures\nSynthetic keyboard/gamepad input, not physical hardware.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
