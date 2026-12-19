extends SceneTree

const SAVE: String="res://builds/practice-profile.json"
const EMPTY_SAVE: String="res://builds/practice-empty-profile.json"
var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func find_button(game: Control, prefix: String) -> Button:
	for child: Node in game.menu_box.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

func press_key(key: Key) -> void:
	var event := InputEventKey.new(); event.keycode=key; event.physical_keycode=key; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func press_pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new(); event.button_index=code; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	event=event.duplicate(); event.pressed=false; Input.parse_input_event(event); await process_frame

func unchanged(game: Control, expected: String, primary: PackedByteArray, backup: PackedByteArray) -> bool:
	return JSON.stringify(game.profile.data())==expected and FileAccess.get_file_as_bytes(SAVE)==primary and FileAccess.get_file_as_bytes(SAVE+".bak")==backup

func launch(game: Control, kind: int, wave: int, rail: int) -> Actor:
	game.practice_boss=kind; game.practice_wave=wave; game.practice_rail=rail; game.start_practice()
	game.arena._physics_process(1.0/60)
	return game.arena.boss_actor()

func win(game: Control) -> void:
	for actor: Actor in game.arena.enemies.duplicate():
		if actor.kind==8: actor.boss_phase="open"
		if actor.kind==10:
			for part: int in range(3): game.arena.damage_enemy(actor,100000000,part)
		else: game.arena.damage_enemy(actor,100000000)
	game.arena._physics_process(1.0/60)

