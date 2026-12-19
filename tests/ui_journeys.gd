extends SceneTree

var game: Control
var folder: String
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("journey")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: "+message)

func button_named(prefix: String) -> Button:
	for node: Node in game.menu_box.get_children():
		if node is Button and node.text.begins_with(prefix): return node
	return null

func current_focus() -> String:
	var focused: Control=root.gui_get_focus_owner()
	return focused.text if focused is Button else ""

func settled_frames() -> void:
	await process_frame
	await process_frame

func key(code: Key) -> void:
	var press := InputEventKey.new()
	press.keycode=code; press.physical_keycode=code; press.pressed=true
	Input.parse_input_event(press)
	await settled_frames()
	press=press.duplicate(); press.pressed=false
	Input.parse_input_event(press)
	await settled_frames()

func pad(code: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index=code; press.pressed=true
	Input.parse_input_event(press)
	await settled_frames()
	press=press.duplicate(); press.pressed=false
	Input.parse_input_event(press)
	await settled_frames()

func stick(axis: JoyAxis, strength: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis=axis; event.axis_value=strength
	Input.parse_input_event(event)
	await settled_frames()

func choose(prefix: String, controller: bool = false) -> void:
	await settled_frames()
	var item: Button=button_named(prefix)
	if item==null:
		check(false,"Missing action %s on %s"%[prefix,game.state])
		return
	item.grab_focus()
	if controller: await pad(JOY_BUTTON_A)
	else: await key(KEY_ENTER)

func boot() -> void:
	game=load("res://scenes/main.tscn").instantiate()
	game.saves.directory=folder.path_join("saves")
	game.saves.legacy_path=folder.path_join("dev-profile.json")
	game.saves.legacy_reports=folder.path_join("playtests")
	root.add_child(game)
	await settled_frames()
	game.arena.set_physics_process(false)
	game.set_physics_process(false)

func retire_game() -> void:
	game.audio.reset()
	await create_timer(0.5).timeout
	game.free()
	await process_frame

func flight_hidden() -> bool:
	game.update_hud()
	return not game.display.visible and not game.hud.visible and not game.sidebar.visible and not game.hint.visible and not game.boss_bar.visible

func clear_normal() -> void:
	var wave: int=game.run.wave
	for step: int in range(180):
		if not game.arena.active: break
		game.arena._physics_process(0.1)
		if game.run.wave!=wave: break
		for enemy: Actor in game.arena.enemies.duplicate():
			game.arena.damage_enemy(enemy,100000)

func journey() -> void:
	folder=ProjectSettings.globalize_path("res://builds/ui-journey-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(folder)
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	await boot()
	check(game.state=="startup_title" and current_focus()=="Start run" and flight_hidden(),"Fresh normal scene owns the opening logo, scout and focused Start run")
	await stick(JOY_AXIS_LEFT_Y,0.95)
	await stick(JOY_AXIS_LEFT_Y,0.0)
	check(current_focus()=="Settings","The analog stick navigates the actual opening controls")
	await key(KEY_ENTER)
	await choose("Audio")
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(game.state=="settings" and current_focus()=="Audio","Backing out restores the category that opened Audio")
	await choose("Display and effects")
	await choose("Reduced effects")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(game.state=="startup_title" and current_focus()=="Settings" and not DirAccess.dir_exists_absolute(game.saves.directory),"Pre-pilot settings are usable and Back creates no pilot")
	await retire_game()
	await boot()
	check(game.state=="startup_title" and current_focus()=="Start run" and game.profile.settings.reduced_effects and game.profile.settings.volume==0.5,"Restarting before pilot creation retains lobby settings without creating a pilot")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	check(game.state=="combat" and game.run.wave==1 and game.saves.entries().size()==1,"One Start activation creates one pilot and starts Wave 1; repeat does not create a second")
	var disk: Profile=game.saves.load_slot("1")
	check(disk.settings.volume==0.5 and disk.settings.reduced_effects and disk.checkpoint.wave==1,"The first pilot inherits pre-pilot options and a Wave 1 checkpoint")
	check(game.display.visible and game.hud.visible and not game.pilot_art.visible and game.display.size==Vector2(768,768) and game.viewport.size==Vector2i(384,384),"Flight uses the upright HUD and 2× logical battlefield")
	game.arena._physics_process(0.55)
	var x_before: float=game.arena.player_x
	await stick(JOY_AXIS_LEFT_X,0.9)
	game.arena._physics_process(0.10)
	await stick(JOY_AXIS_LEFT_X,0.0)
	check(game.arena.player_x>x_before and game.input_gamepad,"Analog input moves the ship and selects controller teaching")
	game._physics_process(0.1)
	check(game.lesson_key=="move" and game.hint.text.to_lower().contains("stick"),"The first movement guide uses the active controller")
	game.arena.recycle_enemy(game.arena.enemies[0])
	check("return" in game.lesson_queue,"The return guide is triggered by an actual recycled target")
	for wave: int in range(1,6):
		check(game.run.wave==wave and game.arena.active,"Wave %d is reached through the encounter loop"%wave)
		clear_normal()
	check(game.state=="shop" and game.run.wave==6 and game.bank_message.ends_with("Bits banked") and flight_hidden(),"Wave 5 settles to the Hangar and hides every flight layer")
	await settled_frames()
	check(current_focus()=="Continue to wave 6","Continue is focused even when no upgrades are purchased")
	var old_rail: int=game.run.rail
	await pad(JOY_BUTTON_A)
	check(game.state=="transition" and game.run.rail!=old_rail and game.transition_overlay.reduced and game.display.scale==Vector2.ONE,"First Chaos shift marks its new rail in reduced effects")
	Input.action_press("fire")
	game._physics_process(2.0)
	check(game.state=="transition" and game.transition_overlay.caption.text.contains("Release"),"Held fire keeps the transition at the neutral-input gate")
	Input.action_release("fire")
	game._physics_process(0.04)
	check(game.state=="combat" and game.run.wave==6 and int(game.profile.checkpoint.rail)==game.run.rail,"Releasing input enters the committed new rail")
	var boundary: Dictionary=game.profile.checkpoint.duplicate(true)
	await pad(JOY_BUTTON_START)
	check(game.state=="pause" and game.dimmer.visible and game.display.visible and paused,"Pause dims the frozen battlefield")
	await choose("Settings",true)
	await choose("Controls",true)
	await choose("Fire",true)
	await key(KEY_Q)
	check(game.state=="controls_settings" and current_focus().begins_with("Fire"),"Remap returns to the action and visibly restores its focus")
	await choose("Pulse")
	await key(KEY_Q)
	check(game.state=="remap_settings" and game.menu_box.get_child(1).text.contains("already in use"),"Conflicting remaps explain the problem without replacing the action")
	await key(KEY_ESCAPE)
	check(game.state=="controls_settings" and current_focus().begins_with("Pulse") and InputRouter.binding_text("special",false)=="Shift","Canceling a conflict restores focus and the stored binding")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(paused and game.state=="pause" and current_focus()=="Settings","Nested Back restores Pause and does not unfreeze flight")
	game.active_controller=0
	game.controller_changed(0,false)
	game.controller_changed(0,true)
	button_named("Resume").grab_focus()
	await pad(JOY_BUTTON_A)
	check(paused and game.reconnect_neutral_frames>0,"Held confirm during reconnection cannot resume flight")
	game._physics_process(0.03)
	game._physics_process(0.03)
	check(paused and not game.arena.fire_armed,"A neutral reconnect does not unpause or fire")
	await choose("Resume")
	check(not paused and game.state=="combat" and not game.arena.fire_armed,"Resume is explicit and requires neutral input")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.state=="pause" and paused,"Focus loss freezes the attempt")
	await choose("Return to menu")
	check(game.menu_box.get_child(1).text.contains("wave 6") and current_focus()=="Keep paused","Leave confirmation describes the committed encounter")
	await choose("Return to menu")
	check(game.state=="title" and game.profile.checkpoint==boundary and flight_hidden(),"Leaving shows the pilot's home and preserves the boundary")
	await settled_frames()
	await choose("New run")
	check(current_focus()=="Cancel" and game.profile.checkpoint==boundary,"New run requires confirmation and defaults to Cancel")
	await key(KEY_ENTER)
	check(game.state=="title" and game.profile.checkpoint==boundary,"Cancel leaves the checkpoint unchanged")
	await retire_game()
	await boot()
	check(game.state=="title" and game.active_save=="1" and current_focus()=="Continue wave 6","Restart opens the remembered pilot directly at its actual next action")
	await key(KEY_ENTER)
	check(game.state=="combat" and game.profile.checkpoint==boundary and InputRouter.binding_text("fire",false)=="Q","Reload resumes the same wave, rail and personal binding")
	game.run.wave=10; game.run.kind="normal"
	game.start_encounter()
	game.run.pending=7
	game.encounter_cleared()
	check(game.state=="boss_ready" and game.pilot_art.boss==8 and flight_hidden(),"The required milestone boss has an illustrated briefing")
	game.show_title()
	await settled_frames()
	await key(KEY_ENTER)
	check(game.run.kind=="regular" and game.run.wave==10 and game.audio.context=="boss" and not game.pilot_art.visible,"Continuing a boss checkpoint starts the original boss with boss audio")
	game.run.pending=37
	var wallet: int=game.profile.bits
	game.arena.invulnerable=0
	game.arena.hit_player(99999)
	check(game.state=="death" and game.death_loss==37 and game.menu_box.get_child(1).text.contains("37 unbanked Bits") and game.profile.bits==wallet and game.profile.checkpoint.is_empty(),"Death shows forfeited pending Bits and preserves the banked wallet")
	await choose("Visit Hangar")
	check(game.state=="hangar" and game.hangar_return=="death" and flight_hidden(),"Results open the shared Hangar with a return destination")
	await key(KEY_ESCAPE)
	check(game.state=="death" and current_focus()=="Visit Hangar","Hangar Back restores the results and focus")
	await choose("Retry")
	check(game.state=="combat" and game.run.wave==1 and game.profile.bits==wallet,"Retry starts Wave 1 with permanent progress")
	game.profile.levels=[5,5,5]; game.profile.highest_era=1; game.profile.bits=8
	game.enter_hangar("title")
	await settled_frames()
	var details: String=game.pilot_art.detail
	check(details.contains("175 → 190") and details.contains("Wing braces") and details.contains("281 Bits") and details.contains("273 more Bits needed"),"Hull 5 preview shows exact live stats, price, detail and shortfall")
	check(game.era_conditions().contains("15 of 18") and game.era_conditions().contains("Wave 30"),"Hangar lists separate Color Arcade rank and boss gates")
	check(button_named("Buy Hull").disabled and button_named("Buy Hull").focus_mode==Control.FOCUS_NONE,"Unavailable purchases cannot receive focus or activate")
	var current: Array=game.profile.levels.duplicate()
	await choose("Weapons")
	check(game.profile.levels==current and game.pilot_art.part==1,"Track focus and confirm preview without purchasing")
	game.show_title()
	await choose("Pilots")
	check(game.state=="save_select" and flight_hidden() and button_named("Pilot 1").icon!=null,"Pilots lists real ship portraits with no combat layers")
	await choose("Manage pilot",true)
	await choose("Pilot 1",true)
	await choose("Delete Pilot 1",true)
	check(game.state=="save_delete_confirm" and current_focus()=="Cancel","Manage leads to the exact pilot's Cancel-first delete confirmation")
	await pad(JOY_BUTTON_B)
	check(game.saves.exists("1"),"Canceling deletion preserves the pilot")
	await choose("Manage pilot")
	await choose("Pilot 1")
	await choose("Delete Pilot 1")
	await choose("Delete Pilot 1")
	check(not game.saves.exists("1"),"Deliberate deletion archives the chosen pilot")
	check(game.saves.create_slot()=="1" and not game.saves.remembered_pilot().is_empty(),"A replacement can reuse the vacated slot without changing the remembered identity")
	await retire_game()
	await boot()
	check(game.state=="save_select" and game.active_save.is_empty() and game.saves.entries().size()==1,"A reused remembered slot routes to Pilots without silently selecting the replacement")
	await retire_game()
	print("%d UI journey checks; %d failures"%[checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
