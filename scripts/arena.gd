class_name Arena
extends Node2D
signal cleared
signal died
signal cue(name_value: String)
signal lesson(key: String)
var lost_pending: int = 0
const ENEMY: PackedScene = preload("res://scenes/enemy.tscn")
var profile: Profile
var run: RunState
var reports: PlaytestReport
var active: bool = false
var player_x: float = 192
var fire_timer: float = 0
var pulse_timer: float = 0
var invulnerable: float = 1
var elapsed: float = 0
var spawn_index: int = 0
var spawn_serial: int = 0
var plan: Array[Dictionary] = []
var enemies: Array[Actor] = []
var reinforcements: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var hostile: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var era: int = 0
var movement_armed: bool = true
var fire_armed: bool = false
var high_water: Vector3i = Vector3i.ZERO
var player: AnimatedSprite2D
var weapon: AnimatedSprite2D
var engine: AnimatedSprite2D
func _ready() -> void:
	for family: String in ["player","weapon","engine"]:
		var layer := AnimatedSprite2D.new(); layer.sprite_frames=Visuals.frames(0,family); layer.play("idle"); add_child(layer)
		if family=="player": player=layer
		elif family=="weapon": weapon=layer
		else: engine=layer
func apply_art() -> void:
	era=profile.display_era()
	player.sprite_frames=Visuals.component(era,"player",int(profile.levels[0])); player.play("idle")
	weapon.sprite_frames=Visuals.component(era,"weapon",int(profile.levels[1])); weapon.play("idle")
	engine.sprite_frames=Visuals.component(era,"engine",int(profile.levels[2])); engine.play("idle")
	engine.z_index=0; player.z_index=1; weapon.z_index=2
	weapon.scale=Vector2.ONE; player.scale=Vector2.ONE; engine.scale=Vector2.ONE
	for enemy: Actor in enemies: enemy.apply_art(era)
func clear_transients() -> void:
	for enemy: Actor in enemies: enemy.queue_free()
	enemies.clear(); reinforcements.clear(); shots.clear(); hostile.clear(); effects.clear()
func begin(keep_pulse: bool = false) -> void:
	var pulse: Dictionary={}
	if keep_pulse:
		for effect: Dictionary in effects:
			if effect.get("pulse",false): pulse=effect
	clear_transients(); apply_art(); lost_pending=0; elapsed=0; spawn_index=0; spawn_serial=0; fire_timer=0; invulnerable=1; run.pending=0
	if not pulse.is_empty(): effects.append(pulse)
	if run.kind=="normal": plan=Rules.plan(run.wave,run.seed_value)
	else:
		var boss_kind: int=run.practice_boss if run.practice else Rules.regular_boss(run.wave,run.seed_value) if run.kind=="regular" else 11
		plan.clear(); plan.append({"kind":boss_kind,"x":192.0,"delay":0.0})
	if reports!=null: reports.start(run,profile,-1 if run.kind=="normal" else int(plan[0].kind))
	active=true; fire_armed=false
func hit_player(amount: float, source: String = "Unknown") -> void:
	if invulnerable>0 or not active: return
	var lost: float=minf(run.health,amount)
	run.health=maxf(0,run.health-amount); invulnerable=float(Rules.DATA.invulnerability); cue.emit("hit")
	if reports!=null: reports.damage(lost,source,run.health)
	if run.health<=0:
		active=false; lost_pending=run.pending; run.pending=0; died.emit()
func spawn(spec: Dictionary) -> void:
	var enemy: Actor = ENEMY.instantiate(); enemy.setup(int(spec.kind),era)
	enemy.spec=spec.duplicate(true)
	spawn_serial+=1
	enemy.motion_rng.seed=run.seed_value+run.wave*65537+spawn_serial*8191+17
	if spec.has("motion_seed"): enemy.motion_rng.seed=int(spec.motion_seed)
	enemy.position=Vector2(spec.x,float(spec.get("y",-20))); enemy.origin_x=spec.x
	enemy.hp=float(Rules.DATA.enemy_health[enemy.kind])*(1.0+float(Rules.DATA.enemy_health_growth)*(run.wave-1))
	if run.kind=="super" and enemy.kind==3: enemy.hp*=2.66
	enemy.max_hp=enemy.hp
	if enemy.kind==8: SwarmMother.initialize(enemy,run.seed_value,run.wave)
	if enemy.kind==9: PrismWarden.initialize(enemy,run.seed_value,run.wave)
	if enemy.kind==10: ScrapColossus.initialize(enemy,run.seed_value,run.wave)
	if enemy.kind==11: ChaosEngine.initialize(enemy,run.seed_value,run.wave)
	add_child(enemy); enemies.append(enemy)
	if enemy.kind in [4,5,7]: lesson.emit({4:"guardian",5:"splitter",7:"lancer"}[enemy.kind])
	if enemy.kind>=8: boss_audio(enemy,"")
