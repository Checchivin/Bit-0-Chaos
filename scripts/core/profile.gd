class_name Profile
extends RefCounted
signal changed
var bits: int = 0
var levels: Array = [0,0,0]
var highest_era: int = 0
var record: int = 0
# Separate from record, which also counts a normal wave before its boss dies.
var completed_boss_wave: int = 0
var checkpoint: Dictionary = {}
var settled: Array = []
var settings: Dictionary = {"auto_fire":false,"deadzone":0.3,"volume":0.3,"effects_volume":0.8,"music_volume":0.35,"bindings":{},"playtest_reports":true,"background_detail":2,"reduced_effects":false,"visual_era":-1,"fullscreen":OS.has_feature("steam_deck"),"hints_seen":[]}
var path: String = "user://profile-v1.json"
var error: String = ""
var load_blocked: bool = false
var rejected_copy: String = ""
func data() -> Dictionary:
	return {"version":1,"bits":bits,"levels":levels,"highest_era":highest_era,"record":record,"completed_boss_wave":completed_boss_wave,"checkpoint":checkpoint,"settled":settled,"settings":settings}
func number_in(value: Variant, minimum: float, maximum: float, integer: bool = false) -> bool:
	if not (value is int or value is float): return false
	var n: float=float(value)
	return is_finite(n) and n>=minimum and n<=maximum and (not integer or n==floorf(n))
func valid(d: Variant) -> bool:
	if not d is Dictionary or not number_in(d.get("version"),1,1,true): return false
	for key: String in ["bits","highest_era","record"]:
		if not d.get(key) is float and not d.get(key) is int: return false
		if float(d[key])!=floorf(float(d[key])) or not is_finite(float(d[key])) or float(d[key]) < 0 or float(d[key]) > 1000000000: return false
	if not number_in(d.get("completed_boss_wave",0),0,1000000,true): return false
	if int(d.get("completed_boss_wave",0))%10!=0: return false
	if int(d.highest_era)>=int(Rules.DATA.available_eras) or not d.get("levels") is Array or d.levels.size()!=3: return false
	for v: Variant in d.levels:
		if not (v is float or v is int) or not is_finite(float(v)) or float(v)!=floorf(float(v)) or v<0 or v>100000: return false
	if not d.get("checkpoint",{}) is Dictionary or not d.get("settings",{}) is Dictionary or not d.get("settled",[]) is Array: return false
	var cp: Dictionary = d.get("checkpoint",{})
	if not cp.is_empty():
		if not number_in(cp.get("wave"),1,1000000,true) or not number_in(cp.get("rail"),0,3,true): return false
		if cp.get("kind","") not in ["normal","regular","super"]: return false
		for key: String in ["seed","score"]:
			if not number_in(cp.get(key),0,9007199254740991,true): return false
		if not number_in(cp.get("health"),0,Rules.max_health(d.levels)): return false
		if not cp.get("run_id") is String or cp.run_id.is_empty(): return false
		if not number_in(cp.get("pulse_cooldown",0),0,float(Rules.DATA.pulse_cooldown)): return false
		if not number_in(cp.get("last_portal",-5),-5,float(cp.wave),true): return false
		if not number_in(cp.get("entry_x",192),20,364): return false
	if d.get("settled",[]).size()>256: return false
	for id: Variant in d.get("settled",[]):
		if not id is String or id.is_empty(): return false
	var options: Dictionary = d.get("settings",{})
	if options.has("fullscreen") and not options.fullscreen is bool: return false
	var hints: Variant=options.get("hints_seen",[])
	if not hints is Array or hints.size()>7: return false
	for lesson: Variant in hints:
		if lesson not in ["move","fire","pulse","return","guardian","splitter","lancer"]: return false
	if options.has("auto_fire") and not options.auto_fire is bool: return false
	if options.has("playtest_reports") and not options.playtest_reports is bool: return false
	if options.has("reduced_effects") and not options.reduced_effects is bool: return false
	if options.has("background_detail") and not number_in(options.background_detail,0,2,true): return false
	if options.has("visual_era") and not number_in(options.visual_era,-1,int(d.highest_era),true): return false
	if not options.get("bindings",{}) is Dictionary: return false
	for setting: String in ["volume","effects_volume","music_volume","deadzone"]:
		if options.has(setting) and (not (options[setting] is float or options[setting] is int) or not is_finite(float(options[setting])) or float(options[setting])<0 or float(options[setting])>1): return false
	for action: String in options.get("bindings",{}):
		if action not in InputRouter.ACTIONS or not options.bindings[action] is Array or options.bindings[action].is_empty(): return false
		for entry: Variant in options.bindings[action]:
			if not entry is Dictionary or entry.get("type","") not in ["key","button","axis"]: return false
			var maximum: int=2147483647 if entry.type=="key" else 127 if entry.type=="button" else JOY_AXIS_MAX-1
			if not number_in(entry.get("code"),1 if entry.type=="key" else 0,maximum,true): return false
			if entry.type=="axis" and (not number_in(entry.get("value"),-1,1) or absf(float(entry.value))!=1): return false
	return true
