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
@onready var counters: Label = $FlightPanel/Counters
@onready var hull_caption: Label = $FlightPanel/Hull/Caption
@onready var pulse_caption: Label = $FlightPanel/Pulse/Caption

const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const Art := preload("res://scripts/ui/hud_art.gd")
const VectorArt := preload("res://scripts/presentation/vector_art.gd")
const Backdrop := preload("res://scripts/presentation/title_backdrop.gd")

var current_era := -1
var rail := -1
var wave: int
var points: int
var targets: int
var banked: int
var practice: bool
var rush_progress := ""
var rush_time := ""
var racing := false
var incoming := ""
var rush_banner := Control.new()
var pace := Label.new()
var split_line := ""
var split_gap := ""
var pace_label := ""
var pace_value := ""
var past_target := false
var reward: String
var boss_name := ""
var boss_status := ""
var boss_hp := ""
var part_labels := PackedStringArray()
var part_ratios := PackedFloat32Array()
var ship_levels: Array
var landscape: Texture2D
var detail := -1
var marquee: Texture2D
var cleared_wave := 0
var clear_banner: Texture2D

var text: String:
	get:
		return wave_info.text
	set(value):
		wave_info.text = value

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	marquee = Backdrop.heading("BIT-O-CHAOS", false)
	sidebar_frame.color = Arcade.SHADOW
	sidebar_frame.draw.connect(_draw_landscape)
	# Keep native controls and their accessible text, drawing the same bitmap
	# alphabet and segmented indicators as the menus when their values change.
	for label: Label in [wave_info, hull_value, hull_caption, hull_warning, pulse_value,
			pulse_caption, flight_value, counters, sidebar, hint]:
		label.add_theme_color_override("font_color", Color.TRANSPARENT)
	for bar: ProgressBar in [hull_meter, pulse_meter, boss_health]:
		bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
		var style := StyleBoxFlat.new()
		style.draw_center = false
		bar.add_theme_stylebox_override("fill", style)
	pulse_meter.get_theme_stylebox("fill").bg_color = Art.PULSE
	boss_health.get_theme_stylebox("fill").bg_color = Art.DANGER
	hull_meter.draw.connect(Art.meter.bind(hull_meter, 20))
	pulse_meter.draw.connect(Art.meter.bind(pulse_meter, 20))
	boss_health.draw.connect(Art.boss_meter.bind(boss_health))
	hull_caption.draw.connect(Art.caption.bind(hull_caption, "shield", Art.HULL))
	pulse_caption.draw.connect(Art.caption.bind(pulse_caption, "bolt", Art.PULSE))
	hull_warning.draw.connect(func() -> void:
		hull_warning.draw_rect(Rect2(Vector2.ZERO, hull_warning.size), Art.DANGER)
		PixelType.word(hull_warning, "LOW", Vector2(24, 5), 2, Arcade.SHADOW))
	hull_value.draw.connect(func() -> void:
		Arcade.line(hull_value, hull_value.text, hull_value.size / 2, 240, Art.DANGER if hull_warning.visible else Arcade.WHITE, 3))
	pulse_value.draw.connect(func() -> void:
		var color := Art.PULSE if pulse_value.text == "Ready" else Arcade.WHITE
		Arcade.centered(pulse_value, pulse_value.text.to_upper(), pulse_value.size / 2, 3, color))
	flight_value.draw.connect(func() -> void: Art.score(flight_value, points, rush_time))
	rush_banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rush_banner.z_index=1
	rush_banner.size=size
	rush_banner.hide()
	add_child(rush_banner)
	rush_banner.draw.connect(_draw_rush_banner)
	pace.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pace.position=Vector2(828,663)
	pace.size=Vector2(240,153)
	pace.add_theme_color_override("font_color",Color.TRANSPARENT)
	pace.hide()
	add_child(pace)
	pace.draw.connect(_draw_pace)
	wave_info.draw.connect(_draw_header)
	counters.draw.connect(_draw_counters)
	sidebar.draw.connect(_draw_status)
	hint.draw.connect(_draw_hint)