func boss_audio(boss: Actor, previous: String, launched: bool = false) -> void:
	if launched or (boss.boss_phase!=previous and boss.boss_phase in ["volley","firing"]): cue.emit("boss_fire")
	elif boss.boss_phase!=previous:
		if boss.boss_phase in ["warning","summon"]: cue.emit("boss_warning")
		elif boss.boss_phase=="open": cue.emit("boss_open")
func damage_enemy(enemy: Actor, damage_value: float, part: int = -1) -> void:
	if enemy not in enemies: return
	var hp_before: float=enemy.hp
	if enemy.kind==8 and enemy.boss_phase!="open": return
	if enemy.kind==9 and enemy.boss_phase!="open": damage_value*=float(PrismWarden.DATA.shield_multiplier)
	if protected_by(enemy)!=null: damage_value*=float(Rules.DATA.guardian.damage_multiplier)
	if enemy.kind==10:
		if ScrapColossus.damage_part(enemy,damage_value,part):
			cue.emit("break")
			if ScrapColossus.weapons(enemy).is_empty(): cue.emit("boss_open")
			if effects.size()<int(Rules.DATA.effect_cap): effects.append({"pos":ScrapColossus.position_of(enemy,part),"life":0.4})
	else: enemy.hp-=damage_value
	if enemy.kind==11 and enemy.hp>0 and ChaosEngine.sync_stage(enemy):
		hostile.clear()
		cue.emit("phase")
		if era>=3 and effects.size()<int(Rules.DATA.effect_cap): effects.append({"pos":enemy.position,"life":0.65,"duration":0.65,"phase":true})
	if enemy.hp>0 and enemy.hp<hp_before: cue.emit("impact")
	if era>=3 and enemy.hp>0 and enemy.hp<hp_before and effects.size()<int(Rules.DATA.effect_cap):
		effects.append({"pos":enemy.position,"life":0.18,"duration":0.18,"impact":true})
	if enemy.hp<=0 and enemy in enemies:
		cue.emit("boss_down" if enemy.kind in [3,8,9,10,11] else "destroy")
		if not run.practice:
			run.pending+=roundi(int(Rules.DATA.kill_bits[enemy.kind])*(1+0.025*(run.wave-1))); run.score+=100*(enemy.kind+1)
		if effects.size()<int(Rules.DATA.effect_cap): effects.append({"pos":enemy.position,"life":0.4})
		enemies.erase(enemy)
		if enemy.kind==5: split_enemy(enemy)
		if enemy.kind==11: hostile.clear(); enemy.attack.clear()
		enemy.queue_free()
func boss_actor() -> Actor:
	for enemy: Actor in enemies:
		if enemy.kind in [3,8,9,10,11]: return enemy
	return null
func summon_escorts(boss: Actor) -> void:
	var data: Dictionary=SwarmMother.DATA
	var living: int=0
	for enemy: Actor in enemies:
		if enemy.spec.get("escort_owner",0)==boss.get_instance_id(): living+=1
	var count: int=mini(boss.boss_rng.randi_range(2,int(data.summon_batch)),int(data.total_escorts)-boss.summoned)
	count=mini(count,mini(int(data.live_escorts)-living,int(Rules.DATA.enemy_cap)-enemies.size()))
	for index: int in range(maxi(0,count)):
		spawn(SwarmMother.escort_spec(boss)); boss.summoned+=1
func update_swarm_mother(boss: Actor, delta: float) -> void:
	var previous: String=boss.boss_phase
	if boss.boss_phase in ["summon","open"]:
		if absf(boss.position.x-boss.move_target)<1: boss.move_target=boss.motion_rng.randf_range(100,284)
		boss.position.x=move_toward(boss.position.x,boss.move_target,32*delta)
	match SwarmMother.tick(boss,delta,run.wave):
		"summon": summon_escorts(boss)
		"volley":
			if hostile.size()+boss.attack.size()<=int(Rules.DATA.hostile_cap):
				for shot: Dictionary in boss.attack: add_hostile(shot,"Swarm Mother projectile")
	boss_audio(boss,previous)
func split_enemy(enemy: Actor) -> void:
	# Reserve both children even when the live cap is full. They are finite
	# descendants of this parent, and must be destroyed before the wave clears.
	for offset: float in [-16.0,16.0]:
		var child_spec: Dictionary=enemy.spec.duplicate(true)
		child_spec.kind=6; child_spec.path="columns"
		child_spec.x=WaveDirector.constrain_x(enemy.position.x+offset,enemy.spec)
		# Split near the impact unless that would create a target on the player.
		child_spec.y=enemy.position.y if enemy.position.y>=12 and enemy.position.y<=280 else -20.0
		reinforcements.append(child_spec)
