extends SceneTree

var checks: int=0
var failures: Array[String]=[]

func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)

func _initialize() -> void: call_deferred("run_tests")

func button(game: Control, prefix: String) -> Button:
	for node: Node in game.menu_nodes():
		if node is Button and node.text.begins_with(prefix): return node
	return null

func silhouette(era: int, family: String) -> String:
	var bitmap: Image=Visuals.texture(era,family).get_image()
	var result: String=""
	for y: int in range(bitmap.get_height()):
		for x: int in range(bitmap.get_width()/2): result+="1" if bitmap.get_pixel(x,y).a>0 else "0"
	return result

func opaque_iou(era_a: int, era_b: int, family: String) -> float:
	var first: Image = Visuals.texture(era_a, family).get_image().get_region(Rect2i(0, 0, 96, 96))
	var second: Image = Visuals.texture(era_b, family).get_image().get_region(Rect2i(0, 0, 96, 96))
	var intersection: int = 0
	var union: int = 0
	for y: int in range(96):
		for x: int in range(96):
			var a: bool = first.get_pixel(x, y).a > 0.0
			var b: bool = second.get_pixel(x, y).a > 0.0
			if a and b: intersection += 1
			if a or b: union += 1
	return float(intersection) / float(maxi(1, union))

func simulation(game: Control, era_value: int) -> String:
	game.profile.highest_era=era_value; game.new_run(); game.run.seed_value=4242; game.run.wave=22; game.start_encounter()
	game.arena.fire_armed=true; game.profile.settings.auto_fire=true
	for tick: int in range(300): game.arena._physics_process(1.0/60)
	var enemies: Array=[]
	for actor: Actor in game.arena.enemies: enemies.append([actor.kind,actor.position,actor.hp,actor.age])
	return str([game.run.health,game.run.score,game.run.pending,game.arena.player_x,game.arena.elapsed,game.arena.plan,enemies,game.arena.shots,game.arena.hostile])