func update_display(profile: Profile, run: RunState, arena: Arena, state: String, bank_remaining: float, bank_message: String, lesson_key: String, lesson_copy: String) -> void:
	if not visible: return
	var era := run.display_era(profile)
	var era_changed := current_era != era
	if era_changed or rail != run.rail or ship_levels != profile.levels:
		current_era = era
		sidebar_frame.color = Color("080a0a") if era < 2 else Arcade.SHADOW
		rail = run.rail
		ship_levels = profile.levels.duplicate()
		sidebar.queue_redraw()
		queue_redraw()
	if era_changed or detail != int(profile.settings.background_detail):
		detail = int(profile.settings.background_detail)
		landscape = Backdrop.build(detail, false, era) if detail > 0 and era >= 2 else null
		sidebar_frame.queue_redraw()
	wave = run.wave
	practice = run.practice
	var rush := run.rush_index>=0 or run.practice_leg>=0
	rush_progress = "RUSH %d/%d"%[run.rush_index+1,Rules.RUSH_ORDER.size()] if rush else ""
	if run.practice_leg>=0: rush_progress="PRACTICE"
	rush_time = run.practice_time() if rush else ""
	if run.series:
		rush_progress="RACE %d/4"%(run.practice_leg+1)
		rush_time=RunState.format_rush_time(run.series_time())
	racing=run.ghost!=null
	pace.visible=rush
	if rush: _update_pace(run)
	var next := Rules.ENEMY_NAMES[run.practice_boss].to_upper() if run.has_rush_intro() and arena.spawn_index==0 and state=="combat" else ""
	if incoming!=next:
		incoming=next
		rush_banner.visible=not incoming.is_empty()
		rush_banner.queue_redraw()
	points = run.score
	targets = arena.targets_remaining()
	banked = profile.bits
	reward = bank_message if bank_remaining > 0 and state == "combat" and not practice else ""
	# Wave handoffs are seamless. Keep the clear banner above the live playfield.
	var cleared := wave - 1 if not reward.is_empty() and run.kind == "normal" else 0
	if cleared != cleared_wave:
		cleared_wave = cleared
		clear_banner = Backdrop.heading("WAVE %03d CLEAR" % cleared_wave, true) if cleared_wave > 0 else null
		wave_info.queue_redraw()
	var rail_text := Rules.RAILS[rail].capitalize() + " rail"
	var header := "Wave %d  ·  %s" % [wave, rail_text]
	if run.rush_index>=0: header = "BOSS %s  ·  %s  ·  %s"%[rush_progress,Rules.ENEMY_NAMES[run.practice_boss],header]
	elif practice: header = "PRACTICE  ·  %s  ·  %s" % [Rules.ENEMY_NAMES[run.practice_boss], header]
	if cleared_wave > 0: header += "    Wave %d clear" % cleared_wave
	if not reward.is_empty(): header += "    " + reward
	wave_info.text = header
	if reward.is_empty(): reward = "%d unbanked" % run.pending
	if practice: reward = "No rewards"
	if rush:
		reward="PB "+RunState.format_rush_time(run.rush_targets[-1]) if not run.rush_targets.is_empty() else "NO PB YET"
		if run.series:
			reward=run.rival_name()+" "+RunState.format_rush_time(run.rush_targets[-1])
		elif run.practice_leg>=0:
			reward="PB "+RunState.format_rush_time(run.practice_best) if run.practice_best>0 else "LEG %02d"%[run.practice_leg+1]
		elif racing:
			var cleared_bosses := run.rush_targets.bsearch(run.rush_centiseconds(),false)
			var name_tag := "GHOST" if run.rival_id.is_empty() else run.ghost_tag()
			reward=name_tag+" FINISHED" if run.ghost_finished() else "%s %d/4  %s"%[name_tag,cleared_bosses+1,RunState.format_rush_time(run.rush_targets[-1])]
		flight_value.text = "Time "+rush_time
		counters.text = "%s\nTargets %d\n%s"%[rush_progress,targets,reward]
	else:
		flight_value.text = "Targets  %d\nScore    %d" % [targets, points]
		counters.text = "Targets %d\n%s\n%s" % [targets, "Practice" if practice else "Banked Bits %d" % banked, reward]
	var max_hull := Rules.max_health(profile.levels)
	hull_value.text = "%s / %d" % [str(roundi(run.health)) if is_equal_approx(run.health, roundf(run.health)) else String.num(run.health, 2), roundi(max_hull)]
	hull_meter.max_value = max_hull
	hull_meter.value = run.health
	var low_hull := run.health <= max_hull * 0.25
	hull_meter.get_theme_stylebox("fill").bg_color = Art.DANGER if low_hull else Art.HULL
	hull_warning.visible = low_hull
	hull_warning.modulate = Visuals.threat(era) if low_hull else Color.WHITE
	pulse_value.text = "Ready" if arena.pulse_timer <= 0 else "%ds" % ceili(arena.pulse_timer)
	pulse_meter.max_value = Rules.cooldown(profile.levels)
	pulse_meter.value = pulse_meter.max_value - arena.pulse_timer
	_update_boss(arena, run, state)
	var lesson := lesson_copy if state == "combat" and run.kind == "normal" and not practice else ""
	if hint.text != lesson:
		hint.text = lesson
		sidebar_frame.queue_redraw()
		sidebar.queue_redraw()
	var enemy: int = {"guardian": 4, "splitter": 5, "lancer": 7}.get(lesson_key, -1)
	tutorial_art.visible = not lesson.is_empty() and enemy >= 0
	if tutorial_art.visible: tutorial_art.texture = Visuals.enemy_portrait(era, enemy)

