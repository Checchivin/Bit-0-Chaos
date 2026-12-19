class_name SwarmMother
extends RefCounted

const DATA: Dictionary = preload("res://resources/balance.json").data.swarm_mother
const PATHS: Array[String]=["columns","v","sine","side_sweep","spiral","pincer"]

static func initialize(boss: Actor, seed_value: int, wave: int) -> void:
	boss.boss_rng.seed=seed_value+wave*65537+8191
	boss.motion_rng.seed=seed_value+wave*32771+127
	boss.move_target=boss.motion_rng.randf_range(100,284)
	boss.position=Vector2(192,70)
	boss.boss_phase="summon"; boss.boss_timer=float(DATA.summon_warning)

static func prepare_attack(boss: Actor, wave: int) -> void:
	BossPressure.prepare(boss,wave)
	# Every burst gets new endpoints and origins. These exact rays fire after
	# the warning; aim is locked while the player reacts.
	var pool: Array[float]=[]
	for x: float in [32.0,88.0,144.0,200.0,256.0,312.0,360.0]:
		pool.append(clampf(x+boss.boss_rng.randf_range(-8,8),24,360))
	for i: int in range(pool.size()-1,0,-1):
		var j: int=boss.boss_rng.randi_range(0,i)
		var swap: float=pool[i]; pool[i]=pool[j]; pool[j]=swap
	boss.attack.clear()
	for i: int in range(int(DATA.shots_per_burst)):
		var origin: Vector2=boss.position+Vector2(boss.boss_rng.randf_range(-32,32),34)
		var target := Vector2(pool[i],352)
		var travel_time: float=(352-origin.y)/((110+minf(60,wave))*boss.attack_speed)
		boss.attack.append({"pos":origin,"target":target,"vel":(target-origin)/travel_time,"life":5.0})
	boss.boss_phase="warning"; boss.boss_timer=float(DATA.volley_warning)

static func escort_spec(boss: Actor) -> Dictionary:
	var paths: Array[String]=PATHS.duplicate()
	paths.erase(boss.last_escort_path)
	var path: String=paths[boss.boss_rng.randi_range(0,paths.size()-1)]
	boss.last_escort_path=path
	return {"kind":0,"x":boss.boss_rng.randf_range(40,344),"y":boss.boss_rng.randf_range(112,140),"path":path,"slot":boss.boss_rng.randi_range(0,3),"phase":boss.boss_rng.randf_range(0,TAU),"escort_owner":boss.get_instance_id(),"motion_seed":boss.boss_rng.randi()}

static func reroute_escort(enemy: Actor) -> void:
	var paths: Array[String]=PATHS.duplicate()
	paths.erase(str(enemy.spec.path))
	enemy.spec.path=paths[enemy.motion_rng.randi_range(0,paths.size()-1)]
	enemy.spec.x=enemy.motion_rng.randf_range(40,344); enemy.origin_x=enemy.spec.x
	enemy.spec.phase=enemy.motion_rng.randf_range(0,TAU); enemy.spec.slot=enemy.motion_rng.randi_range(0,3)

# Arena owns caps, collisions, damage and rewards. Each burst is warned separately.
static func tick(boss: Actor, delta: float, wave: int) -> String:
	boss.boss_timer-=delta
	if boss.boss_timer>0: return ""
	match boss.boss_phase:
		"summon":
			boss.bursts=0; prepare_attack(boss,wave)
			return "summon"
		"warning":
			boss.boss_phase="volley"; boss.boss_timer=BossPressure.recovery(boss,float(DATA.volley_interval)); boss.bursts+=1
			return "volley"
		"volley":
			if boss.bursts<int(DATA.bursts_per_cycle): prepare_attack(boss,wave)
			else:
				boss.boss_phase="open"; boss.boss_timer=float(DATA.open_duration)
		"open":
			boss.boss_phase="summon"; boss.boss_timer=float(DATA.summon_warning)
	return ""

static func status(boss: Actor) -> String:
	match boss.boss_phase:
		"summon": return "ARMOR RECHARGING" if boss.summoned>=int(DATA.total_escorts) else "LAUNCHING ESCORTS"
		"warning": return "VOLLEY INCOMING"
		"volley": return "ARMOR CLOSED"
		"open": return "CORE OPEN"
	return ""