func recycle_enemy(enemy: Actor) -> void:
	# Reuse the same actor and remaining HP; no rewards or extra spawn slots.
	if enemy.passes==0 and not enemy.spec.has("escort_owner"): lesson.emit("return")
	enemy.passes+=1; enemy.age=0; enemy.spec.y=-20.0
	if reports!=null: reports.count("returns")
	if enemy.spec.has("escort_owner"): SwarmMother.reroute_escort(enemy)
	else:
		enemy.spec.x=WaveDirector.return_x(enemy.origin_x,enemy.spec,enemy.motion_rng)
		enemy.origin_x=float(enemy.spec.x)
	enemy.position=Vector2(enemy.origin_x,-20); enemy.shot_timer=1.8
	if enemy.kind==7: cancel_lancer(enemy)
func targets_remaining() -> int:
	return enemies.size()+reinforcements.size()+plan.size()-spawn_index
func fire() -> void:
	var count: int = Rules.volley_shots(profile.levels)
	if shots.size()+count>int(Rules.DATA.friendly_cap): return
	if reports!=null: reports.count("volleys")
	for i: int in range(count): shots.append({"pos":Vector2(player_x+(i-(count-1)*0.5)*10,338),"damage":Rules.damage(profile.levels)/count,"life":2.0})
	cue.emit("shot")
func special() -> void:
	if pulse_timer>0: return
	if reports!=null: reports.count("pulses")
	pulse_timer=Rules.cooldown(profile.levels); hostile.clear()
	for enemy: Actor in enemies.duplicate():
		if enemy.kind==10:
			for part: int in ScrapColossus.pulse_targets(enemy): damage_enemy(enemy,Rules.pulse(profile.levels),part)
		else: damage_enemy(enemy,Rules.pulse(profile.levels))
		if enemy in enemies and enemy.kind==7: cancel_lancer(enemy)
		if enemy in enemies and enemy.kind==9 and enemy.boss_phase in ["warning","firing"]:
			PrismWarden.expose(enemy,float(PrismWarden.DATA.pulse_stagger)); cue.emit("boss_open")
		if enemy in enemies and enemy.kind==11 and enemy.boss_phase in ["warning","firing"]: ChaosEngine.interrupt(enemy)
	# Always reserve one visual for a successful pulse, even at the cosmetic cap.
	if effects.size()>=int(Rules.DATA.effect_cap): effects.pop_front()
	effects.append({"pos":Vector2(player_x,352),"life":CombatFX.PULSE_DURATION,"duration":CombatFX.PULSE_DURATION,"pulse":true,"tier":Visuals.detail(int(profile.levels[2])),"era":era})
	cue.emit("pulse")
func update_chaos_engine(boss: Actor, delta: float, player_before: float) -> void:
	var previous: String=boss.boss_phase
	if boss.boss_phase=="recovery":
		if absf(boss.position.x-boss.move_target)<1: boss.move_target=boss.motion_rng.randf_range(112,272)
		boss.position.x=move_toward(boss.position.x,boss.move_target,28*delta)
	var event: Dictionary=ChaosEngine.tick(boss,delta,run.wave,player_before,player_x)
	boss_audio(boss,previous,bool(event.salvo))
	if event.salvo and hostile.size()+boss.attack.size()<=int(Rules.DATA.hostile_cap):
		for shot: Dictionary in boss.attack: add_hostile(shot,"Chaos Engine projectile / phase %d"%boss.engine_stage)
	if event.hit: hit_player(float(ChaosEngine.DATA.damage)*(1+float(Rules.DATA.enemy_damage_growth)*(run.wave-1)),"Chaos Engine beam / phase %d"%boss.engine_stage)
func update_scrap_colossus(boss: Actor, delta: float, player_before: float) -> void:
	var previous: String=boss.boss_phase
	if boss.boss_phase=="recovery":
		if absf(boss.position.x-boss.move_target)<1: boss.move_target=boss.motion_rng.randf_range(112,272)
		boss.position.x=move_toward(boss.position.x,boss.move_target,28*delta)
	var event: Dictionary=ScrapColossus.tick(boss,delta,run.wave,player_before,player_x)
	boss_audio(boss,previous,bool(event.salvo))
	if event.salvo and hostile.size()+boss.attack.size()<=int(Rules.DATA.hostile_cap):
		for shot: Dictionary in boss.attack: add_hostile(shot,"Scrap Colossus projectile")
	if event.hit: hit_player(float(ScrapColossus.DATA.beam_damage)*(1+float(Rules.DATA.enemy_damage_growth)*(run.wave-1)),"Scrap Colossus beam")
