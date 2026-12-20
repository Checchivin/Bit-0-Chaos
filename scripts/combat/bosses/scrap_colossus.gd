class_name ScrapColossus
extends RefCounted

const DATA: Dictionary=preload("res://resources/balance.json").data.scrap_colossus
const OFFSETS: Array[Vector2]=[Vector2(-30,14),Vector2(30,14),Vector2(0,4)]

static func initialize(boss: Actor, seed_value: int, wave: int) -> void:
	boss.boss_rng.seed=seed_value+wave*1048573+32749
	boss.motion_rng.seed=seed_value+wave*65519+8191
	boss.position=Vector2(192,72); boss.move_target=boss.motion_rng.randf_range(112,272)
	var weapon_hp: float=boss.max_hp*float(DATA.weapon_fraction)
	boss.parts=[{"name":"CANNON","hp":weapon_hp,"max_hp":weapon_hp},{"name":"LANCE","hp":weapon_hp,"max_hp":weapon_hp},{"name":"CORE","hp":boss.max_hp-2*weapon_hp,"max_hp":boss.max_hp-2*weapon_hp}]
	prepare_attack(boss,wave)

static func weapons(boss: Actor) -> Array[int]:
	var result: Array[int]=[]
	for part: int in range(2):
		if float(boss.parts[part].hp)>0: result.append(part)
	return result

static func pulse_targets(boss: Actor) -> Array[int]:
	var result: Array[int]=weapons(boss)
	if result.is_empty(): result.append(2)
	return result

static func position_of(boss: Actor, part: int) -> Vector2:
	return boss.position+OFFSETS[part]

static func hitbox(boss: Actor, part: int) -> Rect2:
	var dimensions := Vector2(22,32) if part<2 else Vector2(26,36)
	return Rect2(position_of(boss,part)-dimensions/2,dimensions)

static func segment_entry(from: Vector2, to: Vector2, rect: Rect2) -> float:
	var first: float=0; var last: float=1; var direction: Vector2=to-from
	for axis: int in range(2):
		if absf(direction[axis])<0.000001:
			if from[axis]<rect.position[axis] or from[axis]>rect.end[axis]: return INF
		else:
			var a: float=(rect.position[axis]-from[axis])/direction[axis]
			var b: float=(rect.end[axis]-from[axis])/direction[axis]
			first=maxf(first,minf(a,b)); last=minf(last,maxf(a,b))
			if first>last: return INF
	return first

static func hit_part(boss: Actor, from: Vector2, to: Vector2) -> int:
	var selected: int=-1; var nearest: float=INF
	for part: int in range(3):
		if float(boss.parts[part].hp)<=0: continue
		var entry: float=segment_entry(from,to,hitbox(boss,part))
		if entry<nearest: nearest=entry; selected=part
	return selected

# Return true only when this hit destroys a weapon. Core armor cannot be bypassed.
static func damage_part(boss: Actor, damage: float, part: int) -> bool:
	if part<0: part=2
	if part not in range(3) or float(boss.parts[part].hp)<=0: return false
	if part==2 and not weapons(boss).is_empty(): return false
	boss.parts[part].hp=maxf(0,float(boss.parts[part].hp)-maxf(0,damage))
	boss.hp=0
	for section: Dictionary in boss.parts: boss.hp+=float(section.hp)
	var destroyed: bool=part<2 and float(boss.parts[part].hp)==0
	if destroyed and (boss.colossus_mode==part or weapons(boss).is_empty()):
		boss.attack.clear(); boss.boss_phase="recovery"; boss.boss_timer=float(DATA.break_stagger)
	return destroyed

static func prepare_attack(boss: Actor, wave: int) -> void:
	BossPressure.prepare(boss,wave)
	var live: Array[int]=weapons(boss)
	boss.colossus_mode=2 if live.is_empty() else live[boss.boss_rng.randi_range(0,live.size()-1)]
	boss.attack.clear()
	if boss.colossus_mode==1:
		var x: float=boss.boss_rng.randf_range(40,344)
		var travel: float=float(DATA.beam_speed)*float(DATA.beam_duration)
		var target: float=boss.boss_rng.randf_range(maxf(40,x-travel),minf(344,x+travel))
		boss.attack.append({"x":x,"target_x":target})
	else:
		var pool: Array[float]=[]
		for x: float in [32.0,84.0,136.0,188.0,240.0,292.0,344.0]: pool.append(x+boss.boss_rng.randf_range(-6,6))
		for i: int in range(pool.size()-1,0,-1):
			var j: int=boss.boss_rng.randi_range(0,i)
			var swap: float=pool[i]; pool[i]=pool[j]; pool[j]=swap
		var count: int=int(DATA.core_shots) if boss.colossus_mode==2 else int(DATA.cannon_shots)
		for i: int in range(count):
			var origin: Vector2=position_of(boss,boss.colossus_mode)+Vector2(boss.boss_rng.randf_range(-6,6),14)
			var target := Vector2(pool[i],352)
			var speed: float=((155.0 if boss.colossus_mode==2 else 115.0)+minf(60,wave))*boss.attack_speed
			boss.attack.append({"pos":origin,"target":target,"vel":(target-origin)/((352-origin.y)/speed),"life":5.0})
	boss.boss_phase="warning"
	boss.boss_timer=float(DATA.core_warning) if boss.colossus_mode==2 else float(DATA.warning)

static func tick(boss: Actor, delta: float, wave: int, player_before: float, player_after: float) -> Dictionary:
	var event: Dictionary={"salvo":false,"hit":false}
	if boss.boss_phase=="firing":
		var beam: Dictionary=boss.attack[0]; var old_x: float=float(beam.x)
		beam.x=move_toward(old_x,float(beam.target_x),float(DATA.beam_speed)*boss.attack_speed*minf(delta,maxf(0,boss.boss_timer)))
		var a: float=player_before-old_x; var b: float=player_after-float(beam.x)
		var radius: float=float(DATA.beam_width)/2+9
		event.hit=minf(a,b)<=radius and maxf(a,b)>=-radius
	boss.boss_timer-=delta
	if boss.boss_timer<=0:
		match boss.boss_phase:
			"warning":
				if boss.colossus_mode==1:
					boss.boss_phase="firing"; boss.boss_timer=float(DATA.beam_duration)
				else:
					event.salvo=true; boss.boss_phase="recovery"
					boss.boss_timer=BossPressure.recovery(boss,float(DATA.core_recovery) if boss.colossus_mode==2 else float(DATA.recovery))
			"firing":
				boss.attack.clear(); boss.boss_phase="recovery"; boss.boss_timer=BossPressure.recovery(boss,float(DATA.recovery))
			"recovery": prepare_attack(boss,wave)
	return event

static func status(boss: Actor) -> String:
	if weapons(boss).is_empty(): return "CORE EXPOSED"
	return "LANCE FIRING" if boss.boss_phase=="firing" else "BREAK WEAPONS"
