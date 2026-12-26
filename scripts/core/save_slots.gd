class_name SaveSlots
extends RefCounted

const COUNT: int=3
const PILOTS := ["original","1","2","3"]
const RUSH_SUFFIX := ".boss-rush.json"
const RACE_ALL_SUFFIX := ".race-all.json"
const PRACTICE_SUFFIX := ".ghost-practice.json"
const NAME_SUFFIX := ".name.json"
const FRIENDS_SUFFIX := ".friends.json"
const PRACTICE_FRIENDS_SUFFIX := ".practice-friends.json"
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const NAME_LENGTH := 8
var directory: String="user://saves"
var legacy_path: String="user://profile-v1.json"
var legacy_reports: String="user://playtests"
var error: String=""

func allowed(id: String) -> bool:
	return id in PILOTS

func title(id: String) -> String:
	var chosen := pilot_name(id)
	if not chosen.is_empty(): return chosen
	return "Original save" if id=="original" else "Pilot "+id

static func valid_name(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length()>NAME_LENGTH: return false
	for c in value:
		if not LETTERS.contains(c): return false
	return true

func pilot_name(id: String) -> String:
	if not allowed(id): return ""
	var file_path := path(id)+NAME_SUFFIX
	if not FileAccess.file_exists(file_path): return ""
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(file_path))
	return data.name if data is Dictionary and valid_name(data.get("name")) else ""

func rename_pilot(id: String, value: String) -> bool:
	return exists(id) and valid_name(value) and write_preference(path(id)+NAME_SUFFIX,{"name":value})

func path(id: String) -> String:
	if not allowed(id): return ""
	return legacy_path if id=="original" else directory.path_join("slot-"+id).path_join("profile-v1.json")

func reports_path(id: String) -> String:
	return legacy_reports if id=="original" else path(id).get_base_dir().path_join("playtests")

func exists(id: String) -> bool:
	if not allowed(id): return false
	if id!="original": return DirAccess.dir_exists_absolute(path(id).get_base_dir()) or FileAccess.file_exists(path(id).get_base_dir())
	if FileAccess.file_exists(directory.path_join("original-deleted.json")): return false
	return FileAccess.file_exists(legacy_path) or FileAccess.file_exists(legacy_path+".bak") or DirAccess.dir_exists_absolute(legacy_path)

func entries() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for id: String in PILOTS:
		if not exists(id): continue
		var candidate: Profile=load_slot(id)
		if candidate==null: continue
		var summary: String="Needs recovery" if candidate.load_blocked else "%s  ·  Best wave %d  ·  %d Bits"%[Rules.DATA.era_names[candidate.display_era()],candidate.record,candidate.bits]
		result.append({"id":id,"title":title(id),"summary":summary,"profile":candidate})
	return result

func load_slot(id: String) -> Profile:
	error=""
	if not exists(id): error="That save is no longer available."; return null
	var candidate := Profile.new(); candidate.path=path(id); candidate.load_profile()
	if not FileAccess.file_exists(candidate.path) and not FileAccess.file_exists(candidate.path+".bak"):
		candidate.load_blocked=true; candidate.error="This save is incomplete. Choose another save or restore its files."
	return candidate

func create_slot(initial_settings: Dictionary = {}, chosen: String = "") -> String:
	error=""
	if not chosen.is_empty() and not valid_name(chosen): error="Choose a valid pilot name."; return ""
	var id: String=""
	for index: int in range(1,COUNT+1):
		if not exists(str(index)): id=str(index); break
	if id.is_empty(): error="All three pilot slots are occupied. Manage a pilot to make room."; return ""
	var staged: String=directory.path_join("creating-"+id+"-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	var result: Error=DirAccess.make_dir_recursive_absolute(staged)
	if result!=OK: error="Could not create a save: "+error_string(result); return ""
	var candidate := Profile.new(); candidate.path=staged.path_join("profile-v1.json")
	candidate.settings.merge(initial_settings.duplicate(true),true)
	if not candidate.save(): error=candidate.error; return ""
	if not chosen.is_empty() and not write_preference(candidate.path+NAME_SUFFIX,{"name":chosen}):
		error="Could not save the pilot name."; return ""
	var identity := FileAccess.open(staged.path_join("identity.txt"),FileAccess.WRITE)
	if identity==null: error="Could not finish the new save."; return ""
	identity.store_string(staged); identity.flush(); result=identity.get_error(); identity.close()
	if result!=OK: error="Could not finish the new save."; return ""
	# A completed profile becomes selectable in one directory rename. Never
	# overwrite a slot that appeared while creation was being prepared.
	if exists(id): error="That slot is now occupied. Try creating a save again."; return ""
	result=DirAccess.rename_absolute(staged,path(id).get_base_dir())
	if result!=OK: error="Could not finish the new save: "+error_string(result); return ""
	return id

func preference_path() -> String:
	return directory.path_join("last-pilot.json")

func remembered_pilot() -> Dictionary:
	if not FileAccess.file_exists(preference_path()): return {}
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(preference_path()))
	if not data is Dictionary or not data.get("id") is String or not allowed(data.id) or not data.get("identity") is String:
		return {"id":""}
	return data