func display_era() -> int:
	var selected: int=int(settings.get("visual_era",-1))
	return Visuals.era(highest_era) if selected<0 else mini(Visuals.era(selected),Visuals.era(highest_era))
func select_visual_era(selected: int) -> bool:
	if selected< -1 or selected>highest_era:
		error="Unlock that era before selecting it."; return false
	var previous: int=int(settings.get("visual_era",-1))
	settings.visual_era=selected
	if not save(): settings.visual_era=previous; return false
	changed.emit(); return true
func set_audio_level(setting: String, value: float) -> bool:
	if setting not in ["volume","effects_volume","music_volume"] or not number_in(value,0,1):
		error="Choose a volume from 0 to 100%."; return false
	var existed: bool=settings.has(setting)
	var previous: Variant=settings.get(setting)
	settings[setting]=value
	if not save():
		if existed: settings[setting]=previous
		else: settings.erase(setting)
		return false
	changed.emit(); return true
func load_profile() -> void:
	load_blocked=false; error=""; rejected_copy=""
	var found: bool=false
	for candidate: String in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate) and not DirAccess.dir_exists_absolute(candidate): continue
		found=true
		var parser := JSON.new()
		var parse_error: Error = parser.parse(FileAccess.get_file_as_string(candidate))
		var d: Variant = parser.data if parse_error==OK else null
		# An older backup must never silently downgrade a newer profile.
		if d is Dictionary and number_in(d.get("version"),0,9007199254740991,true) and d.version!=1:
			load_blocked=true; error="This save uses an unsupported version. Open it with the matching game version."; return
		if not valid(d):
			error = "Invalid save; trying backup."
			continue
		bits=int(d.bits); levels=d.levels; highest_era=int(d.highest_era); record=int(d.record)
		completed_boss_wave=int(d.get("completed_boss_wave",0))
		checkpoint=d.get("checkpoint",{}); settled=d.get("settled",[]); settings.merge(d.get("settings",{}),true)
		error="Recovered backup. The rejected save will be preserved." if candidate!=path else ""
		return
	if found:
		load_blocked=true; error="The save and its backup could not be loaded. Restore a valid save, then retry."
func valid_file(candidate: String) -> bool:
	var parser := JSON.new()
	return parser.parse(FileAccess.get_file_as_string(candidate))==OK and valid(parser.data)
func save() -> bool:
	if load_blocked: return false
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		error = "Save unavailable: " + error_string(FileAccess.get_open_error()); return false
	file.store_string(JSON.stringify(data())); file.close()
	if not valid(JSON.parse_string(FileAccess.get_file_as_string(path+".tmp"))):
		error="Save validation failed"; return false
	if FileAccess.file_exists(path) and not valid_file(path):
		# Preserve exact rejected bytes before replacing a recovered primary.
		rejected_copy=path+".rejected-"+str(Time.get_unix_time_from_system())+"-"+str(Time.get_ticks_usec())
		if DirAccess.copy_absolute(path,rejected_copy)!=OK or FileAccess.get_file_as_bytes(path)!=FileAccess.get_file_as_bytes(rejected_copy):
			error="Could not preserve the rejected save"; return false
	# Never replace a recovered, valid backup with a corrupt primary.
	if FileAccess.file_exists(path) and valid_file(path):
		var backup_result: Error = DirAccess.copy_absolute(path,path+".bak.tmp")
		if backup_result != OK or not valid_file(path+".bak.tmp"):
			error="Save backup failed"; return false
		backup_result=DirAccess.rename_absolute(path+".bak.tmp",path+".bak")
		if backup_result != OK:
			error="Save backup replace failed: " + error_string(backup_result); return false
	var result: Error = DirAccess.rename_absolute(path+".tmp",path)
	if result != OK: error="Save replace failed: " + error_string(result); return false
	error=""; return true
func buy(track: int) -> bool:
	if track not in range(3) or int(levels[track])>=100000: return false
	var price: int = Rules.cost(int(levels[track]))
	if bits < price: return false
	var before: Dictionary = data().duplicate(true)
	bits -= price; levels[track]=int(levels[track])+1
	refresh_era()
	# Upgrade, currency, and the resumable hull increase form one transaction.
	if track==0 and not checkpoint.is_empty():
		checkpoint=checkpoint.duplicate(true)
		checkpoint.health=float(checkpoint.health)+float(Rules.DATA.hull_health)
	if not save():
		bits=int(before.bits); levels=before.levels; highest_era=int(before.highest_era); checkpoint=before.checkpoint; return false
	changed.emit(); return true
func refresh_era() -> void:
	# Preserve earned styles, including legacy profiles with the earlier rules.
	highest_era=maxi(highest_era,Rules.era(levels,completed_boss_wave))
func bank(id: String, reward: int) -> bool:
	if id in settled: return false
	bits=mini(1000000000,bits+maxi(0,reward)); settled.append(id)
	if settled.size()>256: settled.pop_front()
	return true