func run_tests() -> void:
	verify(Visuals.era(0)==0 and Visuals.era(1)==1 and Visuals.era(2)==2 and Visuals.era(4)==4,"all unlocked eras select the newest available art without losing later unlocks")
	verify(Rules.era([6,6,6],30)==2 and int(Rules.DATA.available_eras)>=3,"Color Arcade renders at the wave-30 hybrid requirement")
	for style in [0,1]:
		var hull := Visuals.frames(style,"player").get_frame_texture("idle",0).get_image()
		verify(hull.get_pixel(16,18).a==0 and hull.get_pixel(16,4).a>0,"the early scout has a hollow hull and visible nose")
		for family: String in Visuals.ENEMY_ART:
			var atlas := Visuals.texture(style,family)
			var size := 96 if family in Visuals.Fleet.BOSSES else 32
			verify(atlas is ImageTexture and atlas.get_size()==Vector2(2*size,size),"vector poses keep the gameplay pivot for "+family)
			if size==96:
				var center := atlas.get_image().get_region(Rect2i(44,44,8,8))
				verify(center.is_invisible(),"the vector hull leaves room for the live boss core "+family)
		verify(Visuals.ship_icon(style,[10,10,10]).get_size()==Vector2(64,64),"early pilot icon fits the selector")
	for family: String in ["player","drone","diver","weaver","guardian","lancer","swarm_mother","prism_warden","scrap_colossus","chaos_engine"]:
		verify(silhouette(2,family)!=silhouette(1,family),"Color Arcade has new silhouette geometry: "+family)
	for family: String in ["swarm_mother","prism_warden","scrap_colossus","chaos_engine"]:
		verify(opaque_iou(4,5,family)<0.98 and opaque_iou(5,6,family)<0.98,"late-era boss construction changes at Full Spectrum/Neon/Ascendant: "+family)
	for era_value: int in range(3):
		for family: String in ["player","weapon","engine"]:
			var previous: String=silhouette(era_value,family)
			for tier: int in range(1,5):
				var current: String=silhouette(era_value,"%s_%d"%[family,tier])
				verify(current!=previous,"distinct composed detail at era %d %s tier %d"%[era_value,family,tier])
				previous=current
	for pair: Array in [[0,0],[1,1],[2,1],[3,2],[5,2],[6,3],[9,3],[10,4],[100,4]]:
		verify(Visuals.detail(int(pair[0]))==int(pair[1]),"branch detail threshold: "+str(pair))
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	game.profile=Profile.new(); game.profile.path="res://builds/presentation-profile.json"; game.arena.profile=game.profile; game.audio.volume=0
	game.set_physics_process(false); game.arena.set_physics_process(false)
	game.profile.levels=[8,10,7]; game.profile.highest_era=2
	verify(game.profile.save(),"save an existing later-era profile before the new art is selected")
	var primary: PackedByteArray=FileAccess.get_file_as_bytes(game.profile.path)
	game.show_title(); game.update_hud(); await process_frame
	verify(game.arena.era==2 and not game.hud.visible and game.menu_box.get_child(1).text.contains("Color Arcade"),"existing upgraded profiles receive Color Arcade on title and HUD immediately")
	verify(FileAccess.get_file_as_bytes(game.profile.path)==primary and game.profile.highest_era==2,"rendering an existing profile leaves its save bytes and later unlocks intact")
	var expected: String="era_02/player_3.png"
	verify(str(game.arena.player.sprite_frames.get_frame_texture("idle",0).atlas.resource_path).ends_with(expected),"owned Hull selects its independent brace layer")
	verify(str(game.arena.weapon.sprite_frames.get_frame_texture("idle",0).atlas.resource_path).ends_with("era_02/weapon_4.png"),"owned Weapons select full cannon detail")
	verify(str(game.arena.engine.sprite_frames.get_frame_texture("idle",0).atlas.resource_path).ends_with("era_02/engine_3.png"),"owned Core selects its independent ion wake")
	game.show_shop(true); await process_frame; await process_frame
	verify(game.menu_box.get_child(1).text.contains("Color Arcade") and game.pilot_art.detail.contains("Full bulwark at rank 10"),"shop explains the displayed era and next branch detail milestone")
	verify(game.menu_box.get_minimum_size().y<=500,"hangar preview and purchase controls fit the existing menu (%s)"%str(game.menu_box.get_minimum_size()))
	verify((game.menu.get_theme_stylebox("panel") as StyleBoxFlat).border_color==Visuals.trim(2),"title and shop use the third-era panel theme")
	# A real purchase crossing nine points commits the new era and shows a skippable reveal.
	game.profile.levels=[6,6,5]; game.profile.completed_boss_wave=30; game.profile.highest_era=1; game.profile.bits=1000; game.profile.checkpoint={}; game.profile.save()
	game.purchase(2,true); await process_frame; await process_frame
	verify(game.state=="era_reveal" and game.profile.highest_era==2 and game.arena.era==2,"committed purchase applies Color Arcade before the unlock reveal")
	verify(root.gui_get_focus_owner() is Button and button(game,"Skip")!=null,"era reveal has a focused skip action")
	var back := InputEventAction.new(); back.action="back"; back.pressed=true; game._input(back)
	verify(game.state=="hangar" and not game.arena.active,"Back skips the reveal to its safe shop, without starting combat")
	var disk := Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(disk.highest_era==2 and disk.levels.map(func(value: Variant) -> int: return int(value))==[6,6,6],"Color Arcade and the upgrade survive a process-style profile reload")
	# Failure cannot reveal an uncommitted era or alter the current displayed art.
	game.profile.levels=[6,6,5]; game.profile.completed_boss_wave=30; game.profile.highest_era=1; game.profile.bits=1000; game.profile.path="res://builds/no-art-save/profile.json"
	game.purchase(2,true)
	verify(game.state=="hangar" and game.profile.highest_era==1 and game.arena.era==1,"failed purchase save rolls back the unlock and keeps the earlier art")
	game.profile.path="res://builds/presentation-profile.json"; game.profile.levels=[3,3,3]; game.profile.highest_era=2
	for era_value: int in range(3):
		for rail: int in range(4):
			game.profile.highest_era=era_value; game.new_run(); game.run.rail=rail; game.run.wave=22; game.start_encounter(); game.arena._physics_process(0.02); game.update_hud()
			verify(game.arena.era==era_value and game.arena.rotation==0 and game.hud.rotation==0 and is_equal_approx(game.display.rotation,Rules.angle(rail)),"era %d rail %d rotates the display while keeping simulation/HUD stable"%[era_value,rail])
			for kind: int in [8,9,10,11]:
				game.arena.clear_transients(); game.arena.spawn({"kind":kind,"x":192.0}); game.update_hud(); await process_frame
				var boss: Actor=game.arena.boss_actor()
				verify(boss.sprite.sprite_frames.get_frame_texture("idle",0).get_size()==Vector2(96,96) and boss.sprite.sprite_frames.get_frame_texture("idle",0).atlas==Visuals.texture(era_value,Visuals.ENEMY_ART[boss.kind]),"native boss %d loads the correct era %d on rail %d"%[kind,era_value,rail])
			verify(game.sidebar.get_rect().end.y<game.hint.position.y and game.hint.get_rect().end.y<=860,"boss HUD stays within its upright sidebar at era %d rail %d"%[era_value,rail])
	var existing: Actor=game.arena.boss_actor()
	for style in [6,5,4,3,2,1,0]:
		game.profile.highest_era=style
		game.arena.apply_art()
		verify((game.arena.player.material!=null)==(style>=3) and (existing.sprite.material!=null)==(style>=3),"live ship and boss lighting follow era %d"%style)
		verify(game.arena.starfield.era==style and game.arena.starfield.sky.color==Visuals.background(style),"starfield follows active art for era %d"%style)
	var field = game.arena.starfield
	var start: float = field.seconds
	game.profile.settings.reduced_effects=true
	game.arena._physics_process(0.1)
	verify(field.seconds==start,"reduced effects holds the sky still during combat")
	game.profile.settings.reduced_effects=false
	game.profile.settings.background_detail=0
	game.arena.apply_background()
	game.arena._physics_process(0.1)
	verify(field.detail==0 and field.seconds==start,"disabled backgrounds stop scrolling")
	game.profile.settings.background_detail=1
	game.arena.apply_background()
	game.arena._physics_process(0.1)
	verify(field.detail==1 and is_equal_approx(field.seconds,start+0.1),"low detail resumes the existing starfield clock")
	game.profile.settings.background_detail=2
	var reference: String=simulation(game,0)
	for style in range(1,7):
		verify(simulation(game,style)==reference,"era %d preserves five seconds of actual combat, damage, spawns and RNG"%style)
	game.profile.highest_era=2
	game.profile.settings.background_detail=0; game.profile.settings.reduced_effects=true; game.profile.save()
	disk=Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(disk.settings.background_detail==0 and disk.settings.reduced_effects,"background density and reduced effects persist independently")
	var legacy: Dictionary=disk.data().duplicate(true); legacy.settings.erase("background_detail"); legacy.settings.erase("reduced_effects")
	verify(disk.valid(legacy),"legacy schema-1 profiles need no migration for presentation settings")
	legacy.settings.background_detail=1.5
	verify(not disk.valid(legacy),"malformed decoration settings are rejected")
	game.show_title(); var levels: Array=game.profile.levels.duplicate(); game.on_death(); game.new_run()
	verify(game.profile.highest_era==2 and game.arena.era==2 and game.profile.levels==levels,"death and restart retain Color Arcade and composed upgrade detail")
	game.queue_free(); await process_frame
	var report: String="%d presentation checks; %d failures\nThree eras, 36 component variants, saved-profile adoption, purchase/reveal rollback, all 12 era/rail combinations and four bosses, cosmetic simulation parity and accessibility settings.\n"%[checks,failures.size()]+"\n".join(failures)
	print(report)
	quit(0 if failures.is_empty() else 1)