func _update_boss(arena: Arena, run: RunState, state: String) -> void:
	var actor := arena.boss_actor()
	boss_health.visible = actor != null and state in ["combat", "pause", "leave_run"]
	var title := Rules.ENEMY_NAMES[actor.kind].to_upper() if boss_health.visible else ""
	if title != boss_name:
		boss_name = title
		wave_info.queue_redraw()
	if not boss_health.visible:
		sidebar.text = "CLEAR ESCORTS" if run.kind == "regular" and arena.active and arena.spawn_index > 0 else ""
		return
	boss_health.max_value = actor.max_hp
	boss_health.value = actor.hp
	boss_status = ""
	match actor.kind:
		8: boss_status = SwarmMother.status(actor)
		9: boss_status = PrismWarden.status(actor)
		10: boss_status = ScrapColossus.status(actor)
		11: boss_status = ChaosEngine.status(actor)
	boss_hp = "%d / %d" % [ceili(actor.hp), ceili(actor.max_hp)]
	part_labels.clear()
	var ratios := PackedFloat32Array()
	if actor.kind == 10:
		var shielded := not ScrapColossus.weapons(actor).is_empty()
		for i in range(3):
			var part: Dictionary = actor.parts[i]
			var health := "%d/%d" % [ceili(part.hp), ceili(part.max_hp)]
			if part.hp <= 0: health = "BROKEN"
			if i == 2 and shielded: health = "SHIELDED"
			part_labels.append("%s %s" % [part.name, health])
			ratios.append(part.hp / part.max_hp)
	if ratios != part_ratios:
		part_ratios = ratios
		sidebar.queue_redraw()
	sidebar.text = "%s\n%s\n%s" % [title, boss_status, boss_hp if part_labels.is_empty() else "\n".join(part_labels)]

func _draw() -> void:
	Art.frame(self, Visuals.accent(current_era), rail)

