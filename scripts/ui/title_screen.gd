extends Control
## Title and menu artwork. Reads presentation only; never advances combat or RNG.
const Backdrop := preload("res://scripts/presentation/title_backdrop.gd")
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const VectorArt := preload("res://scripts/presentation/vector_art.gd")
const CYAN := Arcade.CYAN
const GOLD := Arcade.GOLD
const WHITE := Arcade.WHITE

const STAR_COLORS := [WHITE, CYAN, Color("ff8acd")]
var profile: Profile
const RushBoard := preload("res://scripts/ui/rush_board.gd")
var rush_board: RushBoard
var exchange: RefCounted
var clock: float = 0.0
var pilot_count := 0
var first_pilot: bool:
	get: return pilot_count == 0
var art_era := -1
var preview_era := -1
var gallery_actions := false
var race_hint := false
var pilot: String
var notice: String
var gamepad: bool
var hint: String
var screen: String
var cabinet_setup := false
var heading: Texture2D
var heading_y: int
var backdrop: Texture2D
var sky: Texture2D
var detail := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if not visible or profile == null or profile.settings.reduced_effects: return
	if screen in ["pause", "leave_run"]: return
	if profile.settings.background_detail == 0 and screen != "title": return
	clock += minf(delta, 0.05)
	queue_redraw()

func _draw() -> void:
	paint(self)

func configure(state: String, title: String, active: Profile, use_gamepad: bool, is_cabinet: bool=false) -> void:
	screen = state
	cabinet_setup = is_cabinet
	preview_era = -1
	gallery_actions = false
	race_hint = false
	profile = active
	z_index = 2 if screen in ["pause", "leave_run"] else 1
	if screen != "title":
		var overlay := screen in ["pause", "leave_run"]
		var warm := overlay or screen in ["boss_ready", "death"] or title == "Session ended"
		heading = Backdrop.heading(title.to_upper(), warm, overlay)
		match screen:
			"controls_settings", "hangar", "visual_menu", "rush_board", "pilot_name", "ghost_exchange": heading_y = 76
			"save_select", "save_delete_list": heading_y = 135 if pilot_count <= 2 else 76
			"practice_menu", "practice_setup", "practice_result", "playtest_report": heading_y = 104
			"boss_ready": heading_y = 107
			"shop": heading_y = 92
			"death": heading_y = 132
			"pause", "leave_run": heading_y = 294
			_: heading_y = 175
	update_hint(use_gamepad)

func stars(canvas: Object) -> void:
	for i in range(160 if detail == 2 else 44):
		var at := Vector2((i * 397 + 29) % 1099, (i * i * 19 + i * 13 + 47) % 561)
		if at.distance_to(Vector2(924, 536)) < 103: continue
		if at.y < 80 or (at.y < 320 and absf(at.x - 550) < 438 - at.y * 0.18): continue
		if at.y >= 320 and absf(at.x - 550) < 242: continue
		var color := Color(STAR_COLORS[i % 3], 0.6 + sin(clock * 2 + i) * 0.34)
		canvas.draw_rect(Rect2(at, Vector2.ONE * (2 + i % 2)), color)
		if i % 7 == 0:
			canvas.draw_rect(Rect2(at - Vector2(0, 5), Vector2(2, 12)), color)
			canvas.draw_rect(Rect2(at - Vector2(4, 0), Vector2(10, 2)), color)

	if detail < 2 or screen not in ["title", "settings"]: return
	# A pair of distant streaks above the left ridge.
	for tip: Vector2 in [Vector2(92, 385), Vector2(182, 413)]:
		for i in range(18):
			var point := tip + Vector2(6, -3) * i
			canvas.draw_rect(Rect2(point, Vector2(6, 3)), Color(CYAN, 0.68 * (1.0 - i / 18.0)))
		canvas.draw_rect(Rect2(tip - Vector2(0, 3), Vector2(6, 9)), WHITE)