func pilot_identity(id: String) -> String:
	if id=="original": return "original"
	var marker: String=path(id).get_base_dir().path_join("identity.txt")
	return FileAccess.get_sha256(marker) if FileAccess.file_exists(marker) else ""

func remember_pilot(id: String) -> void:
	if not exists(id): return
	write_preference(preference_path(),{"id":id,"identity":pilot_identity(id)})

func defaults_path() -> String:
	return legacy_path.get_base_dir().path_join("pilot-defaults.json")

func read_defaults() -> Dictionary:
	var defaults := Profile.new()
	if not FileAccess.file_exists(defaults_path()): return defaults.settings
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(defaults_path()))
	if data is Dictionary:
		var checked: Dictionary=defaults.data()
		checked.settings=data
		if defaults.valid(checked): defaults.settings.merge(data,true)
	return defaults.settings

func write_defaults(defaults: Dictionary) -> bool:
	return write_preference(defaults_path(),defaults)

func write_preference(target: String, data: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(target.get_base_dir())!=OK: return false
	var pending: String=target+".%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()]
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return false
	var contents: String=JSON.stringify(data)
	file.store_string(contents)
	file.close()
	if FileAccess.get_file_as_string(pending)==contents and DirAccess.rename_absolute(pending,target)==OK:
		return true
	DirAccess.remove_absolute(pending)
	return false

func fingerprint(id: String) -> String:
	if not exists(id): return ""
	var value: String=id
	for candidate: String in [path(id),path(id)+".bak",path(id)+RUSH_SUFFIX,path(id)+RACE_ALL_SUFFIX,path(id)+PRACTICE_SUFFIX,path(id)+NAME_SUFFIX,path(id)+FRIENDS_SUFFIX,path(id)+PRACTICE_FRIENDS_SUFFIX,path(id).get_base_dir().path_join("identity.txt") if id!="original" else ""]:
		if not candidate.is_empty() and FileAccess.file_exists(candidate): value+="/"+FileAccess.get_sha256(candidate)
	return value

func delete_slot(id: String, expected: String = "") -> bool:
	error=""
	if not exists(id): error="That save is no longer available."; return false
	if not expected.is_empty() and fingerprint(id)!=expected:
		error="That save changed. Review it again before deleting."; return false
	var archive: String=directory.path_join("deleted").path_join(("original" if id=="original" else "slot-"+id)+"-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec()))
	var result: Error=DirAccess.make_dir_recursive_absolute(archive.get_base_dir())
	if result!=OK: error="Could not delete the save: "+error_string(result); return false
	if id!="original":
		# Progress, backups, rush times and reports leave the selectable slot together.
		result=DirAccess.rename_absolute(path(id).get_base_dir(),archive)
		if result!=OK: error="Could not delete the save: "+error_string(result); return false
		return true
	# The old single profile has loose files beside unrelated user data. Preserve
	# every related file, then hide it atomically instead of risking partial removal
	# or having an old .bak silently resurrect a confirmed deletion.
	result=DirAccess.make_dir_recursive_absolute(archive)
	if result!=OK: error="Could not preserve the original save: "+error_string(result); return false
	var folder := DirAccess.open(legacy_path.get_base_dir())
	if folder==null: error="Could not read the original save folder."; return false
	var basename: String=legacy_path.get_file()
	for file: String in folder.get_files():
		if file!=basename and not file.begins_with(basename+"."): continue
		var source: String=legacy_path.get_base_dir().path_join(file)
		var destination: String=archive.path_join(file)
		result=DirAccess.copy_absolute(source,destination)
		if result!=OK or FileAccess.get_file_as_bytes(source)!=FileAccess.get_file_as_bytes(destination):
			error="Could not preserve the original save. Nothing was deleted."; return false
	var marker: String=directory.path_join("original-deleted.json")
	var handle := FileAccess.open(marker+".tmp",FileAccess.WRITE)
	if handle==null: error="Could not finish deleting the original save."; return false
	var contents: String=JSON.stringify({"archive":archive})
	handle.store_string(contents); handle.flush(); result=handle.get_error(); handle.close()
	if result!=OK or FileAccess.get_file_as_string(marker+".tmp")!=contents:
		error="Could not finish deleting the original save."; return false
	result=DirAccess.rename_absolute(marker+".tmp",marker)
	if result!=OK: error="Could not finish deleting the original save: "+error_string(result); return false
	return true
