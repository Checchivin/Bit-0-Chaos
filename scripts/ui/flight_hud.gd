class_name FlightHUD
extends Control

@onready var wave_info: Label = %WaveInfo
@onready var boss_health: ProgressBar = %BossHealth
@onready var sidebar: Label = %Sidebar
@onready var hint: Label = %Hint
@onready var hull_value: Label = %HullValue
@onready var pulse_value: Label = %PulseValue
@onready var flight_value: Label = %FlightValue
@onready var hull_meter: ProgressBar = %HullMeter
@onready var pulse_meter: ProgressBar = %PulseMeter
@onready var tutorial_art: TextureRect = %TutorialArt
@onready var hull_warning: Label = %Warning
@onready var sidebar_frame: ColorRect = %SidebarFrame
var current_era: int = 0

var text: String:
	get:
		return wave_info.text
	set(value):
		wave_info.text = value

func update_display(profile: Profile, run: RunState, arena: Arena, state: String, bank_remaining: float, bank_message: String, lesson_key: String, lesson_copy: String) -> void:
	if not visible:
		return
	var era: int = profile.display_era()
	current_era = era
	sidebar_frame.color = Visuals.panel(era)
	var rail: String = Rules.RAILS[run.rail].capitalize() + " rail"
	wave_info.text = "%s  ·  %s" % ["Wave %d" % run.wave, rail]
	if run.practice:
		wave_info.text = "PRACTICE  ·  %s  ·  Wave %d  ·  %s" % [Rules.ENEMY_NAMES[run.practice_boss], run.wave, rail]
	if bank_remaining > 0 and state == "combat":
		wave_info.text += "    " + bank_message
	var max_hull: float = Rules.max_health(profile.levels)
	hull_value.text = "%s / %d" % [str(roundi(run.health)) if is_equal_approx(run.health, roundf(run.health)) else String.num(run.health, 2), roundi(max_hull)]
	hull_meter.max_value = max_hull
	hull_meter.value = run.health
	var low_hull: bool = run.health <= max_hull * 0.25
	hull_meter.get_theme_stylebox("fill").bg_color = Visuals.threat(era) if low_hull else Visuals.accent(era)
	hull_warning.visible = low_hull
	hull_warning.modulate = Visuals.threat(era) if low_hull else Color.WHITE
	hull_warning.text = "LOW"
	pulse_value.text = "Ready" if arena.pulse_timer <= 0 else "%ds" % ceili(arena.pulse_timer)
	pulse_value.modulate = Visuals.accent(era) if arena.pulse_timer <= 0 else Color("d7e1eb")
	pulse_meter.max_value = Rules.cooldown(profile.levels)
	pulse_meter.value = pulse_meter.max_value - arena.pulse_timer
	pulse_meter.get_theme_stylebox("fill").bg_color = Visuals.accent(era)
	flight_value.text = "Targets  %d\nScore    %d" % [arena.targets_remaining(), run.score]
	var actor: Actor = arena.boss_actor()
	boss_health.visible = actor != null and state in ["combat", "pause", "leave_run"]
	sidebar.text = ""
	if actor != null and boss_health.visible:
		boss_health.max_value = actor.max_hp
		boss_health.value = actor.hp
		boss_health.get_theme_stylebox("fill").bg_color = Visuals.threat(era)
		var status: String = ""
		match actor.kind:
			8: status = SwarmMother.status(actor)
			9: status = PrismWarden.status(actor)
			10: status = ScrapColossus.status(actor)
			11: status = ChaosEngine.status(actor)
		sidebar.text = "%s\n%s" % [Rules.ENEMY_NAMES[actor.kind].to_upper(), status]
		if actor.kind == 10:
			for index: int in range(2):
				var pod: Dictionary = actor.parts[index]
				sidebar.text += "\n%s %s" % [pod.name, "BROKEN" if float(pod.hp) <= 0 else "%d/%d" % [ceili(float(pod.hp)), ceili(float(pod.max_hp))]]
			var core: Dictionary = actor.parts[2]
			sidebar.text += "\nCORE %d/%d" % [ceili(float(core.hp)), ceili(float(core.max_hp))] if ScrapColossus.weapons(actor).is_empty() else "\nCORE SHIELDED"
	elif run.kind == "regular" and arena.active and arena.spawn_index > 0:
		sidebar.text = "CLEAR ESCORTS"
	hint.text = lesson_copy if state == "combat" and run.kind == "normal" else ""
	var tutorial_enemy: int = int({"guardian": 4, "splitter": 5, "lancer": 7}.get(lesson_key, -1))
	tutorial_art.visible = visible and state == "combat" and run.kind == "normal" and not run.practice and tutorial_enemy >= 0
	if tutorial_art.visible:
		tutorial_art.texture = Visuals.enemy_portrait(era, tutorial_enemy)

func _draw() -> void:
	var accent: Color = Visuals.accent(current_era)
	draw_rect(Rect2(800, 64, 284, 768), Color(accent, 0.4), false, 1)
	PixelType.word(self, "FLIGHT", Vector2(817, 80), 2, accent)

