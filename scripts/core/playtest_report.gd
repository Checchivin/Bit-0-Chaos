class_name PlaytestReport
extends RefCounted

# Session observations are disposable and never participate in progression saves.
const LIMIT: int = 200
var enabled: bool = false
var directory: String = "user://playtests"
var error: String = ""
var session_id: String = ""
var baseline: Dictionary = {}
var current: Dictionary = {}
var encounters: Array[Dictionary] = []
var purchases: Array[Dictionary] = []
var milestones: Dictionary = {}
var regular_seconds: float = 0
var practice_seconds: float = 0
var attempts: int = 0
var totals: Dictionary = {"cleared":0,"deaths":0,"practice_wins":0,"practice_deaths":0,"banked_bits":0,"purchases":0,"damage":{},"practice_damage":{}}

func initialize(profile: Profile) -> void:
	baseline={"levels":profile.levels.duplicate(),"bits":profile.bits,"highest_era":profile.highest_era,"visual_era":profile.display_era(),"record":profile.record,"has_checkpoint":not profile.checkpoint.is_empty()}
	baseline.fresh_profile=Rules.progress(profile.levels)==0 and profile.bits==0 and profile.record==0 and profile.checkpoint.is_empty()
	# This ID does not consume gameplay randomness.
	session_id=Time.get_datetime_string_from_system(true).replace(":","-")+"-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())

func start(run: RunState, profile: Profile, boss: int) -> void:
	finish("restarted")
	if not enabled: return
	if session_id.is_empty(): initialize(profile)
	attempts+=1
	current={"attempt":attempts,"run_id":run.run_id,"seed":run.seed_value,"wave":run.wave,"kind":run.kind,"practice":run.practice,"rail":Rules.RAILS[run.rail],"boss":Rules.ENEMY_NAMES[boss] if boss>=0 else "","levels":profile.levels.duplicate(),"era":run.display_era(profile),"highest_era":profile.highest_era,"health_start":run.health,"health_end":run.health,"seconds":0.0,"damage":{},"hits":0,"returns":0,"volleys":0,"pulses":0,"last_damage_source":"","reward_committed":false,"banked_bits":0}
	if not run.practice:
		affordability(profile)
		if boss>=0 and not milestones.has("first_boss_seconds"): milestones.first_boss_seconds=regular_seconds

func tick(delta: float) -> void:
	if current.is_empty(): return
	current.seconds=float(current.seconds)+delta
	if current.practice: practice_seconds+=delta
	else: regular_seconds+=delta

func damage(amount: float, source: String, health: float) -> void:
	if current.is_empty(): return
	current.health_end=health; current.last_damage_source=source
	current.hits=int(current.hits)+1
	current.damage[source]=float(current.damage.get(source,0))+amount
	var key: String="practice_damage" if current.practice else "damage"
	totals[key][source]=float(totals[key].get(source,0))+amount

func count(key: String) -> void:
	if not current.is_empty(): current[key]=int(current[key])+1

func finish(outcome: String, health: float = -1) -> int:
	if current.is_empty(): return -1
	if health>=0: current.health_end=health
	current.outcome=outcome
	current.death_source=current.last_damage_source if outcome=="died" else ""
	if outcome=="cleared":
		var key: String="practice_wins" if current.practice else "cleared"
		totals[key]=int(totals[key])+1
	elif outcome=="died":
		var key: String="practice_deaths" if current.practice else "deaths"
		totals[key]=int(totals[key])+1
	var id: int=int(current.attempt)
	encounters.append(current); current={}
	if encounters.size()>LIMIT: encounters.pop_front()
	flush()
	return id

func settlement(attempt: int, bits: int, profile: Profile) -> void:
	for encounter: Dictionary in encounters:
		if int(encounter.attempt)!=attempt or encounter.practice or encounter.reward_committed: continue
		encounter.reward_committed=true; encounter.banked_bits=bits
		totals.banked_bits=int(totals.banked_bits)+bits
		affordability(profile); flush(); return

func affordability(profile: Profile) -> void:
	if milestones.has("first_affordable_upgrade_seconds"): return
	var cheapest: int=Rules.cost(int(profile.levels.min()))
	if profile.bits>=cheapest: milestones.first_affordable_upgrade_seconds=regular_seconds

func purchased(track: int, price: int, previous_era: int, profile: Profile) -> void:
	if not enabled: return
	if session_id.is_empty(): initialize(profile)
	var row: Dictionary={"track":["Hull","Weapons","Chaos Core"][track],"rank":int(profile.levels[track]),"cost":price,"bits_remaining":profile.bits,"regular_seconds":regular_seconds,"highest_era":profile.highest_era,"rendered_era":profile.display_era()}
	purchases.append(row)
	if purchases.size()>LIMIT: purchases.pop_front()
	totals.purchases=int(totals.purchases)+1
	if not milestones.has("first_purchase_seconds"): milestones.first_purchase_seconds=regular_seconds
	eras_unlocked(previous_era,profile)

func eras_unlocked(previous_era: int, profile: Profile) -> void:
	if not enabled: return
	for era: int in range(previous_era+1,profile.highest_era+1):
		var key: String="era_%d_unlock_seconds"%era
		if not milestones.has(key): milestones[key]=regular_seconds
	flush()

