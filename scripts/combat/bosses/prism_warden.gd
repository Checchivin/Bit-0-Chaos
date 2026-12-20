class_name PrismWarden
extends RefCounted

const DATA: Dictionary=preload("res://resources/balance.json").data.prism_warden

static func initialize(boss: Actor, seed_value: int, wave: int) -> void:
	boss.boss_wave=wave
	boss.boss_rng.seed=seed_value+wave*524287+16381
	boss.motion_rng.seed=seed_value+wave*65521+257
	boss.position=Vector2(192,72); boss.move_target=boss.motion_rng.randf_range(100,284)
	prepare_attack(boss)

static func prepare_attack(boss: Actor) -> void:
	BossPressure.prepare(boss,boss.boss_wave)
	boss.attack.clear()
	boss.prism_mode="gate" if boss.boss_rng.randi_range(0,1)==0 else "lances"
	if boss.prism_mode=="gate":
		var start: float=boss.boss_rng.randf_range(76,308)
		var travel: float=float(DATA.gap_speed)*float(DATA.fire_duration)
		var goal: float=boss.boss_rng.randf_range(maxf(76,start-travel),minf(308,start+travel))
		if absf(goal-start)<40: goal=clampf(start+(60 if start<192 else -60),76,308)
		boss.attack.append({"x":start,"target_x":goal,"from":start})
	else:
		var pool: Array[float]=[]
		for x: float in [64.0,128.0,192.0,256.0,320.0]: pool.append(x+boss.boss_rng.randf_range(-6,6))
		for i: int in range(pool.size()-1,0,-1):
			var j: int=boss.boss_rng.randi_range(0,i)
			var swap: float=pool[i]; pool[i]=pool[j]; pool[j]=swap
		pool.resize(3); pool.sort()
		var lower: float=maxf(-72,32-pool[0]); var upper: float=minf(72,352-pool[-1])
		var offset: float=boss.boss_rng.randf_range(lower,upper)
		if absf(offset)<16: offset=clampf(20 if offset>=0 else -20,lower,upper)
		for x: float in pool: boss.attack.append({"x":x,"target_x":x+offset,"from":x})
	boss.boss_phase="warning"; boss.boss_timer=float(DATA.warning)

# Test relative swept motion, so neither player movement nor a moving beam can tunnel.
static func contact(mode: String, before: Array[Dictionary], after: Array[Dictionary], player_before: float, player_after: float, gap_width: float = float(DATA.gap_width), beam_width: float = float(DATA.beam_width)) -> bool:
	if mode=="gate":
		var radius: float=gap_width/2-9
		return absf(player_before-float(before[0].x))>=radius or absf(player_after-float(after[0].x))>=radius
	var radius: float=beam_width/2+9
	for i: int in range(before.size()):
		var from: float=player_before-float(before[i].x); var to: float=player_after-float(after[i].x)
		if minf(from,to)<=radius and maxf(from,to)>=-radius: return true
	return false

static func step(boss: Actor, delta: float, player_before: float, player_after: float) -> bool:
	var hit: bool=false
	if boss.boss_phase=="firing":
		var before: Array[Dictionary]=boss.attack.duplicate(true)
		var active_delta: float=minf(delta,maxf(0,boss.boss_timer))
		var speed: float=(float(DATA.gap_speed) if boss.prism_mode=="gate" else float(DATA.lance_speed))*boss.attack_speed
		for beam: Dictionary in boss.attack: beam.x=move_toward(float(beam.x),float(beam.target_x),speed*active_delta)
		hit=contact(boss.prism_mode,before,boss.attack,player_before,player_after)
	boss.boss_timer-=delta
	if boss.boss_timer<=0:
		match boss.boss_phase:
			"warning": boss.boss_phase="firing"; boss.boss_timer=maxf(float(BossPressure.DATA.min_beam_duration),float(DATA.fire_duration)*boss.attack_interval)
			"firing": expose(boss,float(DATA.open_duration))
			"open": prepare_attack(boss)
	return hit

static func expose(boss: Actor, duration: float) -> void:
	boss.boss_phase="open"; boss.boss_timer=duration; boss.attack.clear()

static func bands(boss: Actor) -> Array[Vector2]:
	var result: Array[Vector2]=[]
	if boss.attack.is_empty(): return result
	if boss.prism_mode=="gate":
		var center: float=float(boss.attack[0].x); var half: float=float(DATA.gap_width)/2
		result.append(Vector2(12,center-half)); result.append(Vector2(center+half,372))
	else:
		for beam: Dictionary in boss.attack:
			result.append(Vector2(float(beam.x)-float(DATA.beam_width)/2,float(beam.x)+float(DATA.beam_width)/2))
	return result

static func status(boss: Actor) -> String:
	if boss.boss_phase=="open": return "CORE EXPOSED"
	if boss.boss_phase=="warning": return "BEAMS CHARGING"
	return "FOLLOW THE GAP" if boss.prism_mode=="gate" else "MOVING BEAMS"
