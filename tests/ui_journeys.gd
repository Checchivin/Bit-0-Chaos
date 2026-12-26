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
	for node: Node in game.menu_nodes():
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

func check_arcade_layout(screen: String) -> void:
	var artwork: Control=game.title_art
	var bounds := Rect2(0,0,1100,860)
	check(game.state==screen and artwork.visible and artwork.screen==screen and artwork.heading!=null and not game.menu_title.visible,"%s uses one arcade heading"%screen)
	check(bounds.encloses(game.menu.get_global_rect()) and not game.menu_scroll.get_v_scroll_bar().visible,"%s actions fit without scrolling"%screen)

func browse_gallery() -> void:
	var before := JSON.stringify(game.profile.data())
	var saved := FileAccess.get_file_as_bytes(game.profile.path)
	await choose("Era Gallery",true)
	check_arcade_layout("visual_menu")
	check(game.gallery.choice==-1 and game.gallery.era==1 and button_named("Color Arcade").disabled,"Auto previews the latest earned era and future eras stay locked")
	check(game.gallery.field.sky.material!=game.arena.starfield.sky.material,"Gallery starfield has independent shader state")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(game.gallery.choice==0 and game.gallery.replay_button.disabled and game.arena.era==1 and game.audio.music_key=="0/music_menu","Monochrome previews independently and has no transition")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(current_focus()=="Apply Monochrome","Right moves from the preview to Apply")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(game.audio.music_key=="0/music_combat","Music switches to the combat loop")
	await pad(JOY_BUTTON_A)
	check(game.audio.music_key=="0/music_boss","Music switches to the boss loop")
	await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(game.gallery.choice==1 and game.audio.music_key=="1/music_boss","Browsing eras preserves the selected track")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(game.state=="era_reveal" and game.pilot_art.reveal.replay and game.reveal_button.text=="Continue","Replay respects reduced effects")
	await pad(JOY_BUTTON_B)
	check(game.state=="visual_menu" and game.gallery.choice==1 and current_focus()=="Replay transition" and game.audio.music_key=="1/music_boss","Back returns to the same gallery choice, track and action")
	await pad(JOY_BUTTON_B)
	check(game.state=="hangar" and current_focus()=="Era Gallery" and game.audio.music_key=="1/music_menu","Leaving the gallery restores the Hangar theme and focus")
	check(before==JSON.stringify(game.profile.data()) and saved==FileAccess.get_file_as_bytes(game.profile.path),"Preview and replay leave pilot progress and save bytes untouched")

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
	check(game.state=="save_select" and current_focus()=="Create pilot" and game.active_save.is_empty() and flight_hidden(),"Fresh launch asks for a pilot before the title")
	check_arcade_layout("save_select")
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
	check(game.state=="save_select" and current_focus()=="Settings" and not DirAccess.dir_exists_absolute(game.saves.directory),"Pre-pilot settings are usable and Back creates no pilot")
	await retire_game()
	await boot()
	check(game.state=="save_select" and current_focus()=="Create pilot" and game.profile.settings.reduced_effects and game.profile.settings.volume==0.5,"Restarting before pilot creation retains lobby settings without creating a pilot")
	await pad(JOY_BUTTON_A)
	check(game.state=="pilot_name" and current_focus()=="A" and game.active_save.is_empty(),"Name entry precedes pilot creation")
	await pad(JOY_BUTTON_A)
	await key(KEY_C)
	await key(KEY_E)
	await key(KEY_ENTER)
	check(game.state=="title" and current_focus()=="Start run" and game.profile.display_era()==0 and game.title_art.material!=null and game.active_save=="1" and game.profile.checkpoint.is_empty(),"Creation opens the monochrome title before starting a run")
	await pad(JOY_BUTTON_A)
	check(game.state=="combat" and game.run.wave==1 and game.saves.entries().size()==1,"Create and Start launch Wave 1 on one pilot")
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
		if wave < 5:
			game.update_hud()
			check(game.hud.cleared_wave==wave and game.hud.clear_banner!=null and game.state=="combat","Clear banner leaves wave %d playable"%(wave+1))
	check(game.state=="shop" and game.run.wave==6 and game.bank_message.ends_with("Bits banked") and flight_hidden(),"Wave 5 settles to the Hangar and hides every flight layer")
	await settled_frames()
	check_arcade_layout("shop")
	check(game.pilot_art.receipt==game.bank_message and game.pilot_art.wave==5,"The upgrade stop shows the settled reward and completed wave")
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
	check_arcade_layout("pause")
	check(game.title_art.z_index>game.dimmer.z_index and game.title_art.z_index<game.menu.z_index,"Pause artwork sits between dimmed combat and the actions")
	await choose("Settings",true)
	check_arcade_layout("settings")
	await choose("Controls",true)
	check_arcade_layout("controls_settings")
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
	check(game.state=="save_select" and game.active_save.is_empty() and current_focus().begins_with("ACE"),"Restart highlights the remembered pilot without loading it")
	await key(KEY_ENTER)
	check(game.state=="title" and game.active_save=="1" and current_focus()=="Continue wave 6","Choosing a pilot opens its actual next action")
	await key(KEY_ENTER)
	check(game.state=="combat" and game.profile.checkpoint==boundary and InputRouter.binding_text("fire",false)=="Q","Reload resumes the same wave, rail and personal binding")
	game.run.wave=10; game.run.kind="normal"
	game.start_encounter()
	game.run.pending=7
	game.encounter_cleared()
	await settled_frames()
	check_arcade_layout("boss_ready")
	check(current_focus()=="Engage" and game.pilot_art.briefing and game.pilot_art.wave==10,"Boss briefing identifies the wave and focuses Engage")
	check(game.state=="boss_ready" and game.pilot_art.boss==8 and flight_hidden(),"The required milestone boss has an illustrated briefing")
	game.show_title()
	await settled_frames()
	await key(KEY_ENTER)
	check(game.run.kind=="regular" and game.run.wave==10 and game.audio.context=="boss" and not game.pilot_art.visible,"Continuing a boss checkpoint starts the original boss with boss audio")
	game.run.pending=37
	var wallet: int=game.profile.bits
	game.arena.invulnerable=0
	game.arena.hit_player(99999)
	await settled_frames()
	check_arcade_layout("death")
	check(game.result_values==["010","%06d"%game.run.score,"%06d"%wallet] and current_focus().begins_with("Retry"),"Game over shows the final wave, score and banked wallet with Retry selected")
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
	check_arcade_layout("hangar")
	var prior_notice: String=game.notice
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.notice==prior_notice and not paused,"Switching apps in the Hangar preserves the menu notice")
	var details: String=game.pilot_art.detail
	check(details.contains("175 → 190") and details.contains("Wing braces") and details.contains("281 Bits") and details.contains("273 more Bits needed"),"Hull 5 preview shows exact live stats, price, detail and shortfall")
	check(game.era_conditions().contains("15 of 18") and game.era_conditions().contains("Wave 30"),"Hangar lists separate Color Arcade rank and boss gates")
	check(button_named("Buy Hull").disabled and button_named("Buy Hull").focus_mode==Control.FOCUS_NONE,"Unavailable purchases cannot receive focus or activate")
	var current: Array=game.profile.levels.duplicate()
	await choose("Weapons")
	check(game.profile.levels==current and game.pilot_art.part==1,"Track focus and confirm preview without purchasing")
	await browse_gallery()
	game.show_title()
	await choose("Pilots")
	check(game.state=="save_select" and flight_hidden() and button_named("ACE").icon!=null,"Pilots lists real ship portraits with no combat layers")
	check_arcade_layout("save_select")
	await choose("Manage pilot",true)
	await choose("ACE",true)
	await choose("Delete ACE",true)
	check(game.state=="save_delete_confirm" and current_focus()=="Cancel","Manage leads to the exact pilot's Cancel-first delete confirmation")
	await pad(JOY_BUTTON_B)
	check(game.saves.exists("1"),"Canceling deletion preserves the pilot")
	await choose("Manage pilot")
	await choose("ACE")
	await choose("Delete ACE")
	await choose("Delete ACE")
	check(not game.saves.exists("1"),"Deliberate deletion archives the chosen pilot")
	check(game.saves.create_slot()=="1" and not game.saves.remembered_pilot().is_empty(),"A replacement can reuse the vacated slot without changing the remembered identity")
	await retire_game()
	await boot()
	check(game.state=="save_select" and game.active_save.is_empty() and game.saves.entries().size()==1,"A reused remembered slot routes to Pilots without silently selecting the replacement")
	game.create_save()
	game.profile.highest_era=4
	game.profile.levels=[14,14,14]
	game.profile.completed_boss_wave=100
	game.change_save()
	await settled_frames()
	check(button_named("Pilot 2").material==null and button_named("Pilot 1").material!=null,"Pilot rows preview each save's own palette")
	check(current_focus().begins_with("Pilot 2") and game.active_save.is_empty(),"The second pilot can be highlighted without activation")
	await key(KEY_ENTER)
	check(game.state=="title" and game.arena.era==4 and game.title_art.material==null,"A progressed pilot restores the full-color menu and arena")
	game.change_save()
	await choose("Pilot 1")
	check(game.arena.era==0 and game.title_art.material!=null and game.hud.material==game.title_art.material,"Switching back resets both menu and HUD palettes")
	await retire_game()
	print("%d UI journey checks; %d failures"%[checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