func snapshot() -> Dictionary:
	return {"report_version":1,"build":ProjectSettings.get_setting("application/config/version"),"session_id":session_id,"baseline":baseline,"timing":"Active simulation seconds; pause, menus, shops and transitions excluded. Session observations may include resumed or interrupted encounters.","regular_seconds":regular_seconds,"practice_seconds":practice_seconds,"attempts":attempts,"totals":totals,"milestones":milestones,"recent_encounters":encounters,"recent_purchases":purchases,"retained_limit":LIMIT,"in_progress":current}

func overview() -> String:
	var text: String="Recording %s / %s\n"%["ON" if enabled else "OFF","Fresh profile" if baseline.get("fresh_profile",false) else "Existing profile"]
	text+="Regular combat %.1fs / Practice %.1fs\nClears %d / Deaths %d / Purchases %d / Bits banked %d\nPractice wins %d / Deaths %d\n"%[regular_seconds,practice_seconds,int(totals.cleared),int(totals.deaths),int(totals.purchases),int(totals.banked_bits),int(totals.practice_wins),int(totals.practice_deaths)]
	text+="First affordable upgrade: %s / Purchase: %s\n"%["%.1fs"%float(milestones.first_affordable_upgrade_seconds) if milestones.has("first_affordable_upgrade_seconds") else "pending","%.1fs"%float(milestones.first_purchase_seconds) if milestones.has("first_purchase_seconds") else "pending"]
	text+="First Signal: %s / First boss: %s\n"%["%.1fs"%float(milestones.era_1_unlock_seconds) if milestones.has("era_1_unlock_seconds") else "pending","%.1fs"%float(milestones.first_boss_seconds) if milestones.has("first_boss_seconds") else "pending"]
	if not encounters.is_empty():
		var row: Dictionary=encounters[-1]
		text+="Latest: %s wave %d / %s / %s\n%.1fs / Hull %.0f to %.0f / Returns %d\n"%["Practice" if row.practice else "Run",int(row.wave),str(row.rail),str(row.outcome),float(row.seconds),float(row.health_start),float(row.health_end),int(row.returns)]
		if not str(row.death_source).is_empty(): text+="Death: %s\n"%str(row.death_source)
	text+="Active combat time only; session totals. Reports save locally.\nRecording changes apply from the next encounter."
	return text

func summary(limit: int = LIMIT) -> String:
	var text: String="BIT-O-CHAOS / PLAYTEST REPORT\nBuild %s\nRecording: %s\n"%[ProjectSettings.get_setting("application/config/version"),"ON" if enabled else "OFF"]
	text+="Regular combat: %.1fs / Practice: %.1fs\nClears: %d / Deaths: %d / Banked Bits: %d / Purchases: %d\nPractice wins: %d / Deaths: %d\n"%[regular_seconds,practice_seconds,int(totals.cleared),int(totals.deaths),int(totals.banked_bits),int(totals.purchases),int(totals.practice_wins),int(totals.practice_deaths)]
	text+="\nActive simulation time only. Pauses and menus are excluded.\n"
	if not baseline.is_empty():
		text+="Started with Hull/Weapons/Core %s; %d Bits.\nFresh profile: %s. Timings cover this app session only.\n"%[str(baseline.levels),int(baseline.bits),str(baseline.fresh_profile)]
	for key: String in milestones: text+="%s: %.1fs\n"%[key.replace("_"," "),float(milestones[key])]
	for key: String in ["damage","practice_damage"]:
		text+="\n%s:\n"%key.replace("_"," ").capitalize()
		for source: String in totals[key]: text+="  %s: %.1f HP\n"%[source,float(totals[key][source])]
	text+="\nRecent encounters (%d of %d retained):\n"%[mini(limit,encounters.size()),encounters.size()]
	for index: int in range(maxi(0,encounters.size()-limit),encounters.size()):
		var encounter: Dictionary=encounters[index]
		text+="%sWave %d %s / %s / %s / %.1fs / Hull %.1f to %.1f / returns %d / Bits %d%s\n"%["PRACTICE " if encounter.practice else "",int(encounter.wave),str(encounter.boss) if not str(encounter.boss).is_empty() else str(encounter.kind),str(encounter.rail),str(encounter.outcome),float(encounter.seconds),float(encounter.health_start),float(encounter.health_end),int(encounter.returns),int(encounter.banked_bits)," (settlement pending)" if encounter.outcome=="cleared" and not encounter.practice and not encounter.reward_committed else ""]
		if not str(encounter.death_source).is_empty(): text+="  Death: %s\n"%str(encounter.death_source)
	text+="\nPurchases:\n"
	for index: int in range(maxi(0,purchases.size()-limit),purchases.size()):
		var row: Dictionary=purchases[index]
		text+="%.1fs: %s rank %d / %d Bits / %d remaining\n"%[float(row.regular_seconds),str(row.track),int(row.rank),int(row.cost),int(row.bits_remaining)]
	return text

func write_file(path: String, contents: String) -> bool:
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null: error="Could not write playtest report: "+error_string(FileAccess.get_open_error()); return false
	file.store_string(contents); file.flush()
	var result: Error=file.get_error(); file.close()
	if result==OK: result=DirAccess.rename_absolute(path+".tmp",path)
	if result!=OK: error="Could not finish playtest report: "+error_string(result); return false
	return true

func flush() -> bool:
	if session_id.is_empty() or (attempts==0 and purchases.is_empty()): return true
	error=""
	var result: Error=DirAccess.make_dir_recursive_absolute(directory)
	if result!=OK: error="Could not create playtest folder: "+error_string(result); return false
	var path: String=directory.path_join(session_id)
	if not write_file(path+".json",JSON.stringify(snapshot(),"\t")): return false
	return write_file(path+".txt",summary())
