class_name Rules
extends RefCounted
const DATA: Dictionary = preload("res://resources/balance.json").data
const RAILS: Array[String] = ["BOTTOM", "LEFT", "TOP", "RIGHT"]
const ENEMY_NAMES: Array[String] = ["Fault","Shunt","Splice","Sentinel","Guardian","Splitter","Fragment","Lancer","Swarm Mother","Prism Warden","Scrap Colossus","Chaos Engine"]
const PRACTICE_BOSSES: Dictionary = {8:{"name":"Swarm Mother","wave":10},9:{"name":"Prism Warden","wave":20},10:{"name":"Scrap Colossus","wave":30},11:{"name":"Chaos Engine","wave":100}}
const RUSH_ORDER: Array[int] = [8,9,10,11]
const PRACTICE_WAVES: Array[int] = [10,20,30,50,100]
static func boss_after(wave: int) -> String:
	if wave <= 0: return "none"
	if wave % 100 == 0: return "super"
	if wave % 10 == 0: return "regular"
	return "none"
static func regular_boss(wave: int, seed_value: int) -> int:
	if wave<=10: return 8
	if wave==20: return 9
	if wave==30: return 10
	# Exclude the hundredth-wave super slots from the three-boss bag index.
	var slot: int=wave/10-4-wave/100
	var cycle: int=slot/3
	var bag: Array[int]=boss_bag(cycle,seed_value)
	var previous: int=10 if cycle==0 else boss_bag(cycle-1,seed_value)[2]
	# Swapping only the first two keeps the last item independently derivable.
	if bag[0]==previous:
		var swap: int=bag[0]; bag[0]=bag[1]; bag[1]=swap
	return bag[slot%3]
static func boss_bag(cycle: int, seed_value: int) -> Array[int]:
	var bag: Array[int]=[8,9,10]
	var rng := RandomNumberGenerator.new(); rng.seed=seed_value+cycle*131071+4099
	for i: int in range(2,0,-1):
		var j: int=rng.randi_range(0,i)
		var swap: int=bag[i]; bag[i]=bag[j]; bag[j]=swap
	return bag
static func angle(rail: int) -> float:
	return rail * PI / 2.0
static func to_screen(p: Vector2, rail: int) -> Vector2:
	return Vector2(192,192) + (p - Vector2(192,192)).rotated(angle(rail))
static func to_world(p: Vector2, rail: int) -> Vector2:
	return Vector2(192,192) + (p - Vector2(192,192)).rotated(-angle(rail))
static func axis(screen_input: Vector2, rail: int) -> float:
	return signf(screen_input.rotated(-angle(rail)).x) if absf(screen_input.rotated(-angle(rail)).x) > 0.01 else 0.0
static func progress(levels: Array) -> int:
	var cap: int=int(DATA.era_track_cap)
	return mini(int(levels[0]),cap) + mini(int(levels[1]),cap) + mini(int(levels[2]),cap)
static func era(levels: Array, completed_boss_wave: int = 0) -> int:
	var result: int = 0
	for i: int in range(DATA.era_thresholds.size()):
		if progress(levels) >= int(DATA.era_thresholds[i]) and completed_boss_wave >= int(DATA.era_wave_thresholds[i]): result = i
	return result
static func era_requirement(index: int) -> String:
	return "%d upgrades + wave %d boss"%[int(DATA.era_thresholds[index]),int(DATA.era_wave_thresholds[index])]
static func cost(level: int) -> int:
	return roundi(25.0 * pow(level + 1.0,1.35))
static func max_health(levels: Array) -> float:
	return float(DATA.base_health) + float(DATA.hull_health) * int(levels[0])
static func damage(levels: Array) -> float:
	return float(DATA.shot_damage) * (1.0 + float(DATA.weapon_gain) * int(levels[1]))
static func volley_shots(levels: Array) -> int:
	return 3 if int(levels[1])>=6 else 2 if int(levels[1])>=3 else 1
static func pulse(levels: Array) -> float:
	return float(DATA.pulse_damage) * (1.0 + float(DATA.core_gain) * int(levels[2]))
static func cooldown(levels: Array) -> float:
	return maxf(float(DATA.min_cooldown),float(DATA.pulse_cooldown) - 0.5 * int(levels[2]))
static func plan(wave: int, seed_value: int) -> Array[Dictionary]:
	if wave>10: return WaveDirector.plan(wave,seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + wave * 7919
	var out: Array[Dictionary] = []
	var template: Array = DATA.waves[(wave-1)%10]
	for i: int in range(template.size()):
		out.append({"kind":int(template[i]),"x":48.0 + float(i%6)*56.0 + rng.randf_range(-8,8),"delay":i*0.48})
	return out