func grid(canvas: Object) -> void:
	# Project the floor lines at display resolution so the shallow slopes stay connected.
	var horizon := Backdrop.HORIZON * 4
	for i in range(-16, 17):
		var start := Vector2(550 + i * 34, horizon)
		var end := Vector2(550 + i * 214, 860)
		canvas.draw_line(start, end, Color("50288b"), 2)
	for z: int in [0, 7, 17, 34, 60, 99]:
		var y := horizon + z
		var tint := Color("b744eb").lerp(Color("392173"), z / 99.0)
		canvas.draw_line(Vector2(0, y), Vector2(1100, y), tint, 2)
	# Fade the center behind the control hint, including longer remapped bindings.
	for x in range(0, 1100, 10):
		var fade := 1.0 - smoothstep(160, 410, absf(x + 5 - 550))
		if fade > 0:
			canvas.draw_rect(Rect2(x, horizon - 1, 10, 121), Color(Backdrop.NIGHT, fade * 0.94))

func scoreboard(canvas: Object, era: int) -> void:
	var labels := [pilot.to_upper(), "BEST WAVE", "BITS"]
	var values := [str(Rules.DATA.era_names[era]).to_upper(), "%03d" % profile.record, "%06d" % profile.bits]
	for i in range(3):
		var x := 188 + 362 * i
		Arcade.centered(canvas, labels[i], Vector2(x, 28), 2, CYAN)
		Arcade.centered(canvas, values[i], Vector2(x, 55), 3, WHITE if i == 0 else GOLD)

func set_gallery_actions(active: bool) -> void:
	gallery_actions=active
	update_hint(gamepad)

func set_race_hint(active: bool) -> void:
	race_hint=active
	update_hint(gamepad)

func update_hint(use_gamepad: bool) -> void:
	gamepad = use_gamepad
	var up := InputRouter.binding_text("move_up", gamepad).split(" / ")[0 if gamepad else -1]
	var down := InputRouter.binding_text("move_down", gamepad).split(" / ")[0 if gamepad else -1]
	var accept := InputRouter.binding_text("confirm", gamepad).get_slice(" / ", 0)
	if screen=="remap_settings":
		hint="ESC  CANCEL"
		if gamepad: hint="HOLD B + START  CANCEL" if cabinet_setup else "B  CANCEL"
	elif screen=="rush_board" and rush_board.training_id>=0:
		var back := InputRouter.binding_text("back",gamepad).get_slice(" / ",0)
		var action := "RACE" if rush_board.practice_friends else "PRACTICE"
		hint=("%s %s  BOSS     %s  %s     %s  PILOTS"%[up,down,accept,action,back]).to_upper()
	elif screen=="rush_board" and race_hint:
		var left := InputRouter.binding_text("move_left",gamepad).split(" / ")[0 if gamepad else -1]
		var navigation := left+"  FILTERS"
		if rush_board.page_count()>1:
			var right := InputRouter.binding_text("move_right",gamepad).split(" / ")[0 if gamepad else -1]
			navigation=left+" "+right+"  PAGE"
		var target := "BOSS" if rush_board.mode==RushBoard.Mode.PRACTICE else "PILOT"
		hint=("%s %s  %s     %s     %s  RACE"%[up,down,target,navigation,accept]).to_upper()
		if rush_board.imported:
			var action := "BOSSES" if rush_board.practice_friends else "TRAIN"
			hint+="     "+InputRouter.binding_text("special",gamepad).get_slice(" / ",0).to_upper()+"  "+action
	elif screen=="visual_menu" and gallery_actions:
		var left := InputRouter.binding_text("move_left", gamepad).split(" / ")[0 if gamepad else -1]
		hint=("%s  ERAS     %s %s  ACTIONS     %s  SELECT"%[left,up,down,accept]).to_upper()
	elif screen=="visual_menu":
		var right := InputRouter.binding_text("move_right", gamepad).split(" / ")[0 if gamepad else -1]
		hint=("%s %s  PREVIEW     %s  ACTIONS     %s  SELECT"%[up,down,right,accept]).to_upper()
	elif screen=="rush_board" or (screen=="ghost_exchange" and not exchange.confirming) or (screen=="practice_setup" and profile.highest_era>0):
		var left := InputRouter.binding_text("move_left", gamepad).split(" / ")[0 if gamepad else -1]
		var right := InputRouter.binding_text("move_right", gamepad).split(" / ")[0 if gamepad else -1]
		var action := "ERA" if screen=="practice_setup" else "CHANGE"
		hint=("%s %s  MOVE     %s %s  %s     %s  SELECT"%[up,down,left,right,action,accept]).to_upper()
	elif screen == "boss_ready":
		hint = accept.to_upper() + "  ENGAGE"
	else:
		hint = ("%s %s  MOVE     %s  SELECT" % [up, down, accept]).to_upper()
	queue_redraw()