func update_prism_warden(boss: Actor, delta: float, player_before: float) -> void:
	var previous: String=boss.boss_phase
	if boss.boss_phase=="open":
		if absf(boss.position.x-boss.move_target)<1: boss.move_target=boss.motion_rng.randf_range(100,284)
		boss.position.x=move_toward(boss.position.x,boss.move_target,32*delta)
	if PrismWarden.step(boss,delta,player_before,player_x):
		hit_player(float(PrismWarden.DATA.damage)*(1+float(Rules.DATA.enemy_damage_growth)*(run.wave-1)),"Prism Warden beam")
	boss_audio(boss,previous)
func add_hostile(spec: Dictionary, source: String) -> void:
	var shot: Dictionary=spec.duplicate(true); shot.source=source; hostile.append(shot)
func cancel_lancer(enemy: Actor) -> void:
	enemy.beam_phase="idle"; enemy.beam_timer=0; enemy.beam_hit=false
	enemy.shot_timer=float(Rules.DATA.lancer.cooldown)
func update_lancer(enemy: Actor, delta: float) -> void:
	var data: Dictionary=Rules.DATA.lancer
	match enemy.beam_phase:
		"idle":
			if enemy.shot_timer<=0 and enemy.position.y>=24 and enemy.position.y<=250:
				enemy.beam_phase="warning"; enemy.beam_timer=float(data.windup)
				enemy.beam_x=enemy.position.x; enemy.beam_y=enemy.position.y+18; enemy.beam_hit=false
				cue.emit("boss_warning")
		"warning":
			enemy.beam_timer-=delta
			if enemy.beam_timer<=0:
				enemy.beam_phase="firing"; enemy.beam_timer=float(data.duration)
				cue.emit("boss_fire")
		"firing":
			if not enemy.beam_hit and absf(player_x-enemy.beam_x)<float(data.width)/2+9 and enemy.beam_y<352:
				hit_player(float(data.damage)*(1+float(Rules.DATA.enemy_damage_growth)*(run.wave-1)),"Lancer beam")
				enemy.beam_hit=true
			enemy.beam_timer-=delta
			if enemy.beam_timer<=0: cancel_lancer(enemy)
