extends SceneTree
var checks: int=0
var failures: Array[String]=[]
var economy: Array[String]=[]
func verify(value: bool, message: String) -> void:
	checks+=1
	if not value: failures.append(message); printerr("FAIL: "+message)
func _initialize() -> void: call_deferred("run_tests")
func fresh(game: Control, name_value: String) -> void:
	game.profile=Profile.new(); game.profile.path="res://builds/era-"+name_value+".json"; game.arena.profile=game.profile
	game.profile.settings.volume=0; game.audio.volume=0
	game.new_run(); game.arena.set_physics_process(false); game.set_physics_process(false)
func balanced(total: int) -> Array:
	return [total/3+(1 if total%3>0 else 0),total/3+(1 if total%3>1 else 0),total/3]
func run_tests() -> void:
	verify(Rules.DATA.era_wave_thresholds.map(func(v: Variant) -> int: return int(v))==[0,10,30,60,80,100,200],"six agreed boss milestones")
	verify(Rules.DATA.era_names==["Monochrome","First Signal","Color Arcade","Pixel Chaos","Full Spectrum","Neon Overdrive","Chaos Ascendant"],"all seven eras retain their order")
	verify(Rules.progress([100,0,0])==28 and Rules.progress([100,100,100])==84,"extended per-track contribution cap")
	for i: int in range(1,7):
		var total: int=int(Rules.DATA.era_thresholds[i]); var wave: int=int(Rules.DATA.era_wave_thresholds[i])
		verify(Rules.era(balanced(total),wave)==i,"both requirements unlock era %d"%i)
		verify(Rules.era(balanced(total),wave-1)<i,"purchases alone cannot unlock era %d"%i)
		verify(Rules.era(balanced(total-1),wave)<i,"boss alone cannot unlock era %d"%i)
	# Check attainable investment against actual seeded enemy plans and boss bonuses.
	# Includes splitter children, excludes optional Mother escorts and repeat-run income.
	var minimum: Array=[]; var maximum: Array=[]
	minimum.resize(7); minimum.fill(2147483647); maximum.resize(7); maximum.fill(0)
	for seed_value: int in range(1,33):
		var income: int=0
		for wave: int in range(1,201):
			income+=10+2*wave
			for spec: Dictionary in Rules.plan(wave,seed_value):
				income+=int(Rules.DATA.kill_bits[int(spec.kind)])
				if int(spec.kind)==5: income+=2*int(Rules.DATA.kill_bits[6])
			if Rules.boss_after(wave)!="none": income+=(10+2*wave)*(25 if wave%100==0 else 10)
			var index: int=Rules.DATA.era_wave_thresholds.map(func(v: Variant) -> int: return int(v)).find(wave)
			if index>0:
				minimum[index]=mini(int(minimum[index]),income); maximum[index]=maxi(int(maximum[index]),income)
	for index: int in range(1,7):
		var ranks: Array=balanced(int(Rules.DATA.era_thresholds[index])); var spent: int=0
		for rank: int in ranks:
			for level: int in range(rank): spent+=Rules.cost(level)
		verify(spent<=int(minimum[index]),"one successful run can fund era %d across 32 plan seeds"%index)
		economy.append("%s | boss %d | upgrades %d | balanced ranks %s | cost %d | earned %d–%d"%[Rules.DATA.era_names[index],int(Rules.DATA.era_wave_thresholds[index]),int(Rules.DATA.era_thresholds[index]),str(ranks),spent,int(minimum[index]),int(maximum[index])])
	var game: Control=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame
	for index: int in range(1,7):
		fresh(game,"milestone-%d"%index)
		game.profile.levels=balanced(int(Rules.DATA.era_thresholds[index])); game.profile.highest_era=index-1
		game.run.wave=int(Rules.DATA.era_wave_thresholds[index]); game.run.kind="normal"
		game.run.health=Rules.max_health(game.profile.levels); game.encounter_cleared()
		verify(game.state=="boss_ready" and game.profile.highest_era==index-1 and game.profile.completed_boss_wave==0,"normal wave does not prematurely award era %d"%index)
		game.encounter_cleared()
		verify(game.state=="era_reveal" and game.profile.highest_era==index and game.arena.era==index and game.run.wave==int(Rules.DATA.era_wave_thresholds[index])+1,"boss victory commits and reveals era %d"%index)
		var disk:=Profile.new(); disk.path=game.profile.path; disk.load_profile()
		verify(disk.highest_era==index and disk.completed_boss_wave==int(Rules.DATA.era_wave_thresholds[index]) and int(disk.checkpoint.wave)==game.run.wave,"era %d and boss/checkpoint survive reload"%index)
		game.show_shop(false); game.show_visual_menu("shop"); await process_frame; await process_frame
		verify(game.menu_box.get_child_count()==11 and game.menu_box.get_minimum_size().y<=500,"all seven choices plus Auto/Back fit the menu")
		for node: Node in game.menu_box.get_children():
			if node is Button and node.disabled: verify(node.focus_mode==Control.FOCUS_NONE,"locked era skips navigation")
	# Requirements can be met in the opposite order, across runs, with manual art retained.
	fresh(game,"purchase-last"); game.profile.completed_boss_wave=200; game.profile.levels=[28,28,27]; game.profile.highest_era=5
	game.profile.settings.visual_era=1; game.profile.bits=100000; game.purchase(2,true)
	verify(game.state=="era_reveal" and game.profile.highest_era==6 and game.arena.era==1,"purchase finishes final unlock while respecting a manual selection")
	var disk:=Profile.new(); disk.path=game.profile.path; disk.load_profile()
	verify(disk.highest_era==6 and disk.settings.visual_era==1,"final unlock and manual style persist")
	# Insufficient investment waits for a later purchase; practice cannot earn milestones.
	fresh(game,"boss-first"); game.run.wave=30; game.run.kind="regular"; game.encounter_cleared()
	verify(game.profile.completed_boss_wave==30 and game.profile.highest_era==0,"boss milestone persists without enough upgrades")
	game.profile.levels=[2,2,1]; game.profile.bits=1000; game.purchase(2,true)
	verify(game.profile.highest_era==1 and game.state=="era_reveal","later purchase uses earned boss milestone")
	game.new_run(); verify(game.profile.completed_boss_wave==30,"boss achievement survives a new run")
	fresh(game,"practice"); game.profile.levels=[28,28,28]; game.run.practice=true; game.run.wave=200; game.run.kind="super"; game.encounter_cleared()
	verify(game.profile.completed_boss_wave==0 and game.profile.highest_era==0 and game.state=="practice_result","practice victory awards no progression")
	# Failed purchases roll back rank, Bits and ERA; failed boss save waits for retry.
	fresh(game,"failed-purchase"); game.profile.completed_boss_wave=200; game.profile.levels=[28,28,27]; game.profile.highest_era=5; game.profile.bits=100000
	game.profile.path="res://builds/missing-era-folder/profile.json"; var before: String=JSON.stringify(game.profile.data()); game.purchase(2,true)
	verify(JSON.stringify(game.profile.data())==before and game.state=="hangar","failed purchase cannot commit/reveal an era")
	fresh(game,"failed-boss"); game.profile.levels=[2,2,2]; game.run.wave=10; game.run.kind="regular"
	var old_path: String=game.profile.path; game.profile.path="res://builds/missing-era-folder/profile.json"; game.encounter_cleared()
	verify(game.state=="save_error","failed boss settlement pauses on retry UI")
	disk=Profile.new(); disk.path=old_path; disk.load_profile(); verify(disk.highest_era==0,"failed boss unlock is absent from disk")
	game.profile.path=old_path
	for node: Node in game.menu_box.get_children():
		if node is Button and node.text=="Retry save": node.pressed.emit(); break
	verify(game.state=="era_reveal" and game.profile.highest_era==1,"retry saves pending boss unlock and reveals once")
	disk=Profile.new(); disk.path=old_path; disk.load_profile(); verify(disk.highest_era==1 and disk.completed_boss_wave==10,"retry persists boss unlock")
	# Optional schema-1 field: loading older saves is read-only and preserves earned looks.
	var legacy: Dictionary=disk.data(); legacy.erase("completed_boss_wave"); legacy.highest_era=4; legacy.levels=[10,10,10]; legacy.settings.visual_era=4
	var legacy_path: String="res://builds/era-legacy.json"; var f:=FileAccess.open(legacy_path,FileAccess.WRITE); f.store_string(JSON.stringify(legacy)); f.close()
	var bytes: PackedByteArray=FileAccess.get_file_as_bytes(legacy_path)
	disk=Profile.new(); disk.path=legacy_path; disk.load_profile()
	verify(not disk.load_blocked and disk.highest_era==4 and disk.display_era()==4 and disk.completed_boss_wave==0 and FileAccess.get_file_as_bytes(legacy_path)==bytes,"legacy Full Spectrum save retains earned style without rewriting")
	for bad: Variant in [-1,11,200.5,"200",1000010]:
		var malformed: Dictionary=disk.data(); malformed.completed_boss_wave=bad; verify(not disk.valid(malformed),"invalid milestone rejected: "+str(bad))
	# Added families / palettes are distinct and reduced effects stay bounded.
	for style: int in [5,6]:
		for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/manifest.json")):
			if int(entry.era)!=style: continue
			var frames: SpriteFrames=Visuals.frames(style,str(entry.id)); var previous: SpriteFrames=Visuals.frames(style-1,str(entry.id))
			verify(frames.get_frame_count("idle")==6 and frames.get_frame_texture("idle",0).get_image().get_data()!=previous.get_frame_texture("idle",0).get_image().get_data(),"distinct six-frame family: %d/%s"%[style,str(entry.id)])
		verify(CombatFX.pulse(style,0.5,Vector2(192,352),4,true).size()==1,"reduced pulse remains a single outline")
		verify(Visuals.accent(style)!=Visuals.threat(style) and Visuals.core(style)!=Visuals.threat(style),"new palette distinguishes hazards from friendly/core colors")
	game.queue_free(); await process_frame
	var report: String="%d ERA progression checks; %d failures\n"%[checks,failures.size()]+"\n".join(failures)+"\n\nEconomy: seeded normal-wave kills + clears + required bosses; no replay income or optional escorts.\n"+"\n".join(economy)+"\n"
	print(report)
	quit(0 if failures.is_empty() else 1)