func footer(canvas: Object) -> void:
	if not notice.is_empty():
		canvas.draw_string(ThemeDB.fallback_font, Vector2(40, 820), notice, HORIZONTAL_ALIGNMENT_CENTER, 1020, 18, WHITE)
		return
	Arcade.line(canvas, hint, Vector2(550, 814), 1020, CYAN)

func paint(canvas: Object) -> void:
	if profile == null: return
	var home := screen == "title"
	var welcome := screen == "save_select" and first_pilot
	var era := preview_era if preview_era>=0 else profile.display_era()
	var overlay := screen in ["pause", "leave_run"]
	if overlay:
		canvas.draw_rect(Rect2(170, 198, 760, 464), Color("070620f5"))
		for y in [198, 662]:
			canvas.draw_rect(Rect2(170, y, 760, 3), Color("643abd"))
			canvas.draw_rect(Rect2(305, y, 490, 3), CYAN)
	else:
		if detail != int(profile.settings.background_detail) or art_era != era:
			detail = int(profile.settings.background_detail)
			art_era = era
			backdrop = null
			sky = null
		if era < 2:
			canvas.draw_rect(Rect2(0, 0, 1100, 860), Color("030508"))
			if detail > 0: VectorArt.rocks(canvas, clock, Visuals.accent(era))
		else:
			if home and not backdrop: backdrop = Backdrop.build(detail, true, era)
			if not home and not sky: sky = Backdrop.build(detail, false, era)
			var art := backdrop if home else sky
			canvas.draw_texture_rect_region(art, Rect2(0, 0, 1100, 860), Rect2(Vector2.ZERO, art.get_size()))
			if detail > 0 and era >= 3: grid(canvas)
		if detail > 0: stars(canvas)
		if not home and not welcome and screen != "settings":
			var fade := 0.73 if screen in ["hangar", "shop", "controls_settings", "save_select", "save_delete_list", "visual_menu", "playtest_report", "practice_menu", "practice_setup"] else 0.48
			canvas.draw_rect(Rect2(0, 0, 1100, 860), Color(Backdrop.NIGHT if era >= 2 else Color.BLACK, fade))
		if (home or welcome) and era < 2: VectorArt.logo(canvas, era)
	if welcome:
		Visuals.draw_ship(canvas, Vector2(550, 380), 4, 0, profile.levels)
		footer(canvas)
		return
	if screen=="rush_board": rush_board.paint(canvas)
	if screen=="ghost_exchange": exchange.paint(canvas,profile)
	if screen=="practice_setup":
		var note := "PRACTICE ONLY   ·   PILOT ERA   "+str(Rules.DATA.era_names[profile.display_era()]).to_upper()
		if profile.highest_era==0: note="UNLOCK MORE ERAS IN A REGULAR RUN"
		Arcade.line(canvas,note,Vector2(550,754),1000,WHITE)
	if not home:
		canvas.draw_texture_rect_region(heading, Rect2(0, heading_y - 60, 1100, 120), Rect2(Vector2.ZERO, heading.get_size()))
		if overlay:
			Arcade.line(canvas, hint, Vector2(550, 621), 680, CYAN)
		else:
			footer(canvas)
		return
	scoreboard(canvas, era)
	var center := Vector2(550, 365)
	var frame := int(clock * 6) % Visuals.frame_count(era)
	var bob := roundf(sin(clock * 2) * 4)
	Visuals.draw_ship(canvas, center + Vector2(0, bob), 3, era, profile.levels, frame)
	footer(canvas)