func run_tests() -> void:
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false); game.audio.volume=0
	game.profile=Profile.new(); game.arena.profile=game.profile; game.profile.path=SAVE
	game.profile.levels=[4,3,2]; game.profile.bits=12345; game.profile.record=90; game.profile.highest_era=2
	game.profile.settled=["normal-run:19:normal"]; game.profile.settings.volume=0
	var regular := RunState.new(); regular.wave=20; regular.kind="regular"; regular.run_id="normal-run"; regular.seed_value=4242
	regular.rail=2; regular.entry_x=112; regular.health=73; regular.score=4400; regular.pulse_cooldown=8; regular.last_portal=17
	game.profile.checkpoint=regular.checkpoint()
	verify(game.profile.save() and game.profile.save(),"create regular checkpoint and valid backup for isolation checks")
	var expected: String=JSON.stringify(game.profile.data())
	var primary: PackedByteArray=FileAccess.get_file_as_bytes(SAVE); var backup: PackedByteArray=FileAccess.get_file_as_bytes(SAVE+".bak")
	var checkpoint: Dictionary=game.profile.checkpoint.duplicate(true)
	game.show_title(); await process_frame; await process_frame
	find_button(game,"Boss practice").grab_focus(); await press_key(KEY_ENTER)
	await process_frame; await process_frame
	verify(game.state=="practice_menu" and root.gui_get_focus_owner() is Button,"keyboard opens focused boss practice menu from title")
	verify(find_button(game,"Swarm Mother")!=null and find_button(game,"Prism Warden")!=null and find_button(game,"Scrap Colossus")!=null,"all implemented bosses available without run unlocks")
	await press_key(KEY_DOWN); await press_key(KEY_ENTER)
	verify(game.state=="practice_setup" and game.practice_boss==9 and game.practice_wave==20,"keyboard selects Warden and its default strength")
	verify(game.menu_box.get_child(1).text.contains("Hull 4 / Weapons 3 / Chaos Core 2"),"setup displays actual owned build")
	find_button(game,"Strength").pressed.emit()
	verify(game.practice_wave==30,"strength control cycles to next preset")
	find_button(game,"Starting rail").pressed.emit()
	verify(game.practice_rail==1,"rail control selects another starting orientation")
	await process_frame; await process_frame
	await press_pad(JOY_BUTTON_DPAD_UP); await press_pad(JOY_BUTTON_DPAD_UP); await press_pad(JOY_BUTTON_A)
	verify(game.state=="combat" and game.run.practice and game.run.rail==1,"gamepad launches practice from focused Start control")
	game.arena._physics_process(1.0/60)
	verify(game.arena.boss_actor().kind==9 and game.run.wave==30,"chosen boss overrides random regular-boss selection")
	verify(game.run.health==160 and game.arena.pulse_timer==0,"practice starts at full upgraded health with ready pulse")
	game.arena.fire(); var volley: float=0
	for shot: Dictionary in game.arena.shots: volley+=float(shot.damage)
	verify(game.arena.shots.size()==2 and is_equal_approx(volley,Rules.damage(game.profile.levels)),"practice cannon uses owned weapon rank and volley count")
	var pulse_target: Actor=game.arena.boss_actor(); var pulse_hp: float=pulse_target.hp
	game.arena.pulse_timer=0; game.arena.special()
	verify(is_equal_approx(pulse_hp-pulse_target.hp,Rules.pulse(game.profile.levels)*float(PrismWarden.DATA.shield_multiplier)),"practice pulse damage uses owned Core rank through normal boss shield")
	verify(game.arena.pulse_timer==Rules.cooldown(game.profile.levels),"practice pulse uses owned Chaos Core cooldown")
	verify(unchanged(game,expected,primary,backup),"menu, start, cannon and pulse leave progression and both files unchanged")
	game.update_hud(); await process_frame
	verify(game.hud.text.begins_with("PRACTICE") and game.flight_value.text.contains("Score    0"),"HUD clearly identifies practice and no rewards")
	verify(game.sidebar.get_rect().end.y<game.hint.position.y,"practice HUD fits above controls")
	# All bosses, every strength preset and all rails use the real fight and owned stats.
	for kind: int in Rules.PRACTICE_BOSSES:
		for wave: int in Rules.PRACTICE_WAVES:
			for rail: int in range(4):
				var boss: Actor=launch(game,kind,wave,rail)
				verify(boss.kind==kind and game.run.rail==rail and game.run.wave==wave and game.run.health==160 and is_equal_approx(boss.max_hp,float(Rules.DATA.enemy_health[kind])*(1+0.045*(wave-1))) and unchanged(game,expected,primary,backup),"isolated real boss/build/scale: kind %d wave %d rail %d"%[kind,wave,rail])
	# Mother and her escorts cannot generate transient or banked rewards.
	var mother: Actor=launch(game,8,100,2); game.arena.summon_escorts(mother)
	var escorts: int=game.arena.enemies.size()-1
	mother.boss_phase="open"; game.arena.damage_enemy(mother,100000000); game.arena._physics_process(1.0/60)
	verify(game.state=="combat" and game.run.practice and game.arena.targets_remaining()==escorts,"Mother practice requires surviving escorts after boss death")
	verify(game.run.score==0 and game.run.pending==0,"practice boss kill awards neither score nor pending Bits")
	for actor: Actor in game.arena.enemies.duplicate(): game.arena.damage_enemy(actor,100000000)
	verify(game.run.score==0 and game.run.pending==0,"practice escort kills also award no score or Bits")
	game.arena._physics_process(1.0/60)
	verify(game.state=="practice_result" and game.practice_won and game.run.wave==100,"practice win shows result instead of advancing waves or shop")
	verify(unchanged(game,expected,primary,backup),"Mother victory changes no Bits, records, ledger, checkpoint or files")
	var warden: Actor=launch(game,9,10,3); win(game)
	verify(game.state=="practice_result" and game.practice_won and game.run.score==0 and game.run.pending==0,"Warden practice wins are reward-free at chosen strength")
	verify(unchanged(game,expected,primary,backup),"Warden victory also preserves full profile and files")
	# Death through actual projectile collision must not clear the saved regular run.
	launch(game,9,20,0); game.run.health=1; game.arena.invulnerable=0
	game.arena.hostile.append({"pos":Vector2(game.arena.player_x,350),"vel":Vector2(0,180),"life":2.0})
	game.arena._physics_process(1.0/60)
	verify(game.state=="practice_result" and not game.practice_won and game.run.health==0,"real practice death shows session result")
	verify(game.arena.enemies.is_empty() and game.arena.hostile.is_empty() and not game.arena.active,"death stops simulation and clears hazards immediately")
	verify(unchanged(game,expected,primary,backup),"practice death leaves regular checkpoint and progress untouched")
	# Retry uses full health/cooldown and can reproduce or reroll patterns explicitly.
	warden=launch(game,9,20,1); var seed_value: int=game.run.seed_value; var pattern: Array[Dictionary]=warden.attack.duplicate(true)
	win(game); await process_frame; await process_frame; await press_key(KEY_ENTER)
	game.arena._physics_process(1.0/60); warden=game.arena.boss_actor()
	verify(game.run.practice and game.run.seed_value==seed_value and warden.attack==pattern,"focused keyboard Retry repeats the same attack pattern")
	verify(game.run.health==160 and game.arena.pulse_timer==0 and game.run.score==0,"retry restores full build health and ready pulse without score")
	game.finish_practice(false); find_button(game,"Retry new pattern").pressed.emit(); game.arena._physics_process(1.0/60)
	verify(game.run.seed_value!=seed_value and game.arena.boss_actor().attack!=pattern,"new-pattern retry chooses a fresh seeded fight")
	verify(unchanged(game,expected,primary,backup),"both retry routes are isolated from progression and disk")
	game.pause_game(); var elapsed: float=game.arena.elapsed
	game.arena.set_physics_process(true); await physics_frame; await physics_frame; game.arena.set_physics_process(false)
	verify(game.arena.elapsed==elapsed and find_button(game,"Exit practice")!=null and find_button(game,"Return to menu")==null,"practice pause freezes combat and offers a safe exit")
	find_button(game,"Exit practice").pressed.emit()
	verify(game.state=="practice_menu" and not game.run.practice and game.run.health==73 and game.arena.pulse_timer==8,"exiting practice restores the regular boundary in memory")
	verify(unchanged(game,expected,primary,backup),"pause exit writes nothing")
	# Settings may save normally, but must never serialize the practice encounter.
	launch(game,8,100,1); game.pause_game(); game.show_settings("pause")
	game.profile.settings.auto_fire=true; game.save_settings()
	var disk := Profile.new(); disk.path=SAVE; disk.load_profile()
	verify(disk.checkpoint==JSON.parse_string(JSON.stringify(checkpoint)) and disk.bits==12345 and disk.record==90 and disk.settings.auto_fire,"settings persist while preserving the real run and progression")
	game.profile.path="res://builds/no-practice-settings/profile.json"; game.save_settings()
	verify(game.state=="save_error" and paused and game.run.practice,"practice settings save failure blocks safely")
	game.profile.path=SAVE
	for child: Node in game.menu_box.get_children():
		if child is Button: child.pressed.emit(); break
	verify(game.state=="settings" and game.run.practice and game.profile.checkpoint==checkpoint,"settings retry returns to practice without replacing checkpoint")
	game.settings_back(); find_button(game,"Exit practice").pressed.emit(); await press_key(KEY_ESCAPE)
	verify(game.state=="title" and not game.run.practice and find_button(game,"Continue boss encounter")!=null,"Back returns to title with regular Resume intact")
	game.resume_run(); game.arena._physics_process(1.0/60)
	verify(not game.run.practice and game.run.wave==20 and game.run.health==73 and game.run.score==4400 and game.run.rail==2 and game.arena.player_x==112,"normal Resume restores actual run after practice")
	# Reward guards end with practice; a normal boss kill still awards its real reward.
	game.arena.damage_enemy(game.arena.boss_actor(),100000000); game.arena._physics_process(1.0/60)
	verify(game.state=="shop" and game.run.wave==21 and game.profile.bits==12845 and game.run.score==5400,"regular run still earns boss Bits and score after practice")
	# A fresh player must not gain a resume slot or a save file by practicing.
	for suffix: String in ["",".bak",".tmp"]:
		if FileAccess.file_exists(EMPTY_SAVE+suffix): DirAccess.remove_absolute(EMPTY_SAVE+suffix)
	game.profile=Profile.new(); game.arena.profile=game.profile; game.profile.path=EMPTY_SAVE
	launch(game,8,10,0); win(game); game.show_title()
	verify(game.profile.checkpoint.is_empty() and not FileAccess.file_exists(EMPTY_SAVE) and find_button(game,"Continue boss encounter")==null,"fresh-profile practice creates no checkpoint or save file")
	game.practice_boss=9; game.practice_wave=20; game.start_practice(); game.arena._physics_process(1.0/60)
	# quit() returns synchronously before the SceneTree stops; inspect disk immediately.
	game.quit_game()
	verify(not FileAccess.file_exists(EMPTY_SAVE) and game.profile.checkpoint.is_empty(),"actual quit from practice performs no profile write")
	game.free()
	var report: String="%d boss-practice checks; %d failures\nOwned build, 80 boss/strength/rail combinations, no rewards, byte-identical saved runs, input, retries, settings and quit.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