func _update_pace(run: RunState) -> void:
	if run.practice_leg>=0:
		var target := RunState.leg_duration(run.rush_targets,run.practice_leg) if run.series else run.rush_target(0)
		var remaining := target-run.rush_centiseconds()
		past_target=remaining<0
		split_line=run.rival_name()+" LEG %02d"%[run.practice_leg+1]
		split_gap=RunState.format_rush_time(target)
		if run.series and run.practice_leg>0:
			split_line="SPLIT %02d  %s"%[run.practice_leg,RunState.format_rush_time(run.rush_splits[-1])]
			split_gap=run.split_gap(run.practice_leg-1)
		pace_label="PAST TARGET" if past_target else "GHOST FINISH IN"
		if run.series: pace_label="PAST LEG TIME" if past_target else "LEG TARGET IN"
		pace_value=("+" if past_target else "")+RunState.format_rush_time(absi(remaining))
		pace.text="%s\n%s\n%s\n%s"%[split_line,split_gap,pace_label,pace_value]
		return
	var last := run.rush_splits.size()-1
	var previous := run.rush_splits[last] if last>=0 else 0
	var target := run.rush_target(run.rush_index)
	split_gap=run.split_gap(last)
	if last>=0:
		split_line="SPLIT %02d  %s"%[last+1,RunState.format_rush_time(previous)]
		if split_gap.is_empty():
			split_gap="LEG  "+RunState.format_rush_time(run.leg_time(last))
	else:
		split_line=run.rival_name()+" SPLIT 01"
		split_gap=RunState.format_rush_time(target) if target>0 else "NO SPLIT YET"
	var now := run.rush_centiseconds()
	past_target=target>0 and now>target
	if target>0:
		pace_label=("PAST %s SPLIT %02d" if past_target else "%s SPLIT %02d IN")%[run.ghost_tag(),run.rush_index+1]
		pace_value=("+" if past_target else "")+RunState.format_rush_time(absi(now-target))
	else:
		pace_label="LEG TIME"
		pace_value=RunState.format_rush_time(now-previous)
	pace.text="%s\n%s\n%s\n%s"%[split_line,split_gap,pace_label,pace_value]

func _draw_pace() -> void:
	pace.draw_rect(Rect2(0,0,240,153),Color(Arcade.SHADOW,0.84))
	pace.draw_rect(Rect2(0,0,240,2),Arcade.CYAN)
	Arcade.line(pace,split_line,Vector2(120,22),236,Arcade.WHITE)
	Arcade.line(pace,split_gap,Vector2(120,50),236,Arcade.gap_color(split_gap))
	pace.draw_rect(Rect2(20,72,200,2),Art.RULE)
	var color := Art.DANGER if past_target else Arcade.CYAN
	Arcade.centered(pace,pace_label,Vector2(120,94),2,color)
	Arcade.line(pace,pace_value,Vector2(120,127),236,Arcade.WHITE,3)

func _draw_rush_banner() -> void:
	rush_banner.draw_rect(Rect2(126,346,564,204),Color(Arcade.SHADOW,0.94))
	for y in [346,547]:
		rush_banner.draw_rect(Rect2(126,y,564,3),Arcade.CYAN)
		rush_banner.draw_rect(Rect2(308,y,200,3),Arcade.GOLD)
	Arcade.centered(rush_banner,split_line,Vector2(408,378),3,Arcade.WHITE)
	Arcade.centered(rush_banner,split_gap,Vector2(408,414),3,Arcade.gap_color(split_gap))
	Arcade.centered(rush_banner,rush_progress if rush_progress=="PRACTICE" else "NEXT   ·   "+rush_progress,Vector2(408,463),2,Arcade.CYAN)
	Arcade.centered(rush_banner,incoming,Vector2(408,507),4,Arcade.GOLD)

func _draw_header() -> void:
	var y := 19 if not boss_name.is_empty() else 30
	Arcade.line(wave_info, "WAVE %03d" % wave, Vector2(88, y), 176, Arcade.CYAN, 3)
	Arcade.line(wave_info, Rules.RAILS[rail] + " RAIL", Vector2(680, y), 176, Arcade.WHITE)
	if boss_name.is_empty():
		wave_info.draw_texture_rect(clear_banner if cleared_wave > 0 else marquee, Rect2(178, 7, 412, 45), false)
	else:
		Arcade.centered(wave_info, boss_name, Vector2(384, y), 3, Art.DANGER)

