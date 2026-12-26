extends RefCounted
## Race All opponents are identified by the exported arcade name, just like
## the practice comparison. Retain the target actually raced, even after removal.
const Records := preload("res://scripts/core/rush_records.gd")
const MAX_BYTES := 4*1024*1024
const MAX_TIME := 4*2147483647
var times := {}
var unavailable := false

static func key(pilot: String, era: int, wave: int) -> String:
	return "%s/%d/%d"%[pilot,era,wave]

func best(pilot: String, era: int, wave: int) -> int:
	return times.get(key(pilot,era,wave),{}).get("time",0)

func read(profile_path: String) -> void:
	times={}
	var path := profile_path+SaveSlots.RACE_ALL_SUFFIX
	if not FileAccess.file_exists(path):
		unavailable=DirAccess.dir_exists_absolute(path)
		return
	unavailable=true
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES: return
	var json := JSON.new()
	if json.parse(file.get_as_text())!=OK: return
	var data: Variant=json.data
	if not data is Dictionary or not Records.whole_number(data.get("version"),1,1) or not data.get("times") is Dictionary: return
	var checked := {}
	for id: String in data.times:
		var row: Variant=data.times[id]
		if not row is Dictionary or not SaveSlots.valid_name(row.get("pilot")): return
		if not Records.whole_number(row.get("era"),0,Rules.DATA.available_eras-1): return
		if not Records.whole_number(row.get("wave"),1,100) or int(row.wave) not in Rules.PRACTICE_WAVES: return
		if id!=key(row.pilot,int(row.era),int(row.wave)): return
		if not Records.whole_number(row.get("time"),4,MAX_TIME) or not Records.whole_number(row.get("target"),4,MAX_TIME): return
		checked[id]={"pilot":row.pilot,"era":int(row.era),"wave":int(row.wave),"time":int(row.time),"target":int(row.target)}
	times=checked
	unavailable=false

func record(saves: SaveSlots, profile: Profile, run: RunState) -> String:
	if not run.practice or not run.series or run.rush_index>=0 or run.rival_id!="practice_friend" or run.health<=0: return ""
	if run.practice_leg!=Rules.RUSH_ORDER.size()-1 or run.practice_boss!=Rules.RUSH_ORDER[-1]: return ""
	if run.series_ghosts.size()!=Rules.RUSH_ORDER.size() or not SaveSlots.valid_name(run.rival_label): return ""
	if run.practice_era not in range(profile.highest_era+1) or run.wave not in Rules.PRACTICE_WAVES: return ""
	if run.rush_splits.size()!=Rules.RUSH_ORDER.size() or run.rush_targets.size()!=Rules.RUSH_ORDER.size(): return ""
	var time := run.rush_splits[-1]
	var target := run.rush_targets[-1]
	if not Records.valid_splits(run.rush_splits,time) or not Records.valid_splits(run.rush_targets,target): return ""
	if time>MAX_TIME or target>MAX_TIME: return "Race All PB not saved"
	read(profile.path)
	if unavailable: return "Race All PB unavailable"
	var pilot := run.rival_label
	var previous := best(pilot,run.practice_era,run.wave)
	var label := "Race All PB "+RunState.format_rush_time(time)
	if previous==time: return "Matched "+label
	if previous>0 and time>previous:
		return "Race All PB %s · +%s"%[RunState.format_rush_time(previous),RunState.format_rush_time(time-previous)]
	var updated := times.duplicate()
	updated[key(pilot,run.practice_era,run.wave)]={"pilot":pilot,"era":run.practice_era,"wave":run.wave,"time":time,"target":target}
	var data := {"version":1,"times":updated}
	if JSON.stringify(data).length()>MAX_BYTES or not saves.write_preference(profile.path+SaveSlots.RACE_ALL_SUFFIX,data):
		return "Race All PB not saved"
	times=updated
	return "New "+label+(" · -"+RunState.format_rush_time(previous-time) if previous>0 else "")
