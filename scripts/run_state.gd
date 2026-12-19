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
func encounter_id() -> String:
	return run_id+":"+str(wave)+":"+kind
func checkpoint() -> Dictionary:
	return {"wave":wave,"kind":kind,"rail":rail,"entry_x":entry_x,"seed":seed_value,"run_id":run_id,"health":health,"score":score,"pulse_cooldown":pulse_cooldown,"last_portal":last_portal}
func restore(cp: Dictionary) -> void:
	practice=false
	wave=int(cp.wave); kind=cp.kind; rail=int(cp.rail); seed_value=int(cp.seed); run_id=cp.run_id
	health=float(cp.health); score=int(cp.score); last_portal=int(cp.get("last_portal",-5)); pending=0; pulse_cooldown=float(cp.get("pulse_cooldown",0))
	entry_x=float(cp.get("entry_x",192))
