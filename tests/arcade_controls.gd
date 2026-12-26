extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run_checks")

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL: "+message)
		failures+=1

func pad(code: int, device: int=3) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device=device
	event.button_index=code
	event.pressed=true
	return event

func axis(code: int, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device=3
	event.axis=code
	event.axis_value=value
	return event

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=true
	return event

func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await process_frame
	await process_frame

func tap(event: InputEvent) -> void:
	await send(event)
	var release := event.duplicate()
	if release is InputEventJoypadMotion: release.axis_value=0.0
	else: release.pressed=false
	await send(release)

func run_checks() -> void:
	if "--sandbox-profile" not in OS.get_cmdline_user_args():
		printerr("Requires --sandbox-profile"); quit(1); return
	var folder := ProjectSettings.globalize_path("res://builds/cabinet-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	var game: Control=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(pad(JOY_BUTTON_A,5).is_action_pressed("fire"),"Other controller IDs can fire")
	await tap(pad(JOY_BUTTON_DPAD_DOWN))
	check(root.gui_get_focus_owner().text=="Settings","D-pad navigates on controller 3")
	await tap(pad(JOY_BUTTON_A))
	await tap(pad(JOY_BUTTON_A))
	check(game.state=="controls_settings","Controller can open controls")
	game.start_cabinet_setup()
	await tap(axis(2,0.32))
	check(game.cabinet_inputs.is_empty(),"Ignore drift")
	await send(axis(2,-1))
	await send(axis(2,-0.91))
	check(game.cabinet_inputs.size()==1,"Held direction cannot advance twice")
	await send(axis(2,0))
	await tap(axis(2,-1))
	check(game.cabinet_inputs.size()==1,"Reject duplicate directions")
	await tap(key(KEY_ESCAPE))
	check(game.state=="controls_settings" and game.profile.settings.bindings.is_empty(),"Cancel discards partial setup")
	game.start_cabinet_setup()
	await send(pad(JOY_BUTTON_B))
	await tap(pad(JOY_BUTTON_START))
	var released := pad(JOY_BUTTON_B)
	released.pressed=false
	await send(released)
	check(game.state=="controls_settings" and game.profile.settings.bindings.is_empty(),"Cancel from a gamepad without saving")
	game.start_cabinet_setup()
	for event in [axis(2,-1),axis(2,1),axis(3,-1),axis(3,1),pad(1),pad(0),pad(6),pad(6)]:
		await tap(event)
	check(game.state=="controls_settings" and game.cabinet_inputs.is_empty(),"Completed eight prompts")
	check(pad(1,7).is_action_pressed("ui_accept") and pad(1,7).is_action_pressed("fire") and not pad(1).is_action_pressed("back"),"Swap gamepad buttons across devices")
	check(pad(6).is_action_pressed("pause") and pad(6).is_action_pressed("ui_cancel"),"Shared Pause and Back")
	check(key(KEY_SPACE).is_action_pressed("fire"),"Gamepad setup preserves keyboard")
	check(axis(2,-1).is_action_pressed("ui_left") and not axis(2,-1).is_action_pressed("move_right"),"Axis sign matters")
	await send(axis(2,1))
	check(InputRouter.vector().x>0.9,"Live movement on another controller")
	await send(axis(2,0))
	game.show_save_select()
	game.show_name_entry()
	await tap(key(KEY_A))
	check(game.pilot_entry.value=="A","Gamepad-only setup keeps WASD available for typing names")
	game.save_pilot_name("ACE")
	var id: String=game.active_save
	check(pad(1).is_action_pressed("fire") and axis(3,1).is_action_pressed("move_down"),"New pilot inherits lobby arcade mapping")
	game.show_settings("title")
	game.show_controls()
	game.show_remap("special")
	await tap(axis(5,1))
	game.show_remap("fire")
	await tap(axis(4,1))
	check(axis(5,1).is_action_pressed("special") and axis(4,1).is_action_pressed("fire"),"Individual remap accepts consecutive axes")
	game.start_cabinet_setup()
	for code in [KEY_J,KEY_L,KEY_I,KEY_K,KEY_Z,KEY_X,KEY_1,KEY_5]:
		await tap(key(code))
	game.show_save_select()
	check(pad(1,2).is_action_pressed("fire") and not key(KEY_Z).is_action_pressed("fire"),"Lobby controls independent from pilot")
	game.load_save(id)
	check(key(KEY_Z).is_action_pressed("fire") and key(KEY_Z).is_action_pressed("ui_accept") and key(KEY_J).is_action_pressed("ui_left"),"Pilot encoder mapping survives disk reload")
	check(pad(1).is_action_pressed("fire"),"Keyboard setup preserves gamepad")
	await tap(key(KEY_F10))
	check(pad(0).is_action_pressed("fire") and key(KEY_SPACE).is_action_pressed("fire") and not key(KEY_Z).is_action_pressed("fire"),"Reset restores defaults")
	game.queue_free()
	await process_frame
	await create_timer(0.4).timeout
	print("%d arcade checks; %d failures"%[checks,failures])
	quit(1 if failures else 0)
