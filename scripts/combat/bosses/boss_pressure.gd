class_name BossPressure
extends RefCounted

const DATA: Dictionary=preload("res://resources/balance.json").data.boss_pressure

static func factor(health: float, maximum: float, wave: int) -> float:
	var lost: float=1-clampf(health/maxf(1,maximum),0,1)
	var progress: float=clampf(float(wave-int(DATA.wave_start))/float(int(DATA.wave_cap)-int(DATA.wave_start)),0,1)
	return 1+lost*float(DATA.health_speed_gain)+progress*float(DATA.wave_speed_gain)

# Snapshot each attack's pace before drawing its warning. Incoming damage never
# changes a locked beam speed, projectile velocity or already-running timer.
static func prepare(boss: Actor, wave: int) -> void:
	boss.boss_wave=wave
	var pace: float=factor(boss.hp,boss.max_hp,wave)
	boss.attack_speed=pace*boss.boss_rng.randf_range(1-float(DATA.speed_variation),1+float(DATA.speed_variation))
	boss.attack_interval=1/(pace*boss.boss_rng.randf_range(1-float(DATA.cadence_variation),1+float(DATA.cadence_variation)))

static func recovery(boss: Actor, duration: float) -> float:
	return maxf(float(DATA.min_recovery),duration*boss.attack_interval)