func _draw_counters() -> void:
	Art.counter(counters, 14, "target", "TARGETS", "%02d" % targets, Arcade.CYAN)
	if practice:
		Arcade.centered(counters, rush_progress if not rush_progress.is_empty() else "PRACTICE", Vector2(120, 57), 3, Arcade.GOLD)
	else:
		Art.counter(counters, 57, "bit", "BITS", "%06d" % banked, Arcade.GOLD)
	Arcade.line(counters, reward.to_upper(), Vector2(120, 96), 240, Arcade.CYAN if racing else Arcade.MUTED)

func _draw_status() -> void:
	if sidebar.text.is_empty():
		if not hint.text.is_empty():
			Arcade.centered(sidebar, "FLIGHT TIP", Vector2(120, 26), 2, Arcade.CYAN)
		elif not ship_levels.is_empty():
			Arcade.line(sidebar, Rules.DATA.era_names[current_era].to_upper(), Vector2(120, 26), 240, Visuals.accent(current_era))
		if not tutorial_art.visible and not ship_levels.is_empty():
			Visuals.draw_ship(sidebar, Vector2(120, 102), 4, current_era, ship_levels)
		return
	if boss_name.is_empty():
		Arcade.centered(sidebar, sidebar.text, Vector2(120, 50), 2, Arcade.GOLD)
		return
	if part_labels.is_empty():
		Arcade.centered(sidebar, "BOSS HP", Vector2(120, 26), 2, Art.DANGER)
		Arcade.line(sidebar, boss_hp, Vector2(120, 64), 240, Arcade.WHITE, 3)
		Arcade.line(sidebar, boss_status, Vector2(120, 105), 240, Arcade.GOLD)
		return
	Arcade.centered(sidebar, "BOSS", Vector2(120, 13), 2, Art.DANGER)
	Arcade.line(sidebar, boss_status, Vector2(120, 43), 240, Arcade.GOLD)
	for i in range(part_labels.size()):
		var top := 63 + i * 35
		var color := Arcade.MUTED if part_labels[i].ends_with("SHIELDED") else Art.DANGER
		Arcade.line(sidebar, part_labels[i], Vector2(120, top + 7), 240, Arcade.WHITE)
		Art.segments(sidebar, Rect2(0, top + 19, 240, 8), part_ratios[i], 20, color)

func _draw_hint() -> void:
	if hint.text.is_empty(): return
	var lines := Arcade.wrap_copy(hint.text, hint.size.x, 7)
	if lines.is_empty():
		hint.draw_multiline_string(ThemeDB.fallback_font, Vector2(0, 18), hint.text, HORIZONTAL_ALIGNMENT_CENTER, 240, 16, 7, Arcade.WHITE)
	else:
		for i in range(lines.size()):
			Arcade.centered(hint, lines[i], Vector2(120, 12 + i * 22), 2, Arcade.WHITE)

func _draw_landscape() -> void:
	if detail > 0 and current_era < 2 and hint.text.is_empty():
		VectorArt.rocks(sidebar_frame, 0, Visuals.accent(current_era), true)
	if landscape:
		sidebar_frame.draw_texture_rect_region(landscape, Rect2(0, 434, 272, 370), Rect2(139, 0, 136, Backdrop.HORIZON))
		if detail == 2 and current_era >= 3: Art.grid(sidebar_frame)
		var dim := 0.82 if not hint.text.is_empty() else 0.28
		sidebar_frame.draw_rect(Rect2(0, 434, 272, 398), Color(Arcade.SHADOW, dim))
	sidebar_frame.draw_rect(Rect2(16, 466, 240, 2), Art.RULE)