func _physics_process(delta: float) -> void:
	# Cosmetic fades continue in unpaused intermissions; gameplay timers do not.
	for effect: Dictionary in effects.duplicate():
		effect.life-=delta
		if effect.life<=0: effects.erase(effect)
	player.position=Vector2(roundf(player_x),352); weapon.position=player.position; engine.position=player.position
	player.visible=invulnerable<=0 or int(invulnerable*12)%2==0
	weapon.visible=player.visible; engine.visible=player.visible
	if not active:
		queue_redraw(); return
	var previous_pulse: float=pulse_timer
	elapsed+=delta; fire_timer=maxf(0,fire_timer-delta); pulse_timer=maxf(0,pulse_timer-delta); invulnerable=maxf(0,invulnerable-delta)
	if previous_pulse>0 and pulse_timer<=0: cue.emit("pulse_ready")
	if reports!=null: reports.tick(delta)
	var player_before: float=player_x
	move_player(delta)
	if not Input.is_action_pressed("fire"): fire_armed=true
	if fire_armed and (Input.is_action_pressed("fire") or bool(profile.settings.auto_fire)) and fire_timer<=0:
		fire(); fire_timer=float(Rules.DATA.fire_interval)
	if Input.is_action_just_pressed("special"): special()
	while not reinforcements.is_empty() and enemies.size()<int(Rules.DATA.enemy_cap):
		spawn(reinforcements.pop_front())
	while spawn_index<plan.size() and float(plan[spawn_index].delay)<=elapsed and enemies.size()<int(Rules.DATA.enemy_cap):
		spawn(plan[spawn_index]); spawn_index+=1
	for enemy: Actor in enemies.duplicate():
		var holding_lane: bool=enemy.kind==7 and enemy.beam_phase!="idle"
		if not holding_lane: enemy.age+=delta
		enemy.shot_timer-=delta
		var speed: float = minf(1.8,1+float(Rules.DATA.enemy_speed_growth)*(run.wave-1))
		if enemy.kind==3:
			enemy.position=Vector2(192+110*sin(enemy.age*0.65),65)
		elif enemy.kind==8: update_swarm_mother(enemy,delta)
		elif enemy.kind==9: update_prism_warden(enemy,delta,player_before)
		elif enemy.kind==10: update_scrap_colossus(enemy,delta,player_before)
		elif enemy.kind==11: update_chaos_engine(enemy,delta,player_before)
		elif not holding_lane:
			var travel: float=float(Rules.DATA.enemy_speed[enemy.kind])*speed
			if enemy.spec.has("path"):
				var travel_age: float=enemy.age
				if enemy.kind==1 and enemy.age>2: travel_age=2+(enemy.age-2)*2.3
				enemy.position=WaveDirector.position_at(enemy.spec,travel_age,travel)
				if enemy.kind==2: enemy.position.x=WaveDirector.constrain_x(enemy.position.x+16*sin(enemy.age*2.5),enemy.spec)
			else:
				enemy.position.y+=delta*travel*(2.3 if enemy.kind==1 and enemy.age>2 else 1.0)
				if enemy.kind==2: enemy.position.x=enemy.origin_x+32*sin(enemy.age*2.5)
				if enemy.kind==1 and enemy.age>2: enemy.position.x+=sin(enemy.age*2)*45*delta
		if not active: queue_redraw(); return
		if enemy.kind==7: update_lancer(enemy,delta)
		if enemy.kind not in [7,8,9,10,11] and enemy.shot_timer<=0 and enemy.position.y>12 and enemy.position.y<290:
			var count: int = 5 if enemy.kind==3 else 1
			if hostile.size()+count<=int(Rules.DATA.hostile_cap):
				for j: int in range(count):
					var drift: float=enemy.motion_rng.randf_range(-35,35) if enemy.spec.has("escort_owner") else 0.0
					hostile.append({"pos":enemy.position+Vector2((j-(count-1)*0.5)*42,18),"vel":Vector2(drift,95+minf(80,run.wave*1.5)),"life":5.0,"source":("Swarm Mother escort" if enemy.spec.has("escort_owner") else Rules.ENEMY_NAMES[enemy.kind])+" projectile"})
			enemy.shot_timer=1.3 if enemy.kind==3 else 2.5
		if enemy.position.distance_to(Vector2(player_x,352))<22: hit_player(float(Rules.DATA.contact_damage)*(1+float(Rules.DATA.enemy_damage_growth)*(run.wave-1)),Rules.ENEMY_NAMES[enemy.kind]+" contact")
		if not active: queue_redraw(); return
		if enemy.position.y>408:
			recycle_enemy(enemy)
	# Swept segment vs circles. Damage resolves before clear; player death wins simultaneous outcomes.
	for shot: Dictionary in shots.duplicate():
		var previous: Vector2 = shot.pos; shot.pos.y-=float(Rules.DATA.shot_speed)*delta; shot.life-=delta
		for enemy: Actor in enemies.duplicate():
			if enemy.kind==10:
				var part: int=ScrapColossus.hit_part(enemy,previous,shot.pos)
				if part<0: continue
				damage_enemy(enemy,float(shot.damage),part); shot.life=0; break
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.position,previous,shot.pos)
			if closest.distance_to(enemy.position)<(38 if enemy.kind in [3,8,9,11] else 12):
				damage_enemy(enemy,float(shot.damage)); shot.life=0; break
		if shot.pos.y< -20 or shot.life<=0: shots.erase(shot)
	for shot: Dictionary in hostile.duplicate():
		var previous: Vector2 = shot.pos; shot.pos+=shot.vel*delta; shot.life-=delta
		if Geometry2D.get_closest_point_to_segment(Vector2(player_x,352),previous,shot.pos).distance_to(Vector2(player_x,352))<9:
			hit_player(float(Rules.DATA.hostile_damage)*(1+float(Rules.DATA.enemy_damage_growth)*(run.wave-1)),str(shot.get("source","Unknown projectile"))); shot.life=0
			if not active: queue_redraw(); return
		if shot.pos.y>405 or shot.life<=0: hostile.erase(shot)
	high_water=Vector3i(maxi(high_water.x,enemies.size()),maxi(high_water.y,shots.size()),maxi(high_water.z,hostile.size()))
	if active and targets_remaining()==0: active=false; cleared.emit()
	queue_redraw()
func move_player(delta: float) -> void:
	var input_value: Vector2 = InputRouter.vector()
	if not movement_armed:
		if InputRouter.movement_neutral(): movement_armed=true
		return
	player_x=clampf(player_x+Rules.axis(input_value,run.rail)*float(Rules.DATA.player_speed)*delta,20,364)
func protected_by(enemy: Actor) -> Actor:
	if enemy.kind in [3,4,8,9,10,11]: return null
	for guardian: Actor in enemies:
		if guardian.kind==4 and guardian.hp>0 and guardian.position.y>=12 and guardian.position.y<330 and guardian.position.distance_to(enemy.position)<=float(Rules.DATA.guardian.radius): return guardian
	return null
