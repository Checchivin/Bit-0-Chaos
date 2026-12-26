extends SceneTree

var checks: int=0
var failures: Array[String]=[]
var events: Array[String]=[]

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
func snapshot(game: Control) -> String:
	var actors: Array=[]
	for actor: Actor in game.arena.enemies: actors.append([actor.get_instance_id(),actor.hp,actor.position,actor.boss_phase,actor.boss_timer,actor.attack,actor.motion_rng.state,actor.boss_rng.state])
	return str([game.run.checkpoint(),game.profile.checkpoint,game.profile.bits,game.profile.levels,game.profile.settled,game.arena.pulse_timer,game.arena.hostile,game.arena.shots,actors])
func replay(game: Control, era_value: int, audible: bool, wave: int=22, kind: String="normal") -> String:
	game.profile.highest_era=era_value
	game.profile.settings.visual_era=era_value; game.profile.settings.auto_fire=true
	game.audio.reset(); game.audio.configure({"volume":0.5 if audible else 0.0,"effects_volume":0.8,"music_volume":0.35})
	game.new_run(); game.run.wave=wave; game.run.kind=kind; game.run.seed_value=4242; game.start_encounter(); game.arena.fire_armed=true
	for tick: int in range(300):
		if tick==50: game.arena.special()
		game.arena._physics_process(1.0/60); game.audio._process(1.0/60)
	var actors: Array=[]
	for actor: Actor in game.arena.enemies: actors.append([actor.kind,actor.hp,actor.position,actor.boss_phase,actor.boss_timer,actor.attack,actor.motion_rng.state,actor.boss_rng.state if actor.kind>=8 else 0])
	return str([game.run.health,game.run.score,game.run.pending,game.arena.pulse_timer,game.arena.elapsed,game.arena.plan,game.arena.shots,game.arena.hostile,actors])

