class_name RunState
extends RefCounted
var wave: int = 1
var kind: String = "normal"
var rail: int = 0
var entry_x: float = 192
var seed_value: int = 1
var run_id: String = ""
var health: float = 100
var score: int = 0
var pending: int = 0
var pulse_cooldown: float = 0
var last_portal: int = -5
# Practice is session-only and never part of the resumable profile.
var practice: bool = false
var practice_boss: int = 8
var practice_era: int = -1
var practice_seconds := 0.0
var rush_index := -1
# A single leg never enters the full-rush advancement or record path.
var practice_leg := -1
var practice_best := 0

# Cumulative centiseconds at each clear. Pin the comparison run through results.
var rush_splits: Array[int] = []
var rush_targets: Array[int] = []
const Ghost := preload("res://scripts/core/rush_ghost.gd")
var recording: Ghost
var ghost: Ghost
var series_ghosts: Array[Ghost]=[]
var series_pbs := 0
var series_save_failed := false
var series: bool:
	get: return not series_ghosts.is_empty()
var show_splits: bool:
	get: return rush_index>=0 or series
var rival_id := ""
var rival_label := ""

func has_rush_intro() -> bool:
	return rush_index>0 or practice_leg>0

func rival_name() -> String:
	if not rival_label.is_empty(): return rival_label
	if rival_id.is_empty(): return "PB"
	return "ORIGINAL" if rival_id=="original" else "PILOT "+rival_id

func ghost_tag() -> String:
	if not rival_label.is_empty(): return rival_label.left(2)
	if rival_id.is_empty(): return "PB"
	return "OG" if rival_id=="original" else "P"+rival_id

func ghost_finished() -> bool:
	if series: return rush_centiseconds()>=leg_duration(rush_targets,practice_leg)
	return ghost!=null and rush_centiseconds()>=rush_targets[-1]

# Each imported fight has an independent clock phase. Sum the rounded leg
# times and don't count the final leg again on the results screen.
func series_time() -> int:
	if rush_splits.size()>practice_leg: return rush_splits[-1]
	return (rush_splits[-1] if not rush_splits.is_empty() else 0)+rush_centiseconds()

func set_practice_boss(boss: int) -> void:
	practice_boss=boss
	kind="super" if boss==11 else "regular"

static func format_rush_time(centiseconds: int) -> String:
	return "%02d:%02d.%02d"%[centiseconds/6000,(centiseconds/100)%60,centiseconds%100]

func rush_centiseconds() -> int:
	if practice_leg>=0:
		# The leaderboard subtracts two rounded cumulative splits. Round on
		# that same clock so replaying the exact number of ticks is a tie.
		var origin := float(ghost.clock_phase)/Ghost.RATE
		return roundi((origin+practice_seconds)*100.0)-roundi(origin*100.0)
	return roundi(practice_seconds*100.0)

func rush_target(index: int) -> int:
	return rush_targets[index] if index>=0 and index<rush_targets.size() else 0

func leg_time(index: int) -> int:
	return leg_duration(rush_splits,index)

static func leg_duration(splits: Array[int], index: int) -> int:
	# A finish-only record cannot tell us how long the final boss took.
	if index<0 or index>=splits.size() or (index>0 and splits[index-1]==0): return 0
	return splits[index]-(splits[index-1] if index>0 else 0)

func split_gap(index: int) -> String:
	if index<0 or index>=rush_splits.size(): return ""
	return time_gap(rush_splits[index],rush_target(index))

static func time_gap(player_time: int, target: int) -> String:
	if player_time==0 or target==0: return ""
	var delta := player_time-target
	if delta==0: return "EVEN"
	return ("AHEAD  -" if delta<0 else "BEHIND +")+format_rush_time(absi(delta))

func practice_time() -> String:
	if rush_index>=0 or practice_leg>=0: return format_rush_time(rush_centiseconds())
	var seconds := int(practice_seconds)
	return "%02d:%02d"%[seconds/60,seconds%60]

func display_era(profile: Profile) -> int:
	if practice and practice_era>=0 and practice_era<=profile.highest_era:
		return practice_era
	return profile.display_era()

func encounter_id() -> String:
	return run_id+":"+str(wave)+":"+kind
func checkpoint() -> Dictionary:
	return {"wave":wave,"kind":kind,"rail":rail,"entry_x":entry_x,"seed":seed_value,"run_id":run_id,"health":health,"score":score,"pulse_cooldown":pulse_cooldown,"last_portal":last_portal}
func restore(cp: Dictionary) -> void:
	practice=false
	practice_era=-1
	practice_seconds=0
	rush_index=-1
	practice_leg=-1
	practice_best=0
	rush_splits.clear()
	rush_targets.clear()
	series_ghosts.clear()
	series_pbs=0
	series_save_failed=false
	recording=null
	ghost=null
	rival_id=""
	rival_label=""
	wave=int(cp.wave); kind=cp.kind; rail=int(cp.rail); seed_value=int(cp.seed); run_id=cp.run_id
	health=float(cp.health); score=int(cp.score); last_portal=int(cp.get("last_portal",-5)); pending=0; pulse_cooldown=float(cp.get("pulse_cooldown",0))
	entry_x=float(cp.get("entry_x",192))
