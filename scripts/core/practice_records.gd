extends RefCounted
## Each pilot keeps one winning leg time per boss, era and strength. These
## records do not depend on a particular imported replay or starting rail.
const Records := preload("res://scripts/core/rush_records.gd")
# 140 bounded recordings (at most 87,384 base64 characters apiece) plus JSON.
const MAX_BYTES := 16*1024*1024
var times := {}
var ghosts := {}
var unavailable := false
var save_failed := false

static func key(era: int, wave: int, boss: int) -> String:
	return "%d/%d/%d"%[era,wave,boss]

func read(profile_path: String) -> void:
	times={}
	ghosts={}
	unavailable=false
	var path := profile_path+SaveSlots.PRACTICE_SUFFIX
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
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			for boss in Rules.RUSH_ORDER:
				var id := key(era,wave,boss)
				if not data.times.has(id): continue
				if not Records.whole_number(data.times[id],1,2147483647): return
				checked[id]=int(data.times[id])
	if checked.size()!=data.times.size(): return
	times=checked
	# Earlier saves only contain times. Decode paths on demand so opening a
	# board never needs to unpack every recording in a pilot's collection.
	var paths: Variant=data.get("ghosts",{})
	if paths is Dictionary:
		for id: String in times:
			if paths.get(id) is Dictionary: ghosts[id]=paths[id]
	unavailable=false

func best(era: int, wave: int, boss: int) -> int:
	return times.get(key(era,wave,boss),0)

func replay(era: int, wave: int, boss: int) -> RunState.Ghost:
	var data: Dictionary=ghosts.get(key(era,wave,boss),{})
	var ghost := RunState.Ghost.new()
	return ghost if ghost.decode_practice(data,best(era,wave,boss)) else null

func record_clear(saves: SaveSlots, profile: Profile, run: RunState) -> String:
	save_failed=false
	if not run.practice or run.rush_index>=0 or run.ghost==null or run.health<=0: return ""
	if run.practice_leg not in range(Rules.RUSH_ORDER.size()) or run.practice_boss!=Rules.RUSH_ORDER[run.practice_leg]: return ""
	if run.practice_era not in range(profile.highest_era+1) or run.wave not in Rules.PRACTICE_WAVES: return ""
	var time := run.rush_centiseconds()
	if time<=0 or time>2147483647:
		save_failed=true
		return "Practice time not saved"
	read(profile.path)
	if unavailable: return "Practice PBs unavailable · Time not saved"
	var id := key(run.practice_era,run.wave,run.practice_boss)
	var prior: int=times.get(id,0)
	if prior>0 and time>prior:
		return "Practice PB %s · Slower by %s"%[RunState.format_rush_time(prior),RunState.format_rush_time(time-prior)]
	var matched := "Matched practice PB · "+RunState.format_rush_time(prior)
	if time==prior and replay(run.practice_era,run.wave,run.practice_boss)!=null: return matched
	var path := run.recording.encode(time) if run.recording!=null else {}
	if time==prior and path.is_empty(): return matched
	var updated := times.duplicate()
	updated[id]=time
	var recordings := ghosts.duplicate()
	if path.is_empty():
		recordings.erase(id)
	else:
		path.phase=run.ghost.clock_phase
		recordings[id]=path
	if not saves.write_preference(profile.path+SaveSlots.PRACTICE_SUFFIX,{"version":1,"times":updated,"ghosts":recordings}):
		save_failed=true
		return "Practice time not saved · Check save access"
	times=updated
	ghosts=recordings
	if time==prior: return matched+" · Ghost saved"
	var notice := "New practice PB "+RunState.format_rush_time(time)
	return notice+" · First clear" if prior==0 else notice+" · Faster by "+RunState.format_rush_time(prior-time)