func draw_chaos_engine(boss: Actor) -> void:
	var accent: Color=Visuals.threat(era)
	# Filled core and one/two/three orbiting nodes distinguish health phases.
	draw_circle(boss.position,7,Visuals.core(era) if era>=4 and boss.boss_phase=="recovery" else accent)
	for i: int in range(boss.engine_stage):
		var angle: float=boss.age*0.6+i*TAU/boss.engine_stage
		var pos: Vector2=boss.position+Vector2.from_angle(angle)*21
		draw_circle(pos,3,accent)
	if boss.boss_phase=="transition":
		draw_arc(boss.position,46,0,TAU,48,accent,2)
		return
	if boss.boss_phase not in ["warning","firing"]: return
	if boss.engine_mode=="formation":
		for shot: Dictionary in boss.attack:
			for i: int in range(18): draw_line(shot.pos.lerp(shot.target,i/18.0),shot.pos.lerp(shot.target,(i+0.45)/18.0),accent,1)
			draw_circle(shot.target,4,accent,false,1)
		return
	var warning: bool=boss.boss_phase=="warning"
	for band: Vector2 in ChaosEngine.bands(boss):
		var tint: Color=accent; tint.a=0.1 if warning else 0.45
		draw_rect(Rect2(band.x,116,band.y-band.x,256),tint)
		for x: float in [band.x,band.y]:
			if warning:
				for y: int in range(116,372,14): draw_line(Vector2(x,y),Vector2(x,y+6),accent,1)
			else: draw_line(Vector2(x,116),Vector2(x,372),accent,2)
		if not warning:
			for x: int in range(int(band.x)+5,int(band.y),10): draw_line(Vector2(x,116),Vector2(x,372),accent,1)
	if warning:
		for beam: Dictionary in boss.attack:
			var from := Vector2(float(beam.x),356); var to := Vector2(float(beam.target_x),356)
			draw_line(from,to,accent,2)
			var direction: float=signf(to.x-from.x)
			draw_line(to,to+Vector2(-direction*6,-5),accent,2); draw_line(to,to+Vector2(-direction*6,5),accent,2)
func draw_scrap_colossus(boss: Actor) -> void:
	var accent: Color=Visuals.threat(era)
	for part: int in range(2):
		var pos: Vector2=ScrapColossus.position_of(boss,part)
		if float(boss.parts[part].hp)<=0:
			draw_line(pos-Vector2(8,4),pos+Vector2(8,6),Color("26333e"),3)
			continue
		if part==0:
			draw_rect(Rect2(pos-Vector2(10,14),Vector2(20,28)),accent,false,2)
			for side: float in [-1.0,1.0]: draw_line(pos+Vector2(side*5,4),pos+Vector2(side*5,16),accent,3)
		else:
			var points := PackedVector2Array([pos+Vector2(0,-15),pos+Vector2(10,0),pos+Vector2(0,15),pos+Vector2(-10,0),pos+Vector2(0,-15)])
			draw_polyline(points,accent,2)
			draw_line(pos+Vector2(0,-7),pos+Vector2(0,12),accent,2)
		draw_rect(Rect2(pos+Vector2(-11,19),Vector2(22*float(boss.parts[part].hp)/float(boss.parts[part].max_hp),3)),accent)
	var core: Vector2=ScrapColossus.position_of(boss,2)
	if ScrapColossus.weapons(boss).is_empty(): draw_circle(core,8,Visuals.core(era) if era>=4 else accent)
	else:
		draw_rect(Rect2(core-Vector2(8,9),Vector2(16,18)),accent,false,2)
		for offset: float in [-4.0,0.0,4.0]: draw_line(core+Vector2(-6,offset-2),core+Vector2(6,offset+2),accent,1)
	if boss.boss_phase=="warning" and boss.colossus_mode!=1:
		for shot: Dictionary in boss.attack:
			for i: int in range(18): draw_line(shot.pos.lerp(shot.target,i/18.0),shot.pos.lerp(shot.target,(i+0.45)/18.0),accent,1)
	if boss.colossus_mode==1 and boss.boss_phase in ["warning","firing"] and not boss.attack.is_empty():
		var x: float=float(boss.attack[0].x); var half: float=float(ScrapColossus.DATA.beam_width)/2
		if boss.boss_phase=="warning":
			for edge: float in [x-half,x+half]:
				for y: int in range(116,372,14): draw_line(Vector2(edge,y),Vector2(edge,y+6),accent,1)
			draw_line(Vector2(x,356),Vector2(float(boss.attack[0].target_x),356),accent,2)
		else:
			draw_rect(Rect2(x-half,116,half*2,256),accent)
			draw_line(Vector2(x,116),Vector2(x,372),Color("080d16"),3)
