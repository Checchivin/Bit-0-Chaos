class_name ChaosEngine
extends RefCounted

const DATA: Dictionary=preload("res://resources/balance.json").data.chaos_engine
const PHASES: Array[String]=["FORMATIONS","BEAM ARRAY","OVERDRIVE"]

static func initialize(boss: Actor, seed_value: int, wave: int) -> void:
	boss.boss_rng.seed=seed_value+wave*262147+65537
	boss.motion_rng.seed=seed_value+wave*65519+12289
	boss.position=Vector2(192,72); boss.engine_stage=1
	boss.move_target=boss.motion_rng.randf_range(112,272)
	prepare_attack(boss,wave)

# Health thresholds never restore HP or award partial rewards. The arena clears
# outgoing projectiles atomically with this change, before another combat tick.
static func sync_stage(boss: Actor) -> bool:
	var stage: int=3 if boss.hp<=boss.max_hp/3 else 2 if boss.hp<=boss.max_hp*2/3 else 1
	if stage<=boss.engine_stage: return false
	boss.engine_stage=stage; boss.attack.clear()
	boss.boss_phase="transition"; boss.boss_timer=float(DATA.transition)
	return true

static func prepare_attack(boss: Actor, wave: int) -> void:
	BossPressure.prepare(boss,wave)
	boss.attack.clear()
	boss.engine_mode="formation" if boss.engine_stage==1 else "gate" if boss.engine_stage==2 else ["formation","gate","lances"][boss.boss_rng.randi_range(0,2)]
	if boss.engine_mode=="formation":
		# Parallel rays form a moving formation; their common drift leaves the
		# marked 112-pixel gap intact all the way to the player rail.
		var gap: float=boss.boss_rng.randf_range(88,296)
		var drift: float=boss.boss_rng.randf_range(-18,18)
		var count: int=int(DATA.final_shots) if boss.engine_stage==3 else int(DATA.formation_shots)
		var speed: float=((190.0 if boss.engine_stage==3 else 150.0)+minf(40,wave*0.1))*boss.attack_speed
		for i: int in range(count):
			var x: float=24+i*336.0/(count-1)
			if absf(x-gap)<float(DATA.gap_width)/2: continue
			var target := Vector2(x,352)
			var origin := Vector2(x-drift,112)
			boss.attack.append({"pos":origin,"target":target,"vel":(target-origin)/(240.0/speed),"life":3.0})
	elif boss.engine_mode=="gate":
		var x: float=boss.boss_rng.randf_range(76,308)
		var target: float=clampf(x+(80 if x<192 else -80),76,308)
		boss.attack.append({"x":x,"target_x":target})
	else:
		var offset: float=boss.boss_rng.randf_range(-24,24)
		var drift: float=boss.boss_rng.randf_range(maxf(-32,32-(80+offset)),minf(32,352-(304+offset)))
		for x: float in [80.0,192.0,304.0]: boss.attack.append({"x":x+offset,"target_x":x+offset+drift})
	boss.boss_phase="warning"
	boss.boss_timer=float(DATA.final_warning) if boss.engine_stage==3 else float(DATA.warning)

static func interrupt(boss: Actor) -> void:
	if boss.boss_phase not in ["warning","firing"]: return
	boss.attack.clear(); boss.boss_phase="recovery"; boss.boss_timer=float(DATA.pulse_stagger)

static func tick(boss: Actor, delta: float, wave: int, player_before: float, player_after: float) -> Dictionary:
	var event: Dictionary={"salvo":false,"hit":false}
	if boss.boss_phase=="firing":
		var before: Array[Dictionary]=boss.attack.duplicate(true)
		var speed: float=(float(DATA.gap_speed) if boss.engine_mode=="gate" else float(DATA.lance_speed))*boss.attack_speed
		for beam: Dictionary in boss.attack: beam.x=move_toward(float(beam.x),float(beam.target_x),speed*minf(delta,maxf(0,boss.boss_timer)))
		# Beam geometry deliberately matches the proven Warden primitives.
		event.hit=PrismWarden.contact(boss.engine_mode,before,boss.attack,player_before,player_after,float(DATA.gap_width),float(DATA.beam_width))
	boss.boss_timer-=delta
	if boss.boss_timer<=0:
		match boss.boss_phase:
			"warning":
				if boss.engine_mode=="formation":
					event.salvo=true; boss.boss_phase="recovery"
					# Keep the exact launch plan until Arena copies it this tick.
					boss.boss_timer=BossPressure.recovery(boss,float(DATA.final_recovery) if boss.engine_stage==3 else float(DATA.recovery))
				else:
					boss.boss_phase="firing"
					boss.boss_timer=float(DATA.final_beam_duration) if boss.engine_stage==3 else float(DATA.beam_duration)
			"firing":
				boss.attack.clear(); boss.boss_phase="recovery"
				boss.boss_timer=BossPressure.recovery(boss,float(DATA.final_recovery) if boss.engine_stage==3 else float(DATA.recovery))
			"recovery", "transition": prepare_attack(boss,wave)
	return event

static func bands(boss: Actor) -> Array[Vector2]:
	var result: Array[Vector2]=[]
	if boss.engine_mode=="formation" or boss.attack.is_empty(): return result
	if boss.engine_mode=="gate":
		var x: float=float(boss.attack[0].x); var half: float=float(DATA.gap_width)/2
		result.append(Vector2(12,x-half)); result.append(Vector2(x+half,372))
	else:
		for beam: Dictionary in boss.attack:
			result.append(Vector2(float(beam.x)-float(DATA.beam_width)/2,float(beam.x)+float(DATA.beam_width)/2))
	return result

static func action_status(boss: Actor) -> String:
	return "PHASE SHIFT" if boss.boss_phase=="transition" else "RECOVERING · FIRE AT CORE" if boss.boss_phase=="recovery" else "FORMATION VOLLEY" if boss.engine_mode=="formation" else "BEAMS CHARGING" if boss.boss_phase=="warning" else "FOLLOW CLEAR SPACE"

static func status(boss: Actor) -> String:
	return "PHASE %d: %s"%[boss.engine_stage,PHASES[boss.engine_stage-1]]