func run_tests() -> void:
	var mixer := GameAudio.new(); root.add_child(mixer); mixer.set_process(false)
	mixer.configure({"volume":1.0,"effects_volume":1.0,"music_volume":1.0}); mixer.set_context(0,"combat")
	verify(mixer.voices.size()==12 and mixer.music_players.size()==2 and mixer.get_child_count()==14,"fixed audio budget: eight ordinary, four critical, two music players")
	mixer.set_context(0,"combat",false,0.95)
	mixer._process(.4)
	var clock: AudioStreamPlayer=mixer.music_players[mixer.active_music]
	var speed: float=clock.pitch_scale
	verify(speed>1 and speed<mixer.heartbeat_speed,"the Monochrome heartbeat speeds up smoothly")
	mixer.set_context(0,"combat",true,.95); mixer._process(1.0)
	verify(clock.pitch_scale==speed,"pausing also freezes tempo changes")
	mixer.set_context(0,"combat"); mixer._process(1.0)
	verify(clock.pitch_scale==1,"a new wave returns the heartbeat to its original rate")
	for style in range(1,7):
		mixer.set_context(style,"boss",false,1.0); mixer._process(.8)
		verify(mixer.music_players[mixer.active_music].pitch_scale==1.0,"era %d keeps scored music in key"%style)
	var manifest: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/manifest.json"))
	for entry: Dictionary in manifest:
		mixer.set_context(int(entry.era),"combat")
		var stream: AudioStreamWAV=mixer.clip(str(entry.id),bool(entry.loop))
		verify(stream!=null and stream.mix_rate==22050 and not stream.stereo and is_equal_approx(stream.get_length(),float(entry.frames)/22050) and (not entry.loop or (stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_end==int(entry.frames)-1)),"imported PCM and loop bounds match manifest: "+str(entry.path))
	mixer.reset(); mixer.set_context(4,"combat"); mixer._process(1)
	verify(mixer.play_cue("shot") and mixer.play_cue("pulse") and mixer.active_voices()==2,"cannon and special overlap in separate players")
	verify(not mixer.play_cue("shot") and not mixer.play_cue("missing"),"repeated same-frame and unknown effects are rejected safely")
	mixer.reset(); mixer.set_context(4,"combat"); mixer._process(1)
	for name_value: String in ["shot","shot","shot","impact","impact","destroy","destroy","destroy"]:
		mixer.cooldowns.clear(); mixer.play_cue(name_value)
	verify(mixer.active_voices()==8,"all ordinary voices can fill without using alert slots")
	verify(mixer.play_cue("boss_warning") and mixer.play_cue("hit") and mixer.play_cue("pulse") and mixer.play_cue("phase"),"reserved alert voices remain available over a full ordinary mix")
	var alerts: Array=[]
	for i: int in range(8,12): alerts.append(mixer.voices[i].serial)
	for i: int in range(50): mixer.cooldowns.erase("shot"); mixer.play_cue("shot")
	var after: Array=[]
	for i: int in range(8,12): after.append(mixer.voices[i].serial)
	verify(alerts==after and mixer.active_voices()==12,"gunfire cannot steal alert voices or exceed the cap")
	verify(mixer.play_cue("death") and mixer.voices.any(func(v: Dictionary) -> bool: return v.cue=="death"),"death can replace a lower-priority alert when the pool is full")
	mixer._process(.08)
	var summed: float=0
	for voice: Dictionary in mixer.voices:
		if voice.left>0: summed+=db_to_linear(voice.player.volume_db)*0.6
	for music_player: AudioStreamPlayer in mixer.music_players: summed+=db_to_linear(music_player.volume_db)*0.35
	verify(mixer.duck_gain<1 and mixer.duck_left>0 and summed<=0.901 and mixer.mix_guard<=1,"alerts duck music/ordinary FX and the worst-case linear sum retains headroom")
	mixer._process(2); verify(mixer.active_voices()==0 and mixer.duck_gain==1,"finished cues release every voice and restore the music level")
	for era_value: int in range(int(Rules.DATA.available_eras)):
		for mode: String in ["menu","combat","boss"]:
			mixer.set_context(era_value,mode); mixer._process(.8)
			var stream: AudioStreamWAV=mixer.music_players[mixer.active_music].stream
			var instance: int=stream.get_instance_id(); mixer.set_context(era_value,mode)
			verify(mixer.music_key=="%d/music_%s"%[era_value,mode] and mixer.music_weights[mixer.active_music]==1 and mixer.music_players[1-mixer.active_music].stream==null and mixer.music_players[mixer.active_music].stream.get_instance_id()==instance,"era %d %s track crossfades then stays stable without restarting"%[era_value,mode])
	mixer.set_context(4,"boss"); mixer._process(.8)
	mixer.cooldowns.clear(); mixer.play_cue("boss_warning"); mixer.set_context(4,"boss",true)
	var warning: Dictionary=mixer.voices.filter(func(v: Dictionary) -> bool: return v.cue=="boss_warning")[0]
	var remaining: float=warning.left; var weights: Array=mixer.music_weights.duplicate(); mixer._process(.3)
	verify(warning.left==remaining and warning.player.stream_paused and mixer.music_players[mixer.active_music].stream_paused and mixer.music_weights==weights,"pause freezes active warning playback, logical lifetime, music and fades")
	verify(not mixer.play_cue("pulse") and mixer.play_cue("ui"),"paused combat cues are blocked while menu confirmation remains available")
	mixer.preview_effects(); verify(mixer.voices.any(func(v: Dictionary) -> bool: return v.preview),"explicit settings preview can be heard while combat remains paused")
	verify(mixer.voices.filter(func(v: Dictionary) -> bool: return v.preview).size()==1,"test effects begins with a single shot")
	for sample in [[0.23,"destroy"],[0.47,"pulse"],[0.91,"pulse_ready"]]:
		mixer._process(sample[0])
		verify(mixer.voices.any(func(v: Dictionary) -> bool: return v.preview and v.cue==sample[1]),"audition plays "+sample[1]+" in order")
	mixer.stop_preview(); mixer._process(1)
	verify(mixer.preview_elapsed<0 and not mixer.voices.any(func(v: Dictionary) -> bool: return v.preview),"stopping the audition leaves no pending cues")
	mixer.preview_effects()
	verify(mixer.voices.any(func(v: Dictionary) -> bool: return v.preview) and warning.left==remaining,"paused previews can be repeated without advancing the warning")
	mixer.set_context(4,"boss",false); mixer._process(.5)
	verify(warning.left==0,"Resume allows the warning to finish")
	mixer.cooldowns.clear(); mixer.play_cue("boss_warning"); mixer.play_cue("clear"); mixer.set_context(4,"menu")
	verify(not mixer.voices.any(func(v: Dictionary) -> bool: return v.cue=="boss_warning") and mixer.voices.any(func(v: Dictionary) -> bool: return v.cue=="clear"),"leaving combat drops stale warnings while the clear jingle finishes")
	mixer.configure({"volume":1.0,"effects_volume":0.0,"music_volume":1.0})
	verify(mixer.active_voices()==0 and not mixer.play_cue("pulse") and not mixer.music_key.is_empty(),"Effects mute stops existing effects while music stays enabled")
	mixer.configure({"volume":1.0,"effects_volume":1.0,"music_volume":0.0})
	verify(mixer.music_key.is_empty() and mixer.music_players.all(func(p: AudioStreamPlayer) -> bool: return p.stream==null) and mixer.play_cue("pulse"),"Music mute stops both loop streams while effects stay enabled")
	mixer.configure({"volume":0.0}); verify(mixer.active_voices()==0 and mixer.music_key.is_empty() and not mixer.play_cue("ui"),"Master mute silences and stops all voices")
	mixer.configure({"volume":1.0,"effects_volume":1.0,"music_volume":1.0}); mixer.reset(); mixer.set_context(4,"combat")
	for tick: int in range(500):
		for name_value: String in ["shot","impact","destroy","boss_warning","phase","pulse"]: mixer.play_cue(name_value)
		mixer._process(.01)
	verify(mixer.peak_voices<=12 and mixer.get_child_count()==14 and mixer.played.size()<=GameAudio.CUES.size(),"dense five-second effect traffic remains bounded without allocating more players")
	mixer.queue_free(); await process_frame

	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.set_process(false)
	game.profile=Profile.new(); game.profile.path="res://builds/audio-profile.json"; game.profile.highest_era=4; game.profile.bits=5000; game.arena.profile=game.profile
	game.audio.configure(game.profile.settings); game.profile.save(); game.profile.save(); game.show_title()
	var legacy: Dictionary=game.profile.data().duplicate(true); legacy.settings.erase("effects_volume"); legacy.settings.erase("music_volume"); legacy.settings.volume=0.0
	var legacy_path: String="res://builds/audio-legacy.json"; var file := FileAccess.open(legacy_path,FileAccess.WRITE); file.store_string(JSON.stringify(legacy)); file.close()
	var bytes: PackedByteArray=FileAccess.get_file_as_bytes(legacy_path); var old := Profile.new(); old.path=legacy_path; old.load_profile(); game.audio.configure(old.settings)
	verify(not old.load_blocked and old.settings.effects_volume==0.8 and old.settings.music_volume==0.35 and game.audio.volume==0 and game.audio.music_key.is_empty() and FileAccess.get_file_as_bytes(legacy_path)==bytes,"legacy saves retain Master mute and load new channel defaults without migration or writes")
	for key: String in ["volume","effects_volume","music_volume"]:
		for bad_value: Variant in [-0.1,1.1,"loud",true]:
			var bad: Dictionary=legacy.duplicate(true); bad.settings[key]=bad_value
			verify(not game.profile.valid(bad),"malformed audio level is rejected: "+key+" "+str(bad_value))
	verify(not game.profile.set_audio_level("bits",1) and not game.profile.set_audio_level("music_volume",NAN),"audio setting API cannot change progression or accept non-finite values")
	game.audio.configure(game.profile.settings); game.show_settings("title"); await process_frame; await process_frame
	item(game,"Audio").grab_focus(); await press_key(KEY_ENTER)
	verify(game.state=="audio_settings" and root.gui_get_focus_owner()==item(game,"Master") and game.menu_box.get_minimum_size().y<=500,"keyboard opens a fitted audio menu with clear levels and focused Master: state %s, focus %s, size %s"%[game.state,root.gui_get_focus_owner().text if root.gui_get_focus_owner() is Button else "none",str(game.menu_box.get_minimum_size())])
	await press_key(KEY_DOWN); await press_key(KEY_ENTER)
	verify(game.profile.settings.effects_volume==1.0 and root.gui_get_focus_owner()==item(game,"Effects"),"keyboard cycles Effects and retains focus on its control: effects %s, focus %s"%[str(game.profile.settings.effects_volume),root.gui_get_focus_owner().text if root.gui_get_focus_owner() is Button else "none"])
	await press_pad(JOY_BUTTON_DPAD_DOWN); await press_pad(JOY_BUTTON_A)
	verify(game.profile.settings.music_volume==0.5 and root.gui_get_focus_owner()==item(game,"Music"),"gamepad cycles Music independently and retains focus")
	var disk := Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(disk.settings.effects_volume==1.0 and disk.settings.music_volume==0.5 and disk.bits==5000,"separate channel levels persist without changing progression")
	await press_pad(JOY_BUTTON_B); verify(game.state=="settings" and game.return_state=="title","gamepad Back restores Settings context")
	bytes=FileAccess.get_file_as_bytes(game.profile.path); var backup: PackedByteArray=FileAccess.get_file_as_bytes(game.profile.path+".bak")
	DirAccess.make_dir_absolute(game.profile.path+".bak.tmp"); game.show_audio_menu(); game.cycle_audio("music_volume")
	verify(game.profile.settings.music_volume==0.5 and game.audio.music_volume==0.5 and FileAccess.get_file_as_bytes(game.profile.path)==bytes and FileAccess.get_file_as_bytes(game.profile.path+".bak")==backup,"backup failure rolls back preference/mixer and preserves primary plus backup bytes")
	DirAccess.remove_absolute(game.profile.path+".bak.tmp"); game.cycle_audio("music_volume")
	verify(game.profile.settings.music_volume==0.75 and game.audio.music_volume==0.75 and game.profile.valid_file(game.profile.path),"retry commits the recovered audio save")
	game.new_run(); game.arena.spawn({"kind":9,"x":192.0}); game.arena.pulse_timer=8
	var before: String=snapshot(game); game.pause_game(); game.show_settings("pause"); game.show_audio_menu(); game.cycle_audio("volume")
	verify(paused and game.state=="audio_settings" and snapshot(game)==before and game.audio.combat_paused and game.audio.context=="combat","paused audio changes preserve all live combat, checkpoint and reward state")
	await press_key(KEY_ESCAPE); await press_key(KEY_ESCAPE)
	verify(game.state=="pause" and paused,"nested audio/settings Back never resumes the fight")
	game.unpause(); verify(not game.audio.combat_paused and game.state=="combat","only Resume unpauses combat audio")
	game.show_title(); game.profile.settings.visual_era=0; game.new_run()
	game.arena.plan.assign([{"kind":0},{"kind":1},{"kind":2},{"kind":1}])
	game.arena.spawn_index=3; game.sync_audio()
	verify(game.audio.heartbeat_speed>1.3,"the clock responds to remaining normal targets")
	game.run.kind="regular"; game.run.wave=10; game.start_encounter()
	game.arena.spawn({"kind":8,"x":192.0})
	var mother: Actor=game.arena.boss_actor()
	mother.hp=mother.max_hp*.5; game.sync_audio()
	verify(is_equal_approx(game.audio.heartbeat_speed,1.23),"boss health sets the clock independently of escorts")
	game.show_title(); game.profile.settings.visual_era=1; game.arena.apply_art(); game.sync_audio()
	verify(game.audio.era==1 and game.audio.music_key.begins_with("1/"),"audio follows the selected visual era rather than the highest unlock")
	game.profile.settings.visual_era=-1; game.sync_audio(); verify(game.audio.era==4,"Auto restores the highest unlocked sound palette")
	game.new_run(); game.run.wave=20; game.run.kind="regular"; game.start_encounter(); game.sync_audio()
	verify(game.audio.context=="boss" and game.audio.music_key=="4/music_boss","actual milestone encounters select boss music")
	game.show_title(); verify(game.audio.context=="menu" and game.audio.music_key=="4/music_menu","title switches back to menu music")
	game.arena.cue.connect(func(name_value: String) -> void: events.append(name_value))
	game.new_run(); game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
	game.arena.spawn({"kind":8,"x":192.0}); var boss: Actor=game.arena.boss_actor()
	verify(events.has("boss_warning"),"Mother entrance warns once with its summon windup")
	events.clear(); game.arena.damage_enemy(boss,10); verify(events.is_empty(),"immune Mother armor produces no false impact sound")
	boss.boss_timer=0; game.arena.update_swarm_mother(boss,.01); verify(events.count("boss_warning")==1,"Mother's newly prepared volley emits a warning")
	game.arena.update_swarm_mother(boss,.01); verify(events.count("boss_warning")==1,"holding a warning does not retrigger it each tick")
	boss.boss_timer=0; game.arena.update_swarm_mother(boss,.01); verify(events.has("boss_fire"),"Mother's actual volley emits a firing cue")
	boss.boss_phase="volley"; boss.bursts=3; boss.boss_timer=0; game.arena.update_swarm_mother(boss,.01)
	verify(events.has("boss_open"),"Mother's actual core opening has a separate cue")
	for kind: int in [9,10,11]:
		game.arena.clear_transients(); events.clear(); game.arena.spawn({"kind":kind,"x":192.0}); boss=game.arena.boss_actor()
		verify(events.count("boss_warning")==1,"boss %d initial warned attack emits exactly one cue"%kind)
		boss.boss_timer=0
		if kind==9: game.arena.update_prism_warden(boss,.01,192)
		elif kind==10: game.arena.update_scrap_colossus(boss,.01,192)
		else: game.arena.update_chaos_engine(boss,.01,192)
		verify(events.count("boss_fire")==1,"boss %d actual attack emits exactly one firing cue"%kind)
		if kind==9:
			game.arena.pulse_timer=0; game.arena.special(); verify(events.has("boss_open") and events.has("pulse"),"pulse interruption audibly exposes Warden's core")
		elif kind==10:
			events.clear(); game.arena.damage_enemy(boss,10,2); verify(events.is_empty(),"shielded Colossus core produces no false impact sound")
			game.arena.damage_enemy(boss,1,0); verify(events.has("impact"),"actual pod damage has impact feedback")
			game.arena.damage_enemy(boss,1000000,0); game.arena.damage_enemy(boss,1000000,1)
			verify(events.count("break")==2 and events.count("boss_open")==1,"each pod break sounds once, followed by the newly exposed core")
		else:
			events.clear(); game.arena.damage_enemy(boss,boss.max_hp*.34); game.arena.damage_enemy(boss,1)
			verify(events.count("phase")==1 and boss.engine_stage==2,"Engine phase announcement follows the real health threshold once")
		game.arena.damage_enemy(boss,1000000,2 if kind==10 else -1)
		verify(events.has("boss_down"),"boss %d death uses its own destruction cue"%kind)
	game.arena.clear_transients(); events.clear(); game.arena.spawn({"kind":0,"x":80.0,"y":120.0})
	var enemy: Actor=game.arena.enemies[0]; game.arena.damage_enemy(enemy,1); game.arena.damage_enemy(enemy,1000000)
	verify(events.count("impact")==1 and events.count("destroy")==1,"ordinary damage and destruction are distinct actual events")
	game.arena.spawn({"kind":7,"x":100.0,"y":100.0}); enemy=game.arena.enemies[0]; enemy.shot_timer=0; events.clear()
	game.arena.update_lancer(enemy,.01); game.arena.update_lancer(enemy,2)
	verify(events.count("boss_warning")==1 and events.count("boss_fire")==1,"Lancer warning and beam start also have audible cues")
	game.arena.clear_transients(); game.arena.spawn({"kind":0,"x":80.0,"y":120.0}); events.clear(); game.arena.pulse_timer=.01
	game.arena._physics_process(.02); game.arena._physics_process(.02)
	verify(events.count("pulse_ready")==1 and game.arena.pulse_timer==0,"pulse readiness is emitted only on the positive-to-zero crossing")
	game.pause_game(); var count: int=events.size(); game.arena.set_physics_process(true); await physics_frame; await physics_frame; game.arena.set_physics_process(false)
	verify(events.size()==count,"actual SceneTree pause cannot advance combat or emit new arena audio")
	game.unpause(); game.show_title()
	var reference: String=replay(game,0,false)
	for era_value: int in range(int(Rules.DATA.available_eras)): verify(replay(game,era_value,true)==reference,"era %d audio preserves five seconds of normal combat, pulse and RNG"%era_value)
	for wave: int in [10,20,30,100]: verify(replay(game,4,true,wave,"super" if wave==100 else "regular")==replay(game,4,false,wave,"super" if wave==100 else "regular"),"audio preserves actual boss combat and RNG at wave %d"%wave)
	game.show_title(); game.saves=SaveSlots.new(); game.saves.directory="res://builds/audio-slots-"+str(Time.get_ticks_usec()); game.saves.legacy_path=game.profile.path
	var slot: String=game.saves.create_slot(); game.load_save(slot)
	verify(game.audio.volume==0.3 and game.audio.effects_volume==0.8 and game.audio.music_volume==0.35 and game.audio.era==0 and game.audio.active_voices()==0,"fresh slot resets previous voices and restores its own default mix/era")
	game.load_save("original"); verify(game.audio.music_volume==0.75 and game.audio.effects_volume==1.0 and game.audio.era==4,"switching back restores independently saved audio settings and style")
	game.queue_free(); await process_frame; await create_timer(0.5).timeout
	var result: String="%d audio evolution checks; %d failures\nImported assets/loops, layered effects, reserved alerts, headroom, ducking, caps, crossfades, pause/menu cleanup, legacy mute, validated transactional levels, keyboard/gamepad menus, per-save mix, real combat-event cues and normal/four-boss RNG parity. Headless only; listening/hardware mix acceptance pending.\n"%[checks,failures.size()]+"\n".join(failures)
	print(result)
	quit(0 if failures.is_empty() else 1)