func draw_prism_warden(boss: Actor) -> void:
	var accent: Color=Visuals.threat(era)
	var diamond: PackedVector2Array=PackedVector2Array([Vector2(0,-9),Vector2(9,0),Vector2(0,9),Vector2(-9,0),Vector2(0,-9)])
	for i: int in range(diamond.size()): diamond[i]+=boss.position
	if boss.boss_phase=="open":
		draw_colored_polygon(diamond,Visuals.core(era) if era>=4 else accent); draw_circle(boss.position,4,Visuals.background(era))
	else:
		draw_polyline(diamond,accent,2)
		draw_line(boss.position-Vector2(5,5),boss.position+Vector2(5,5),accent,2)
	if boss.boss_phase not in ["warning","firing"]: return
	var warning: bool=boss.boss_phase=="warning"
	for band: Vector2 in PrismWarden.bands(boss):
		var tint: Color=accent; tint.a=0.1 if warning else 0.45
		draw_rect(Rect2(band.x,116,band.y-band.x,256),tint)
		for x: float in [band.x,band.y]:
			if warning:
				for y: int in range(116,372,14): draw_line(Vector2(x,y),Vector2(x,y+6),accent,1)
			else: draw_line(Vector2(x,116),Vector2(x,372),accent,2)
		if not warning:
			for x: int in range(int(band.x)+5,int(band.y),10): draw_line(Vector2(x,116),Vector2(x,372),accent,1)
	if warning:
		for beam: Dictionary in boss.attack:
			var from := Vector2(float(beam.x),356); var to := Vector2(float(beam.target_x),356)
			draw_line(from,to,accent,2)
			var sign_value: float=signf(to.x-from.x)
			draw_line(to,to+Vector2(-sign_value*6,-5),accent,2); draw_line(to,to+Vector2(-sign_value*6,5),accent,2)
func _draw() -> void:
	draw_rect(Rect2(0,0,384,384),Visuals.background(era))
	draw_background()
	var rail_ink: Color=Visuals.accent(era)
	draw_line(Vector2(10,371),Vector2(374,371),rail_ink,1)
	for end: int in [10,374]:
		draw_line(Vector2(end,365),Vector2(end,377),rail_ink,2)
	draw_rect(Rect2(roundf(player_x)-2,369,5,5),rail_ink)
	for enemy: Actor in enemies:
		if enemy.kind==11: draw_chaos_engine(enemy)
		if enemy.kind==10: draw_scrap_colossus(enemy)
		if enemy.kind==9: draw_prism_warden(enemy)
		if enemy.kind==8:
			var core: Vector2=enemy.position+Vector2(0,4)
			if enemy.boss_phase=="open":
				draw_circle(core,9,Visuals.core(era))
				draw_circle(core,4,Color("080d16"))
				draw_arc(core,14,enemy.age,enemy.age+PI*1.5,24,Visuals.core(era),1)
			else:
				draw_rect(Rect2(core-Vector2(8,8),Vector2(16,16)),Visuals.accent(era),false,2)
				draw_line(core-Vector2(6,6),core+Vector2(6,6),Visuals.accent(era),2)
			if enemy.boss_phase=="warning":
				for shot: Dictionary in enemy.attack:
					for segment: int in range(18):
						draw_line(shot.pos.lerp(shot.target,segment/18.0),shot.pos.lerp(shot.target,(segment+0.45)/18.0),Visuals.threat(era),1)
					draw_circle(shot.target,5,Visuals.threat(era),false,1)
			if enemy.boss_phase=="summon" and enemy.summoned<int(SwarmMother.DATA.total_escorts):
				for side: float in [-1.0,1.0]: draw_arc(enemy.position+Vector2(side*29,14),9,0,TAU,16,Visuals.accent(era),1)
		if enemy.kind==7 and enemy.beam_phase!="idle":
			var half_width: float=float(Rules.DATA.lancer.width)/2
			var top: float=enemy.beam_y
			var lane := Rect2(enemy.beam_x-half_width,top,half_width*2,371-top)
			if enemy.beam_phase=="warning":
				draw_rect(lane,Visuals.threat(era),false,1)
				for y: int in range(int(top),371,14): draw_line(Vector2(enemy.beam_x,y),Vector2(enemy.beam_x,y+6),Visuals.threat(era),2)
			else:
				draw_rect(lane,Visuals.threat(era))
				draw_line(Vector2(enemy.beam_x,top),Vector2(enemy.beam_x,371),Color("080d16"),3)
		if enemy.kind==4 and enemy.position.y>=12 and enemy.position.y<330:
			draw_arc(enemy.position,20,enemy.age,PI+enemy.age,16,Visuals.accent(era),1)
		if protected_by(enemy)!=null:
			draw_arc(enemy.position,17,0,TAU,24,Visuals.accent(era),1)
		if enemy.kind==1 and enemy.age>1.2 and enemy.age<2.0:
			for y: int in range(int(enemy.position.y)+20,340,12): draw_rect(Rect2(enemy.position.x-1,y,2,5),Visuals.accent(era))
	var reduced: bool=bool(profile.settings.get("reduced_effects",false))
	for shot: Dictionary in shots:
		if era>=3 and not reduced: draw_line(shot.pos+Vector2(0,5),shot.pos+Vector2(0,12),Color("216b91") if era>=4 else Color("35b69e"),1)
		draw_texture_rect_region(Visuals.texture(era,"bullet"),Rect2(shot.pos-Vector2(16,16),Vector2(32,32)),Rect2(0,0,32,32))
	for shot: Dictionary in hostile:
		if era>=3 and not reduced: draw_line(shot.pos-shot.vel.normalized()*5,shot.pos-shot.vel.normalized()*11,Color("a44842"),1)
		draw_rect(Rect2(shot.pos-Vector2(3,4),Vector2(6,8)),Visuals.threat(era),false,2)
		if era>=2: draw_rect(Rect2(shot.pos-Vector2(1,2),Vector2(2,4)),Color("e8f5f1"))
	for effect: Dictionary in effects:
		var duration: float=float(effect.get("duration",0.4))
		var progress: float=clampf(1-float(effect.life)/duration,0,1)
		if effect.get("pulse",false):
			var pulse_era: int=int(effect.get("era",era))
			CombatFX.draw(self,CombatFX.pulse(pulse_era,progress,effect.pos,int(effect.get("tier",0)),reduced))
			if not reduced and progress<0.55:
				var frame: int=mini(Visuals.frame_count(pulse_era)-1,int(progress*Visuals.frame_count(pulse_era)/0.55))
				draw_texture_rect_region(Visuals.texture(pulse_era,"pulse"),Rect2(effect.pos-Vector2(32,32),Vector2(64,64)),Rect2(32*frame,0,32,32))
		elif effect.get("phase",false): CombatFX.draw(self,CombatFX.burst(era,progress,effect.pos,reduced,true))
		elif era>=3:
			CombatFX.draw(self,CombatFX.burst(era,progress,effect.pos,reduced))
			if not effect.get("impact",false): draw_texture_rect_region(Visuals.texture(era,"explosion"),Rect2(effect.pos-Vector2(16,16),Vector2(32,32)),Rect2(32*mini(Visuals.frame_count(era)-1,int(progress*Visuals.frame_count(era))),0,32,32))
		else: draw_texture_rect_region(Visuals.texture(era,"explosion"),Rect2(effect.pos-Vector2(16,16),Vector2(32,32)),Rect2(32*(int(float(effect.life)*10.0)%2),0,32,32))

