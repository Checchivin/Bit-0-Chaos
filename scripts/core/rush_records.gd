extends RefCounted
## Independent of Profile.data(). The suffix keeps times with the pilot on archive.
const LIMIT := 5
var times := {}
var unavailable := false

static func key(era: int, wave: int) -> String:
	return "%d/%d"%[era,wave]

func read(profile_path: String) -> void:
	times={}
	unavailable=false
	var path := profile_path+SaveSlots.RUSH_SUFFIX
	if not FileAccess.file_exists(path):
		unavailable=DirAccess.dir_exists_absolute(path)
		return
	var file := FileAccess.open(path,FileAccess.READ)
	unavailable=true
	# One bounded replay per era/strength, plus the five timing rows.
	if file==null or file.get_length()>4194304: return
	var json := JSON.new()
	if json.parse(file.get_as_text())!=OK: return
	var data: Variant=json.data
	if not data is Dictionary or data.get("version")!=1 or not data.get("times") is Dictionary: return
	var checked := {}
	for era in range(Rules.DATA.available_eras):
		for wave in Rules.PRACTICE_WAVES:
			var id := key(era,wave)
			if not data.times.has(id): continue
			var rows: Variant=data.times[id]
			if not rows is Array or rows.is_empty() or rows.size()>LIMIT: return
			var previous := 0
			checked[id]=[]
			for row: Variant in rows:
				if not row is Dictionary: return
				if not whole_number(row.get("time"),1,2147483647) or not whole_number(row.get("rail"),0,Rules.RAILS.size()-1): return
				if row.time<previous: return
				previous=int(row.time)
				var entry := {"time":previous,"rail":int(row.rail)}
				if row.has("splits"):
					if not valid_splits(row.splits,previous): return
					var splits: Array[int]=[]
					splits.assign(row.splits)
					entry.splits=splits
					if checked[id].is_empty() and row.has("ghost"):
						entry.ghost=row.ghost
				checked[id].append(entry)
	if checked.size()!=data.times.size(): return
	times=checked
	unavailable=false

static func whole_number(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and value==int(value)

static func valid_splits(values: Variant, finish: int) -> bool:
	if not values is Array or values.size()!=Rules.RUSH_ORDER.size(): return false
	var last := 0
	for value: Variant in values:
		if not whole_number(value,last+1,finish): return false
		last=int(value)
	return last==finish

func entries(era: int, wave: int) -> Array:
	return times.get(key(era,wave),[])

func best(era: int, wave: int) -> int:
	var rows := entries(era,wave)
	return 0 if rows.is_empty() else int(rows[0].time)

func best_text(era: int, wave: int) -> String:
	var time := best(era,wave)
	return RunState.format_rush_time(time) if time>0 else "--:--.--"

func targets(era: int, wave: int) -> Array[int]:
	var rows := entries(era,wave)
	var result: Array[int]=[]
	if rows.is_empty(): return result
	if rows[0].has("splits"):
		result.assign(rows[0].splits)
	else:
		# Earlier leaderboards only recorded the final time.
		result.resize(Rules.RUSH_ORDER.size())
		result[-1]=rows[0].time
	return result

func replay(era: int, wave: int) -> RunState.Ghost:
	var rows := entries(era,wave)
	if rows.is_empty() or not rows[0].has("ghost"): return null
	var ghost := RunState.Ghost.new()
	return ghost if ghost.decode(rows[0].ghost,rows[0].time) else null

func record(saves: SaveSlots, profile: Profile, run: RunState) -> String:
	if not run.practice or run.rush_index!=Rules.RUSH_ORDER.size()-1 or run.practice_boss!=Rules.RUSH_ORDER[-1] or run.health<=0: return ""
	var time := run.rush_centiseconds()
	var era := run.display_era(profile)
	if time<=0 or run.wave not in Rules.PRACTICE_WAVES or run.rail not in range(Rules.RAILS.size()): return ""
	if not valid_splits(run.rush_splits,time): return "Time not saved   ·   Incomplete splits"
	read(profile.path)
	if unavailable: return "Time not saved   ·   Leaderboard unavailable"
	var prior := best(era,run.wave)
	var rows := entries(era,run.wave).duplicate()
	var ghost := {}
	if run.recording!=null and (prior==0 or time<=prior):
		ghost=run.recording.encode(time)
	var rank := 0
	while rank<rows.size() and rows[rank].time<=time:
		# An equal time can upgrade an older record that has no replay.
		if rank==0 and prior==time and not ghost.is_empty() and replay(era,run.wave)==null: break
		if rows[rank].time==time and not rows[rank].has("splits"): break
		rank+=1
	if rank<LIMIT:
		var entry := {"time":time,"rail":run.rail,"splits":run.rush_splits.duplicate()}
		if rank==0:
			if not ghost.is_empty(): entry.ghost=ghost
			if not rows.is_empty():
				rows[0]=rows[0].duplicate()
				rows[0].erase("ghost")
		rows.insert(rank,entry)
		if rows.size()>LIMIT: rows.pop_back()
		var updated := times.duplicate()
		updated[key(era,run.wave)]=rows
		if not saves.write_preference(profile.path+SaveSlots.RUSH_SUFFIX,{"version":1,"times":updated}):
			return "Time not saved   ·   Check save access"
		times=updated
	if prior==0: return "New personal best   ·   First clear"
	if time<prior: return "New personal best   ·   Faster by "+RunState.format_rush_time(prior-time)
	if time==prior: return "Matched personal best"
	return "Personal best   "+RunState.format_rush_time(prior)+"   ·   +"+RunState.format_rush_time(time-prior)
