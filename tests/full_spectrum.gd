extends SceneTree

var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func item(game: Control, prefix: String) -> Button:
	for node: Node in game.menu_nodes():
		if node is Button and node.text.begins_with(prefix): return node
	return null

func press_key(code: Key) -> void:
	var event := InputEventKey.new(); event.keycode=code; event.physical_keycode=code; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame; await process_frame

func press_pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new(); event.button_index=code; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame; await process_frame

func combat(game: Control) -> String:
	var actors: Array=[]
	for actor: Actor in game.arena.enemies:
		actors.append([actor.get_instance_id(),actor.kind,actor.position,actor.hp,actor.max_hp,actor.age,actor.shot_timer,actor.spec,actor.boss_phase,actor.boss_timer,actor.attack,actor.parts,actor.motion_rng.state,actor.boss_rng.state])
	return str([game.run.checkpoint(),game.run.pending,game.profile.bits,game.profile.levels,game.profile.highest_era,game.profile.checkpoint,game.arena.player_x,game.arena.pulse_timer,game.arena.invulnerable,game.arena.elapsed,game.arena.spawn_index,game.arena.plan,game.arena.shots,game.arena.hostile,game.arena.effects,actors])

func simulation(game: Control, era_value: int, reduced: bool) -> String:
	game.profile.highest_era=maxi(game.profile.highest_era,era_value)
	game.profile.settings.visual_era=era_value; game.profile.settings.reduced_effects=reduced; game.profile.settings.auto_fire=true
	game.new_run(); game.run.seed_value=4242; game.run.wave=22; game.start_encounter(); game.arena.fire_armed=true
	for tick: int in range(300):
		if tick==50: game.arena.special()
		game.arena._physics_process(1.0/60)
	var actors: Array=[]
	for actor: Actor in game.arena.enemies: actors.append([actor.kind,actor.position,actor.hp,actor.age,actor.motion_rng.state,actor.boss_rng.state if actor.kind>=8 else 0])
	return str([game.run.health,game.run.score,game.run.pending,game.arena.pulse_timer,game.arena.elapsed,game.arena.plan,actors,game.arena.shots,game.arena.hostile])