func draw_background() -> void:
	var density: int=int(profile.settings.get("background_detail",2)) if profile!=null else 2
	if density==0: return
	if era>=4 and density==2:
		# Distant station fragments stay dimmer than warning lanes and bullets.
		for i: int in range(2):
			var center := Vector2(76+i*227,fmod(i*143+elapsed*0.3,290)+28).round()
			for ring: int in range(2):
				draw_arc(center,32+ring*6,PI*0.15,PI*1.8,32,Color("17283b"),1)
			for side: int in [-1,1]:
				draw_rect(Rect2(center+Vector2(side*40-9,-5),Vector2(18,10)),Color("17283b"),false,1)
	var count: int=24 if density==1 else 45
	for i: int in range(count):
		var p := Vector2((i*73+19)%384,(i*113+7)%330)
		draw_rect(Rect2(p,Vector2.ONE),Color("26333e") if era>0 else Visuals.accent(era))
	if era<2: return
	# Cosmetic layers depend on simulation time and integer rounding, never RNG.
	for i: int in range(12 if density==1 else 28):
		var p := Vector2((i*101+47)%376+4,fmod(i*79+elapsed*(2+i%3),330)+4).round()
		draw_rect(Rect2(p,Vector2(2,1)),Color("22314e"))
		if i%5==0: draw_line(p-Vector2(0,1),p+Vector2(0,2),Color("22314e"),1)
	if density==2:
		for i: int in range(3):
			var center := Vector2(62+i*126,76+i*48)
			for ring: int in range(3): draw_arc(center,23+ring*8,PI*0.1,PI*1.7,24,Color("182339"),1)
	if profile!=null:
		for i: int in range(Visuals.detail(int(profile.levels[0]))):
			for x: float in [8.0,370.0]: draw_rect(Rect2(x,48+i*66,5,24),Color("22314e"),false,1)
	if era>=3:
		# A third, slightly nearer layer drifts slowly behind combat. No gameplay RNG.
		for i: int in range(8 if density==1 else 20):
			var p := Vector2((i*137+83)%370+7,fmod(i*97+elapsed*(6+i%2),330)+4).round()
			draw_rect(Rect2(p,Vector2(1,2)),Color("30425d"))
		if density==2:
			for i: int in range(3):
				var origin := Vector2(30+i*138,fmod(i*121+elapsed*0.6,300)+20).round()
				var diamond := PackedVector2Array([origin,origin+Vector2(7,5),origin+Vector2(0,12),origin+Vector2(-7,5),origin])
				draw_polyline(diamond,Color("19243b"),1,false)
