extends SceneTree

var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func pulse_effect(game: Control) -> Dictionary:
	for effect: Dictionary in game.arena.effects:
		if effect.get("pulse",false): return effect
	return {}

func simulation(game: Control, era_value: int, reduced: bool) -> String:
	game.profile.highest_era=era_value; game.profile.settings.reduced_effects=reduced; game.profile.settings.auto_fire=true
	game.new_run(); game.run.seed_value=4242; game.run.wave=22; game.start_encounter(); game.arena.fire_armed=true
	for tick: int in range(300):
		if tick==50: game.arena.special()
		game.arena._physics_process(1.0/60)
	var enemies: Array=[]
	for actor: Actor in game.arena.enemies: enemies.append([actor.kind,actor.position,actor.hp,actor.age,actor.motion_rng.state])
	return str([game.run.health,game.run.score,game.run.pending,game.arena.pulse_timer,game.arena.elapsed,game.arena.plan,enemies,game.arena.shots,game.arena.hostile])

func run_tests() -> void:
	verify(Rules.era([11,11,11],60)==3 and int(Rules.DATA.available_eras)>=4 and Visuals.era(3)==3,"Pixel Chaos uses the wave-60 hybrid requirement and retains its own art")
	var manifest: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json"))
	var families: int=0
	for entry: Dictionary in manifest:
		if int(entry.era)!=3: continue
		families+=1
		var frames: SpriteFrames=Visuals.frames(3,str(entry.id))
		verify(frames.get_frame_count("idle")==4 and int(entry.grid[0])==4 and frames.get_frame_texture("idle",3).get_size()==Vector2(int(entry.frame_size[0]),int(entry.frame_size[1])),"four native frames load for "+str(entry.id))
	verify(families==30,"Pixel Chaos ships all eighteen families and twelve component variants")
	# The first frame has new geometry, and boss state frames also change pixels.
	for family: String in ["player","drone","diver","weaver","guardian","splitter","fragment","lancer","swarm_mother","prism_warden","scrap_colossus","chaos_engine"]:
		var before: Image=Visuals.texture(2,family).get_image(); var after: Image=Visuals.texture(3,family).get_image()
		var size: int=after.get_height(); var silhouette_changed: bool=false
		for y: int in range(size):
			for x: int in range(size):
				if before.get_pixel(x,y).a!=after.get_pixel(x,y).a: silhouette_changed=true
		verify(silhouette_changed,"Pixel Chaos adds geometry rather than only recoloring "+family)
	for family: String in ["swarm_mother","prism_warden","scrap_colossus","chaos_engine","pulse","explosion"]:
		var frames: SpriteFrames=Visuals.frames(3,family)
		var variants: Dictionary={}
		for frame: int in range(4): variants[frames.get_frame_texture("idle",frame).get_image().get_data().hex_encode().sha256_text()]=true
		verify(variants.size()>=3,"multiple distinct pose/effect frames exist for "+family)
	for family: String in ["player","weapon","engine"]:
		var variants: Dictionary={}
		for rank: int in [0,1,3,6,10]: variants[Visuals.component(3,family,rank).get_frame_texture("idle",0).get_image().get_data().hex_encode().sha256_text()]=true
		verify(variants.size()==5,"independent component tiers remain visually distinct: "+family)
	var bounded: bool=true; var reduced_safe: bool=true; var pure: bool=true
	for era_value: int in range(4):
		for tier: int in range(5):
			for progress: float in [0.0,0.08,0.35,0.7,1.0]:
				var full: Array[Dictionary]=CombatFX.pulse(era_value,progress,Vector2(192,352),tier,false)
				var reduced: Array[Dictionary]=CombatFX.pulse(era_value,progress,Vector2(192,352),tier,true)
				if full!=CombatFX.pulse(era_value,progress,Vector2(192,352),tier,false): pure=false
				if full.size()>26 or (progress==1 and not full.is_empty()): bounded=false
				if reduced.size()!=(0 if progress==1 else 1): reduced_safe=false
				for item: Dictionary in full:
					if item.points.size()>65 or item.width>2 or item.color.a<0 or item.color.a>1: bounded=false
					for point: Vector2 in item.points:
						if not point.is_finite() or point!=point.round(): bounded=false
	verify(bounded and pure,"one hundred pulse plans are reproducible, finite, pixel-aligned, bounded and expire fully")
	verify(reduced_safe,"reduced effects use exactly one outline with no extra arcs or sparks in every era")
	verify(CombatFX.pulse(3,0.2,Vector2(192,352),4,false).size()>CombatFX.pulse(3,0.2,Vector2(192,352),0,false).size(),"owned Core detail adds bounded pulse ornament")
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile=Profile.new(); game.profile.path="res://builds/pixel-profile.json"; game.arena.profile=game.profile; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	game.profile.levels=[8,10,7]; game.profile.highest_era=3; game.profile.bits=500
	verify(game.profile.save() and game.profile.save(),"create an existing fourth-era profile and backup")
	var primary: PackedByteArray=FileAccess.get_file_as_bytes(game.profile.path); var backup: PackedByteArray=FileAccess.get_file_as_bytes(game.profile.path+".bak")
	game.show_title(); game.update_hud()
	verify(game.arena.era==3 and not game.hud.visible and game.menu_box.get_child(1).text.contains("Pixel Chaos") and game.profile.highest_era==3,"already-qualified saves adopt Pixel Chaos")
	verify(FileAccess.get_file_as_bytes(game.profile.path)==primary and FileAccess.get_file_as_bytes(game.profile.path+".bak")==backup,"displaying the fourth era performs no profile migration or save write")
	verify(str(game.arena.weapon.sprite_frames.get_frame_texture("idle",3).atlas.resource_path).ends_with("era_03/weapon_4.png"),"owned advanced weapons render through the fourth-era component family")
	game.show_shop(true); await process_frame; await process_frame
	verify(game.menu_box.get_child(1).text.contains("Pixel Chaos") and (game.menu.get_theme_stylebox("panel") as StyleBoxFlat).border_color==Visuals.trim(3),"shop and menu theme reflect Pixel Chaos")
	verify(game.menu_box.get_minimum_size().y<=500,"fourth-era hangar remains inside the accessible menu viewport")
	game.profile.levels=[11,11,10]; game.profile.completed_boss_wave=60; game.profile.highest_era=2; game.profile.bits=10000; game.profile.checkpoint={}; game.purchase(2,true)
	verify(game.state=="era_reveal" and game.profile.highest_era==3 and game.arena.era==3,"the qualifying visual purchase commits and reveals Pixel Chaos")
	game.show_shop(true); game.profile.levels=[6,6,6]; game.profile.highest_era=3
	for rail: int in range(4):
		game.profile.settings.auto_fire=false; game.profile.settings.reduced_effects=false; game.new_run(); game.run.wave=22; game.run.rail=rail; game.start_encounter()
		game.arena.clear_transients(); game.arena.spawn({"kind":0,"x":192.0,"y":120.0})
		var target: Actor=game.arena.enemies[0]; target.hp=1000; target.max_hp=1000
		game.arena.hostile.append({"pos":Vector2(40,100),"vel":Vector2.ZERO,"life":5.0})
		game.arena.player_x=140; game.arena.special()
		var pulse: Dictionary=pulse_effect(game)
		verify(is_equal_approx(target.hp,1000-Rules.pulse(game.profile.levels)) and game.arena.hostile.is_empty() and game.arena.pulse_timer==Rules.cooldown(game.profile.levels),"pulse resolves damage/clearing/cooldown exactly once at cast on rail %d"%rail)
		verify(pulse.pos==Vector2(140,352) and pulse.duration==CombatFX.PULSE_DURATION and pulse.tier==3 and Rules.to_screen(pulse.pos,rail)==Rules.to_screen(Vector2(game.arena.player_x,352),rail),"pulse origin and Core tier match the visible ship on rail %d"%rail)
		var count: int=game.arena.effects.size(); var hp: float=target.hp; game.arena.special()
		verify(target.hp==hp and game.arena.effects.size()==count,"cooldown rejects duplicate pulse damage and duplicate VFX on rail %d"%rail)
		game.pause_game(); var life: float=pulse.life; game.arena.set_physics_process(true); await physics_frame; await physics_frame; game.arena.set_physics_process(false)
		verify(pulse.life==life and target.hp==hp,"pause freezes the actual pulse effect on rail %d"%rail)
		game.unpause(); game.profile.settings.reduced_effects=true; target.hp=1000; game.arena.pulse_timer=0; game.arena.special()
		verify(is_equal_approx(target.hp,hp) and game.arena.hostile.is_empty(),"reduced effects preserve actual special damage on rail %d"%rail)
		game.arena.effects.clear()
		for index: int in range(64): game.arena.effects.append({"pos":Vector2.ZERO,"life":0.4})
		game.arena.pulse_timer=0; game.arena.special()
		verify(game.arena.effects.size()==64 and game.arena.effects[-1].get("pulse",false),"a successful pulse reserves one visual without exceeding the cosmetic cap on rail %d"%rail)
		game.arena._physics_process(0.8)
		verify(game.arena.effects.is_empty(),"pulse and temporary impacts expire without residue on rail %d"%rail)
		for kind: int in [8,9,10,11]:
			game.arena.clear_transients(); game.arena.spawn({"kind":kind,"x":192.0})
			var boss: Actor=game.arena.boss_actor()
			var health: float=boss.hp
			for pair: Array in [["warning",1],["firing",3],["open",2],["recovery",0]]:
				boss.boss_phase=pair[0]; boss.update_pose()
				verify(boss.sprite.frame==int(pair[1]) and boss.hp==health and boss.sprite.scale==Vector2.ONE,"boss %d state %s selects a fixed-bound pose without changing HP on rail %d"%[kind,str(pair[0]),rail])
			if kind in [8,10]:
				if kind==8: boss.boss_phase="summon"
				game.arena.damage_enemy(boss,10)
				verify(boss.hp==health and game.arena.effects.is_empty(),"immune boss %d does not show misleading damage sparks on rail %d"%[kind,rail])
			if kind==10:
				game.arena.damage_enemy(boss,1000000,0); game.arena.damage_enemy(boss,1000000,1); boss.update_pose()
				verify(boss.sprite.frame==2,"Colossus exposed-core recovery selects its open pose on rail %d"%rail)
	# A clear must bank/advance immediately while its harmless pulse finishes.
	game.new_run(); game.run.last_portal=1; game.start_encounter(); game.arena.clear_transients(); game.arena.plan.clear(); game.arena.spawn_index=0
	game.arena.spawn({"kind":0,"x":80.0,"y":100.0}); game.arena.special(); game.arena._physics_process(0.02)
	verify(game.run.wave==2 and game.state=="combat" and not pulse_effect(game).is_empty(),"instant wave clear advances normally while keeping the current pulse fade")
	game.arena._physics_process(0.02)
	var next_target: Actor=game.arena.enemies[0]; var next_hp: float=next_target.hp
	game.arena._physics_process(0.02)
	verify(next_target.hp==next_hp and not pulse_effect(game).is_empty(),"a carried pulse is cosmetic and cannot damage newly spawned targets")
	game.show_shop(false); var intermission: float=game.arena.elapsed; game.arena._physics_process(0.8)
	verify(game.arena.effects.is_empty() and game.arena.elapsed==intermission,"shop intermissions finish cosmetic fades without advancing combat time")
	var normal: String=simulation(game,0,false)
	verify(simulation(game,3,false)==normal and simulation(game,3,true)==normal,"five seconds of real combat and a pulse are identical across old/new era and effect modes")
	game.profile.settings.auto_fire=false; game.new_run(); game.profile.save()
	primary=FileAccess.get_file_as_bytes(game.profile.path); backup=FileAccess.get_file_as_bytes(game.profile.path+".bak")
	game.practice_boss=11; game.practice_wave=100; game.practice_rail=3; game.start_practice(); game.arena._physics_process(0.02)
	var engine: Actor=game.arena.boss_actor(); game.arena.special(); game.arena.damage_enemy(engine,engine.max_hp*0.4)
	var phase: bool=false
	for effect: Dictionary in game.arena.effects:
		if effect.get("phase",false): phase=true
	verify(engine.engine_stage==2 and engine.boss_phase=="transition" and phase and game.arena.hostile.is_empty(),"real Engine phase change clears hazards and emits its cosmetic transition burst")
	game.arena.damage_enemy(engine,1000000); game.arena._physics_process(0.02)
	verify(game.state=="practice_result" and game.arena.effects.is_empty() and game.arena.enemies.is_empty(),"practice victory clears all pulse, impact and phase visuals")
	verify(FileAccess.get_file_as_bytes(game.profile.path)==primary and FileAccess.get_file_as_bytes(game.profile.path+".bak")==backup,"pulse/phase VFX and practice victory preserve real progression bytes")
	game.show_title(); game.new_run(); game.arena.special(); game.change_save()
	verify(game.state=="save_select" and game.arena.era==0 and game.arena.effects.is_empty(),"changing save clears the fourth-era pulse and returns to the neutral opening theme")
	game.queue_free(); await process_frame; await create_timer(0.5).timeout
	var report: String="%d Pixel Chaos/pulse checks; %d failures\nFour-frame art and components, 18-point unlock/adoption, bounded deterministic FX, all-rail cast timing/caps/pause, boss poses, simulation parity and practice/save cleanup.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
