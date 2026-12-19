class_name WaveDirector
extends RefCounted
const DATA: Dictionary = preload("res://resources/balance.json").data
# A seed-specific entrance bag cycles without adjacent repeats. Everything is
# derived from seed + wave, so a saved boundary needs no mutable RNG history.
static func entrance(wave: int, seed_value: int) -> String:
	var bag: Array = DATA.director.paths.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	for i: int in range(bag.size()-1,0,-1):
		var j: int=rng.randi_range(0,i)
		var swap: Variant=bag[i]; bag[i]=bag[j]; bag[j]=swap
	return str(bag[(wave-11)%bag.size()])
static func budget(wave: int) -> int:
	return mini(int(DATA.director.threat_cap),6+floori(1.3*(wave-1)))
static func plan(wave: int, seed_value: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value+wave*7919
	var data: Dictionary=DATA.director
	var pattern: String=entrance(wave,seed_value)
	var gap: float=[100.0,192.0,284.0][rng.randi_range(0,2)]
	var remaining: int=budget(wave)
	var guardians: int=0
	var splitters: int=0
	var lancers: int=0
	var result: Array[Dictionary]=[]
	while remaining>0 and result.size()<int(data.spawn_cap):
		var kinds: Array[int]=[0]
		if remaining>=2: kinds.append(1)
		if remaining>=3: kinds.append(2)
		if wave>=int(data.guardian_wave) and guardians<int(DATA.guardian.max_per_wave) and remaining>=4: kinds.append(4)
		if wave>=int(data.splitter_wave) and splitters<int(DATA.splitter.max_per_wave) and remaining>=4: kinds.append(5)
		if wave>=int(data.lancer_wave) and lancers<int(DATA.lancer.max_per_wave) and remaining>=int(data.threat_costs[7]): kinds.append(7)
		var kind: int=kinds[rng.randi_range(0,kinds.size()-1)]
		if result.is_empty() and wave==int(data.guardian_wave): kind=4
		if result.is_empty() and wave==int(data.splitter_wave): kind=5
		if result.is_empty() and wave==int(data.lancer_wave): kind=7
		# Give each Guardian ordinary escorts before considering another protector.
		if not result.is_empty() and int(result[-1].kind)==4: kind=0
		var index: int=result.size()
		var x: float=48.0+float(index%6)*56.0+rng.randf_range(-8,8)
		if absf(x-gap)<float(data.safe_gap_width)/2.0+12:
			x=gap+(1 if x>=gap else -1)*(float(data.safe_gap_width)/2.0+16)
		x=clampf(x,32,352)
		var group: int=index/int(data.group_size)
		var slot: int=index%int(data.group_size)
		result.append({"kind":kind,"x":x,"delay":group*float(data.group_interval)+slot*float(data.spawn_interval),"path":pattern,"slot":slot,"gap":gap})
		remaining-=int(data.threat_costs[kind])
		if kind==4: guardians+=1
		if kind==5: splitters+=1
		if kind==7: lancers+=1
	return result
static func position_at(spec: Dictionary, age: float, speed: float) -> Vector2:
	var origin: float=float(spec.x)
	var x: float=origin
	var slot: int=int(spec.get("slot",0))
	var phase: float=float(spec.get("phase",0))
	var y: float=float(spec.get("y",-20))+age*speed
	match str(spec.get("path","columns")):
		"v":
			x=origin+(slot-1.5)*minf(20,age*7)
			y+=absf(slot-1.5)*18*minf(1,age)
		"sine": x=origin+24*sin(age*2+phase)
		"side_sweep": x=lerpf(32.0 if origin<192 else 352.0,origin,minf(1,age/2))
		"spiral":
			x=origin+24*sin(age*2.5+slot+phase)
			y+=12*(cos(age*2.5+slot+phase)-cos(float(slot)+phase))
		"pincer": x=origin+(1 if origin<192 else -1)*minf(28,age*9)
	# Keep a shared open firing lane. All current hostile shots travel vertically;
	# every entrance and behavior uses this constraint in canonical coordinates.
	return Vector2(constrain_x(x,spec),y)
static func constrain_x(x: float, spec: Dictionary) -> float:
	x=clampf(x,32,352)
	if spec.has("gap"):
		var clearance: float=float(DATA.director.safe_gap_width)/2+12
		x=minf(x,float(spec.gap)-clearance) if float(spec.x)<float(spec.gap) else maxf(x,float(spec.gap)+clearance)
	return x

static func return_x(previous: float, spec: Dictionary, rng: RandomNumberGenerator) -> float:
	# Sample the remaining entrance intervals directly: no rejection loop, no
	# clamped pileup at a gap edge, and returns can switch sides of the gap.
	var intervals: Array[Vector2]=[Vector2(48,336)]
	var shift: float=float(DATA.enemy_return_min_shift)
	var excluded: Array[Vector2]=[Vector2(previous-shift,previous+shift)]
	if spec.has("gap"):
		var radius: float=float(DATA.director.safe_gap_width)/2+12
		excluded.append(Vector2(float(spec.gap)-radius,float(spec.gap)+radius))
	for cut: Vector2 in excluded:
		var remaining: Array[Vector2]=[]
		for interval: Vector2 in intervals:
			if cut.x>interval.x: remaining.append(Vector2(interval.x,minf(cut.x,interval.y)))
			if cut.y<interval.y: remaining.append(Vector2(maxf(cut.y,interval.x),interval.y))
		intervals=remaining
	var length: float=0
	for interval: Vector2 in intervals: length+=interval.y-interval.x
	var draw: float=rng.randf_range(0,length)
	for interval: Vector2 in intervals:
		if draw<=interval.y-interval.x: return interval.x+draw
		draw-=interval.y-interval.x
	return intervals[-1].y
