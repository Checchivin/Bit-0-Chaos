extends RefCounted
## Only portable gameplay data crosses the file boundary. No profile import,
## resource loading, executable objects or file paths from the sender.
const Records := preload("res://scripts/core/rush_records.gd")
const PracticeRecords := preload("res://scripts/core/practice_records.gd")
const FORMAT := "bit-o-chaos.boss-rush"
const PRACTICE_FORMAT := "bit-o-chaos.boss-practice"
const EXTENSION := "bocghost"
const MAX_FILE := 98304
const MAX_LIBRARY := 8388608
var entries: Array[Dictionary]=[]
var path := ""
var error := ""
var blocked := false
var slots: SaveSlots
var practice := false

func _init(single_boss: bool = false) -> void:
	practice=single_boss

static func personal(records: Records, pilot: String, era: int, wave: int) -> Dictionary:
	var replay := records.replay(era,wave)
	if replay==null: return {}
	var best: Dictionary=records.entries(era,wave)[0]
	return {"format":FORMAT,"version":1,"pilot":pilot,"era":era,"wave":wave,
		"rail":best.rail,"time":best.time,"splits":best.splits,"ghost":replay.encode(best.time)}

static func personal_practice(records: PracticeRecords, pilot: String, era: int, wave: int, boss: int) -> Dictionary:
	var replay := records.replay(era,wave,boss)
	if replay==null: return {}
	var time := records.best(era,wave,boss)
	return {"format":PRACTICE_FORMAT,"version":1,"pilot":pilot,"era":era,"wave":wave,
		"boss":boss,"time":time,"ghost":replay.encode_practice(time)}

static func validated(data: Variant, single_boss: bool = false) -> Dictionary:
	var format_id := PRACTICE_FORMAT if single_boss else FORMAT
	if not data is Dictionary or not data.get("format") is String or data.format!=format_id or not Records.whole_number(data.get("version"),1,1): return {}
	if not SaveSlots.valid_name(data.get("pilot")): return {}
	if not Records.whole_number(data.get("era"),0,Rules.DATA.available_eras-1): return {}
	if not Records.whole_number(data.get("wave"),1,100) or int(data.wave) not in Rules.PRACTICE_WAVES: return {}
	if not Records.whole_number(data.get("time"),1,2147483647): return {}
	var replay := RunState.Ghost.new()
	if single_boss:
		if not Records.whole_number(data.get("boss"),0,Rules.ENEMY_NAMES.size()-1) or int(data.boss) not in Rules.RUSH_ORDER: return {}
		if data.has("splits") or not replay.decode_practice(data.get("ghost"),int(data.time)): return {}
		return {"format":PRACTICE_FORMAT,"version":1,"pilot":data.pilot,"era":int(data.era),"wave":int(data.wave),
			"boss":int(data.boss),"time":int(data.time),"ghost":replay.encode_practice(int(data.time))}
	if data.has("boss") or not Records.whole_number(data.get("rail"),0,Rules.RAILS.size()-1): return {}
	if not Records.valid_splits(data.get("splits"),int(data.time)): return {}
	if not replay.decode(data.get("ghost"),int(data.time)): return {}
	var splits: Array[int]=[]
	splits.assign(data.splits)
	return {"format":FORMAT,"version":1,"pilot":data.pilot,"era":int(data.era),"wave":int(data.wave),
		"rail":int(data.rail),"time":int(data.time),"splits":splits,"ghost":replay.encode(int(data.time))}

static func read_data(source: String, limit: int) -> Variant:
	var file := FileAccess.open(source,FileAccess.READ)
	if file==null or file.get_length()>limit: return null
	var json := JSON.new()
	return json.data if json.parse(file.get_as_text())==OK else null

func open(saves: SaveSlots, profile_path: String) -> void:
	slots=saves
	path=profile_path+(SaveSlots.PRACTICE_FRIENDS_SUFFIX if practice else SaveSlots.FRIENDS_SUFFIX)
	error=""
	entries.clear()
	blocked=false
	if not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path): return
	var data: Variant=read_data(path,MAX_LIBRARY)
	if not data is Dictionary or not Records.whole_number(data.get("version"),1,1) or not data.get("friends") is Array:
		blocked=true
	else:
		for raw: Variant in data.friends:
			var entry := validated(raw,practice)
			if entry.is_empty():
				blocked=true
				break
			entries.append(entry)
	if blocked:
		entries.clear()
		error="Cannot read saved ghosts. Check save access."

func export_file(destination: String, best: Dictionary) -> bool:
	error=""
	if destination.get_extension().to_lower()!=EXTENSION:
		error="Use the .bocghost extension."
		return false
	var checked := validated(best,practice)
	if checked.is_empty() or not slots.write_preference(destination,checked):
		error="Could not export this ghost."
		return false
	return true

func import_file(source: String) -> int:
	return import_data(read_data(source,MAX_FILE))

func import_data(raw: Variant) -> int:
	if blocked: return -1
	error=""
	var entry := validated(raw,practice)
	if entry.is_empty():
		error="Invalid or unsupported ghost file."
		return -1
	var existing := entries.find(entry)
	if existing>=0: return existing
	var updated := entries.duplicate()
	updated.append(entry)
	return updated.size()-1 if store(updated) else -1

func remove(index: int) -> bool:
	if blocked or index<0 or index>=entries.size(): return false
	var updated := entries.duplicate()
	updated.remove_at(index)
	return store(updated)

func store(updated: Array[Dictionary]) -> bool:
	var data := {"version":1,"friends":updated}
	if JSON.stringify(data).length()>MAX_LIBRARY:
		error="Ghost library full. Remove a ghost first."
		return false
	if not slots.write_preference(path,data):
		error="Could not save ghosts. Check save access."
		return false
	entries=updated
	error=""
	return true