func run_tests() -> void:
	verify(Rules.era([14,14,13],80)==3 and Rules.era([14,14,14],80)==4 and int(Rules.DATA.available_eras)==7 and Visuals.era(4)==4,"Full Spectrum renders at the wave-80 hybrid requirement")
	var manifest: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json")); var families: int=0
	for entry: Dictionary in manifest:
		if int(entry.era)!=4: continue
		families+=1
		var frames: SpriteFrames=Visuals.frames(4,str(entry.id))
		verify(frames.get_frame_count("idle")==6 and frames.get_animation_speed("idle")==10 and int(entry.grid[0])==6 and frames.get_frame_texture("idle",5).get_size()==Vector2(int(entry.frame_size[0]),int(entry.frame_size[1])),"six native frames and manifest agree for "+str(entry.id))
	verify(families==30 and manifest.size()==210,"seven complete eras contain 210 sheets")
	for family: String in ["player","drone","diver","weaver","guardian","splitter","fragment","lancer","swarm_mother","prism_warden","scrap_colossus","chaos_engine"]:
		var before: Image=Visuals.texture(3,family).get_image(); var after: Image=Visuals.texture(4,family).get_image(); var changed: bool=false
		for y: int in range(after.get_height()):
			for x: int in range(after.get_height()):
				if before.get_pixel(x,y).a!=after.get_pixel(x,y).a: changed=true
		verify(changed,"Full Spectrum adds silhouette geometry for "+family)
	for family: String in ["swarm_mother","prism_warden","scrap_colossus","chaos_engine","pulse","explosion"]:
		var variants: Dictionary={}
		for frame: int in range(6): variants[Visuals.frames(4,family).get_frame_texture("idle",frame).get_image().get_data().hex_encode().sha256_text()]=true
		verify(variants.size()==6,"all six poses/effect frames differ for "+family)
	for family: String in ["player","weapon","engine"]:
		var variants: Dictionary={}
		for rank: int in [0,1,3,6,10]: variants[Visuals.component(4,family,rank).get_frame_texture("idle",0).get_image().get_data().hex_encode().sha256_text()]=true
		verify(variants.size()==5,"all owned component tiers remain distinct for "+family)
	var bounded: bool=true; var reduced_safe: bool=true; var pure: bool=true
	for tier: int in range(5):
		for progress: float in [0.0,0.08,0.35,0.7,1.0]:
			var geometry: Array[Dictionary]=CombatFX.pulse(4,progress,Vector2(192,352),tier,false)
			if geometry!=CombatFX.pulse(4,progress,Vector2(192,352),tier,false): pure=false
			if geometry.size()>33 or (progress==1 and not geometry.is_empty()): bounded=false
			if CombatFX.pulse(4,progress,Vector2(192,352),tier,true).size()!=(0 if progress==1 else 1): reduced_safe=false
			for phase: bool in [false,true]:
				var burst: Array[Dictionary]=CombatFX.burst(4,progress,Vector2(192,100),false,phase)
				if burst.size()>13 or CombatFX.burst(4,progress,Vector2.ZERO,true,phase).size()!=(0 if progress==1 else 1): bounded=false
				geometry.append_array(burst)
			for line: Dictionary in geometry:
				if line.points.size()>65 or line.width>2 or line.color.a<0 or line.color.a>1: bounded=false
				for point: Vector2 in line.points:
					if not point.is_finite() or point!=point.round(): bounded=false
	verify(bounded and pure and reduced_safe,"Full Spectrum geometry is deterministic, bounded, pixel-aligned and fully expires; Reduced effects retains one outline")
	verify(Visuals.accent(4)!=Visuals.threat(4) and Visuals.core(4)==Visuals.trim(4),"friendly power, hostile attacks and vulnerable cores have distinct colors")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile=Profile.new(); game.profile.path="res://builds/full-spectrum-profile.json"; game.arena.profile=game.profile; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	game.profile.levels=[10,10,10]; game.profile.highest_era=4; game.profile.bits=50000
	verify(game.profile.save() and game.profile.save(),"create qualified profile and backup")
	var primary: PackedByteArray=FileAccess.get_file_as_bytes(game.profile.path); var backup: PackedByteArray=FileAccess.get_file_as_bytes(game.profile.path+".bak")
	game.show_title(); game.update_hud()
	verify(game.arena.era==4 and not game.hud.visible and game.menu_box.get_child(1).text.contains("Full Spectrum"),"qualified Auto profiles immediately display the fifth era")
	verify(FileAccess.get_file_as_bytes(game.profile.path)==primary and FileAccess.get_file_as_bytes(game.profile.path+".bak")==backup,"existing profiles adopt Full Spectrum without migration or writes")
	verify(str(game.arena.weapon.sprite_frames.get_frame_texture("idle",5).atlas.resource_path).ends_with("era_04/weapon_4.png"),"owned top-rank components load the full six-frame family")
	game.show_shop(true); await process_frame; await process_frame
	verify(game.menu_box.get_child(1).text.contains("Next: Neon Overdrive") and game.menu_box.get_minimum_size().y<=500,"Full Spectrum hangar describes the next threshold and fits the viewport")
	game.show_visual_menu("hangar"); await process_frame; await process_frame
	verify(root.gui_get_focus_owner()==item(game,"Auto") and game.menu_box.get_minimum_size().y<=500,"Auto is focused and all seven choices fit the menu")
	var baseline: String=combat(game)
	await press_key(KEY_DOWN); await press_key(KEY_ENTER)
	verify(root.gui_get_focus_owner()==game.gallery.apply_button and game.gallery.era==0 and game.arena.era==4 and game.profile.settings.visual_era== -1,"inspect Monochrome without changing the active palette")
	await press_key(KEY_ENTER)
	verify(game.profile.settings.visual_era==0 and game.arena.era==0 and combat(game)==baseline,"choosing a row applies its own era without changing stats, currency or run")
	verify(root.gui_get_focus_owner()==item(game,"Monochrome") and (game.menu.get_theme_stylebox("panel") as StyleBoxFlat).border_color==Visuals.trim(0),"selected row receives focus and the menu adopts its theme")
	var disk := Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(disk.settings.visual_era==0 and disk.display_era()==0 and disk.highest_era==4,"manual style persists across reload without losing unlocked progress")
	var back := InputEventAction.new(); back.action="back"; back.pressed=true; game._input(back)
	verify(game.state=="hangar" and not paused and not game.arena.active,"Back from era choices restores the hangar")
	# Missing preference remains valid schema 1. Invalid/locked choices are rejected.
	var old: Dictionary=disk.data().duplicate(true); old.settings.erase("visual_era")
	verify(disk.valid(old),"schema-1 settings remain backward compatible without a preference")
	var legacy_path: String="res://builds/full-spectrum-legacy.json"
	var legacy_file := FileAccess.open(legacy_path,FileAccess.WRITE); legacy_file.store_string(JSON.stringify(old)); legacy_file.close()
	var legacy_bytes: PackedByteArray=FileAccess.get_file_as_bytes(legacy_path)
	var legacy := Profile.new(); legacy.path=legacy_path; legacy.load_profile()
	verify(not legacy.load_blocked and legacy.settings.visual_era== -1 and legacy.display_era()==4 and FileAccess.get_file_as_bytes(legacy_path)==legacy_bytes,"loading a pre-selector profile defaults to Auto without modifying its bytes")
	for invalid: Variant in [-2,5,1.5,"Auto",true]:
		var bad: Dictionary=old.duplicate(true); bad.settings.visual_era=invalid
		verify(not disk.valid(bad),"invalid visual preference is rejected: "+str(invalid))
	game.profile.settings.visual_era=-1; game.profile.highest_era=1; game.show_visual_menu("title")
	await process_frame; await process_frame
	primary=FileAccess.get_file_as_bytes(game.profile.path)
	verify(item(game,"Color Arcade").disabled and item(game,"Pixel Chaos").disabled and item(game,"Full Spectrum").disabled and not item(game,"First Signal").disabled,"locked choices show thresholds and are disabled")
	verify(not game.profile.select_visual_era(4) and not game.profile.select_visual_era(-2) and game.profile.settings.visual_era== -1 and FileAccess.get_file_as_bytes(game.profile.path)==primary,"backend rejects locked/out-of-range choices without a write")
	await press_pad(JOY_BUTTON_DPAD_DOWN); await press_pad(JOY_BUTTON_DPAD_DOWN); await press_pad(JOY_BUTTON_DPAD_DOWN)
	verify(root.gui_get_focus_owner()==item(game,"Back"),"gamepad navigation skips all five locked era rows")
	await press_pad(JOY_BUTTON_B); verify(game.state=="title","gamepad Back exits the era menu")
	game.profile.highest_era=4; game.profile.error=""; game.profile.path="res://builds/full-spectrum-missing-folder/profile.json"; game.arena.apply_art()
	game.select_visual_era(2)
	verify(game.profile.settings.visual_era== -1 and game.arena.era==4 and game.state=="visual_menu" and not game.profile.error.is_empty(),"failed preference save rolls back and leaves the active look intact")
	game.profile.path="res://builds/full-spectrum-profile.json"; game.select_visual_era(2)
	verify(game.profile.settings.visual_era==2 and game.arena.era==2 and game.profile.error.is_empty(),"retry after storage recovery applies and saves the choice")
	primary=FileAccess.get_file_as_bytes(game.profile.path); backup=FileAccess.get_file_as_bytes(game.profile.path+".bak")
	DirAccess.make_dir_absolute(game.profile.path+".bak.tmp"); game.select_visual_era(0)
	verify(game.profile.settings.visual_era==2 and game.arena.era==2 and FileAccess.get_file_as_bytes(game.profile.path)==primary and FileAccess.get_file_as_bytes(game.profile.path+".bak")==backup,"backup failure rolls the style back and preserves both committed save files")
	DirAccess.remove_absolute(game.profile.path+".bak.tmp"); game.select_visual_era(0)
	verify(game.profile.settings.visual_era==0 and game.arena.era==0 and game.profile.valid_file(game.profile.path),"a backup-failure retry commits the chosen style safely")
	# Unlocks follow permanent rank; a manually chosen older era survives them.
	game.profile.levels=[14,14,13]; game.profile.completed_boss_wave=80; game.profile.highest_era=3; game.profile.settings.visual_era=1; game.profile.checkpoint={}; game.purchase(2,true)
	verify(game.state=="era_reveal" and game.profile.highest_era==4 and game.arena.era==1 and game.menu_box.get_child(1).text.contains("chosen look is still First Signal"),"final purchase unlocks Full Spectrum while respecting a manual preference")
	verify(game.pilot_art.reveal.previous==1 and game.pilot_art.reveal.target==4 and int(game.pilot_art.reveal.before_levels[2])==13 and int(game.profile.levels[2])==14,"reveal compares the actual pinned ship before the purchase against the unlocked look with its new part")
	verify(game.audio.era==4 and game.audio.context=="unlock" and game.audio.music_key.is_empty(),"pinned style previews the unlock while respecting Master mute")
	game.close_reveal()
	verify(game.audio.era==1 and game.profile.display_era()==1,"leaving the reveal restores the pinned look and its sound")
	disk=Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(disk.highest_era==4 and disk.settings.visual_era==1 and int(disk.levels[2])==14,"final unlock and manual preference survive reload together")
	game.profile.settings.visual_era=-1; game.profile.levels=[14,14,13]; game.profile.completed_boss_wave=80; game.profile.highest_era=3; game.purchase(2,true)
	verify(game.state=="era_reveal" and game.arena.era==4 and game.menu_box.get_child(1).text.contains("WAVE 080 BOSS DEFEATED"),"Auto adopts Full Spectrum on the final purchase")
	# Paused live bosses and both projectile pools retain their state on every rail.
	game.profile.highest_era=6
	for rail: int in range(4):
		game.profile.settings.visual_era=-1; game.new_run(); game.run.wave=100; game.run.kind="super"; game.run.rail=rail; game.start_encounter(); game.arena._physics_process(0.02)
		var boss: Actor=game.arena.boss_actor(); boss.boss_phase="firing"; boss.hp=boss.max_hp*0.75
		game.arena.player_x=145; game.arena.special(); game.arena.fire()
		game.arena.hostile.append({"pos":Vector2(40,100),"vel":Vector2(0,75),"life":3.0})
		game.pause_game(); game.show_visual_menu("pause"); baseline=combat(game)
		for style: int in range(int(Rules.DATA.available_eras)):
			item(game,str(Rules.DATA.era_names[style])).pressed.emit()
			if not game.gallery.apply_button.disabled: game.gallery.apply_button.pressed.emit()
			await process_frame
			verify(paused and game.state=="visual_menu" and game.arena.era==style and boss.art_era==style and combat(game)==baseline,"style %d refreshes live art while preserving paused combat on rail %d"%[style,rail])
			verify(boss.sprite.sprite_frames.get_frame_texture("idle",0).atlas==Visuals.texture(style,Visuals.ENEMY_ART[boss.kind]) and game.hud.rotation==0 and is_equal_approx(game.display.rotation,Rules.angle(rail)),"style %d keeps live boss textures and upright HUD correct on rail %d"%[style,rail])
		game._input(back); verify(game.state=="pause" and paused,"Back restores pause without resuming on rail %d"%rail)
		game.show_settings("pause"); game.show_visual_menu("settings"); game._input(back)
		verify(game.state=="settings" and game.return_state=="pause" and paused,"nested Settings return preserves pause context on rail %d"%rail)
		game.settings_back(); game.unpause(); verify(game.state=="combat" and not paused,"only explicit Resume restarts combat on rail %d"%rail)
	game.show_title(); game.show_visual_menu("title"); game._input(back)
	verify(game.state=="title" and not game.arena.active,"title era choices return to title")
	game.show_shop(false); game.show_visual_menu("shop"); game._input(back)
	verify(game.state=="shop" and not game.arena.active,"intermission era choices return to intermission")
	game.profile.highest_era=4; game.profile.settings.visual_era=-1; game.arena.apply_art()
	# Every Full Spectrum boss pose maps to real state, including exposed Colossus.
	for kind: int in [8,9,10,11]:
		game.arena.clear_transients(); game.arena.spawn({"kind":kind,"x":192.0}); var boss: Actor=game.arena.boss_actor()
		for pair: Array in [["warning",2],["firing",3],["open",4],["transition",5]]:
			boss.boss_phase=pair[0]; boss.update_pose()
			verify(boss.sprite.frame==int(pair[1]),"Full Spectrum boss %d pose follows %s"%[kind,str(pair[0])])
		boss.boss_phase="recovery"; boss.age=0; boss.update_pose(); var first: int=boss.sprite.frame
		boss.age=0.4; boss.update_pose(); verify(first==0 and boss.sprite.frame==1,"Full Spectrum boss %d breathes only in idle/recovery"%kind)
		if kind==10:
			for part: int in [0,1]: boss.parts[part].hp=0
			boss.update_pose(); verify(boss.sprite.frame==4,"broken Colossus weapons show the fifth-era exposed-core artwork")
	var reference: String=simulation(game,0,false)
	for style: int in range(int(Rules.DATA.available_eras)):
		verify(simulation(game,style,false)==reference and simulation(game,style,true)==reference,"five seconds of seeded combat including a pulse are identical at style %d in both effect modes"%style)
	# Reports record actual encounter-start art, separately from unlocked progress.
	game.profile.highest_era=4
	game.profile.settings.visual_era=1; var report := PlaytestReport.new(); report.enabled=true; report.directory="res://builds/full-spectrum-reports"; report.initialize(game.profile); report.start(game.run,game.profile,-1)
	verify(report.baseline.visual_era==1 and report.current.era==1 and report.current.highest_era==4,"reports distinguish displayed encounter-start art from unlocked progress")
	report.purchased(2,25,4,game.profile)
	verify(report.purchases[-1].rendered_era==1 and report.purchases[-1].highest_era==4,"purchase observations retain manual art and permanent unlock separately")
	# Managed profiles load their own style, while new players still begin at Auto/Mono.
	verify(game.profile.select_visual_era(4),"save the original profile style before switching slots")
	game.show_title(); game.saves=SaveSlots.new(); game.saves.directory="res://builds/full-slots-"+str(Time.get_ticks_usec()); game.saves.legacy_path=game.profile.path
	var slot: String=game.saves.create_slot(); var fresh: Profile=game.saves.load_slot(slot)
	verify(fresh.settings.visual_era== -1 and fresh.display_era()==0 and fresh.highest_era==0,"new saves start in Auto Monochrome")
	game.load_save(slot); verify(game.profile.display_era()==0 and game.arena.era==0,"loading a fresh slot clears the previous Full Spectrum art")
	game.load_save("original"); verify(game.profile.display_era()==4 and game.profile.settings.visual_era==4,"loading the previous profile restores its saved manual style")
	game.queue_free(); await process_frame; await create_timer(0.5).timeout
	var result: String="%d Full Spectrum checks; %d failures\nSeven complete eras, six-frame art, all live era/rail combinations, pause and nested menu returns, unlocked-only persisted styles, legacy settings, failed-save rollback, manual/Auto final unlocks, per-save isolation, deterministic combat and bounded/reduced effects. Headless only.\n"%[checks,failures.size()]+"\n".join(failures)
	print(result)
	quit(0 if failures.is_empty() else 1)
