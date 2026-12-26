extends RefCounted
## Shared presentation for the title, navigation menus and in-flight overlay.
const CYAN := Color("64f5ff")
const GOLD := Color("ffe453")
const WHITE := Color("edf1ff")
const MUTED := Color("a49ec9")
const SHADOW := Color("080522")
const SCREENS := [
	"title", "era_reveal", "new_run_confirm", "settings", "audio_settings", "display_settings",
	"controls_settings", "remap_settings", "playtest_report", "pause", "leave_run",
	"save_select", "save_delete_list", "manage_pilot", "save_delete_confirm", "pilot_name", "ghost_exchange",
	"profile_recovery", "hangar", "shop", "visual_menu",
	"practice_menu", "practice_setup", "practice_result", "rush_board", "boss_ready", "death",
]

static func centered(canvas: Object, value: String, at: Vector2, pixel: int, color: Color) -> void:
	var origin := (at - Vector2(value.length() * 6 - 1, 7) * pixel / 2).round()
	PixelType.word(canvas, value, origin + Vector2(0, pixel), pixel, SHADOW)
	PixelType.word(canvas, value, origin, pixel, color)

static func fits(value: String, width: float, pixel: int) -> bool:
	if value.length() * 6 * pixel > width: return false
	for c in value:
		if not PixelType.GLYPHS.has(c): return false
	return true

# Arbitrary key names and unusually large numbers can exceed the bitmap alphabet.
static func line(canvas: Object, value: String, center: Vector2, width: float, color: Color, pixel: int = 2) -> void:
	if fits(value, width, pixel):
		centered(canvas, value, center, pixel, color)
	elif pixel > 2 and fits(value, width, 2):
		centered(canvas, value, center, 2, color)
	else:
		canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-width/2, 6), value, HORIZONTAL_ALIGNMENT_CENTER, width, 16, color)

static func decorate(item: Button, screen: String) -> void:
	# Preserve native focus, icons, accessibility labels and input handling.
	var empty := StyleBoxEmpty.new()
	if item.text.contains("\n") or screen == "practice_menu": empty.content_margin_left = 44
	for style in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		item.add_theme_stylebox_override(style, empty)
	for key in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		item.add_theme_color_override(key, Color.TRANSPARENT)
	item.draw.connect(func() -> void: paint_action(item, item, Vector2.ZERO, screen))

static func arrows(canvas: Object, at: Vector2, gap: float) -> void:
	for side: int in [-1, 1]:
		for i in range(5):
			var point := at + Vector2(side * (gap - 4 * i), (i - 4) * 3)
			var rect := Rect2(point - Vector2(2, 1), Vector2(4, 27 - 6 * i))
			canvas.draw_rect(Rect2(rect.position + Vector2(0, 3), rect.size), Color("cf275b"))
			canvas.draw_rect(rect, GOLD)

static func paint_action(canvas: Object, item: Button, offset: Vector2, screen: String = "title") -> void:
	var at := offset + item.size / 2
	var value := item.text.to_upper()
	var selected := item.has_focus()
	var color := GOLD if selected else CYAN if item.is_hovered() else WHITE
	var width := item.size.x
	var gap := width/2 - 8
	if item.disabled: color = MUTED
	if item.is_pressed(): at.y += 3
	if screen=="practice_setup" and item.get_meta("action_id","")=="practice_era":
		var era := int(item.get_meta("era"))
		var unlocked := int(item.get_meta("unlocked"))
		var start := at.x-width/2+40
		PixelType.word(canvas,"ERA",Vector2(start,at.y-7),2,color)
		for i in range(Rules.DATA.available_eras):
			var slot := Vector2(start+60+i*16,at.y)
			if i==era:
				canvas.draw_rect(Rect2(slot-Vector2(0,10),Vector2(10,20)),GOLD)
			else:
				canvas.draw_rect(Rect2(slot-Vector2(0,5),Vector2(10,10)),CYAN if i<unlocked else MUTED,i<unlocked)
		var label := str(Rules.DATA.era_names[era]).to_upper()
		centered(canvas,label,Vector2(at.x+width/2-40-label.length()*6,at.y),2,color if selected or item.disabled else CYAN)
		if selected: arrows(canvas,at,gap)
		return
	if screen=="visual_menu" and item.has_meta("era_index"):
		paint_era_row(canvas,item,at,color)
		return
	if screen=="visual_menu" and item.get_meta("action_id","")=="era_music":
		centered(canvas,value,at,2,color)
		var span := value.length()*6+14
		for side: int in [-1,1]:
			for i in range(5):
				var h := 5+8*absf(sin(i*1.8))
				canvas.draw_rect(Rect2(at.x+side*(span+i*5)-1,at.y-h/2,3,h),CYAN)
		gap=span+44
	elif screen=="practice_menu" and item.get_meta("action_id","")=="boss_rush":
		centered(canvas,"BOSS RUSH",at,3,color if selected else GOLD)
		for side: int in [-1,1]:
			for i in range(3):
				var x := at.x+side*(108+i*18)
				var ink: Color = [CYAN,Color("8954ff"),Color("ff419a")][i]
				for step in range(-3,4):
					canvas.draw_rect(Rect2(x-side*abs(step)*3,at.y+step*4-2,7,4),ink)
	elif screen == "practice_menu" and item.icon:
		line(canvas, value, at + Vector2(25, 0), width - 148, color, 3)
	elif value.contains("\n"):
		var row := value.split("\n", true, 1)
		var label_at := at + Vector2(0, -13)
		line(canvas, row[0], label_at, width - 220, color, 3)
		line(canvas, row[1].replace("  ·  ", " · "), label_at + Vector2(0, 29), width - 220, CYAN)
	elif screen == "audio_settings" and value.ends_with("%"):
		var volume := value.get_slice(": ", 1)
		PixelType.word(canvas, value.get_slice(":", 0), at + Vector2(52 - width/2, -7), 2, color)
		for i in range(20):
			var tone := color if i * 5 < volume.to_int() else Color("443578")
			canvas.draw_rect(Rect2(at.x - 44 + 10*i, at.y - 9, 7, 18), tone)
		centered(canvas, volume, at + Vector2(width/2 - 82, 0), 2, color)
	elif value.contains("·") and screen != "death":
		var left := value.get_slice("·", 0).strip_edges()
		var right := value.get_slice("·", 1).strip_edges().replace("   /   ", " / ")
		var inset := 40
		var available := width - inset*2 - left.length()*12 - 16
		PixelType.word(canvas, left, at + Vector2(inset - width/2, -7), 2, color)
		if fits(right, available, 2):
			centered(canvas, right, at + Vector2(width/2 - inset - right.length()*6, 0), 2, color if selected or item.disabled else CYAN)
		else:
			canvas.draw_string(ThemeDB.fallback_font, at + Vector2(width/2 - inset - available, 6), right, HORIZONTAL_ALIGNMENT_RIGHT, available, 16, color)
	else:
		var pixel := 2 if screen in ["controls_settings", "visual_menu"] else 3
		if not fits(value, width - 64, pixel): pixel = 2
		line(canvas, value, at, width - 64, color, pixel)
		gap = minf(gap, value.length() * 3 * pixel + 28)
	if selected: arrows(canvas, at, gap)

static func paint_era_row(canvas: Object, item: Button, at: Vector2, tint: Color) -> void:
	var index := int(item.get_meta("era_index"))
	var previewing := bool(item.get_meta("previewing",false))
	var active := bool(item.get_meta("active_era",false))
	var ink := GOLD if item.has_focus() else CYAN if previewing else tint
	var x := at.x-item.size.x/2+42
	var y := at.y-7
	var number := "→" if index<0 else "%02d"%(index+1)
	var name := "AUTO / LATEST" if index<0 else str(Rules.DATA.era_names[index]).to_upper()
	if previewing:
		for i in range(5):
			canvas.draw_rect(Rect2(x-27+i*3,at.y-12+i*2,3,24-4*i),ink)
	if item.disabled:
		y-=10
		var requirement := "WAVE %03d BOSS + %02d RANKS"%[Rules.DATA.era_wave_thresholds[index], Rules.DATA.era_thresholds[index]]
		PixelType.word(canvas,requirement,Vector2(x+52,y+21),2,Color("817ca4"))
		var lock := Vector2(x+370,at.y)
		canvas.draw_rect(Rect2(lock-Vector2(9,2),Vector2(18,13)),MUTED)
		canvas.draw_rect(Rect2(lock-Vector2(6,11),Vector2(12,11)),MUTED,false,3)
		canvas.draw_rect(Rect2(lock+Vector2(-2,2),Vector2(4,5)),SHADOW)
	elif active:
		PixelType.word(canvas,"ACTIVE",Vector2(x+338,y),2,CYAN)
	PixelType.word(canvas,number,Vector2(x,y),2,ink if previewing else MUTED)
	PixelType.word(canvas,name,Vector2(x+52,y),2,ink)

# Preserve the standard wrapped Label for long reports and non-bitmap text.
static func wrap_copy(text: String, width: float, max_lines: int = 4) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in text.to_upper().strip_edges().split("\n"):
		var row := ""
		for word in paragraph.split(" ", false):
			if not fits(word, width, 2): return PackedStringArray()
			if (row.length() + word.length() + 1) * 12 > width and not row.is_empty():
				lines.append(row)
				row = ""
			if not row.is_empty(): row += " "
			row += word
		lines.append(row)
	return lines if lines.size() <= max_lines else PackedStringArray()

# Keep values in fixed columns even when a score or hull total gains digits.
static func gap_color(gap: String) -> Color:
	if gap.begins_with("AHEAD"): return Color("4af1d0")
	if gap.begins_with("BEHIND"): return Color("ff7994")
	return GOLD if gap=="EVEN" else MUTED

static func results(canvas: Label, labels: Array, values: Array, summary: String, note: String, rush: RunState = null) -> void:
	var mid := canvas.size.x / 2
	for i in range(3):
		var x := mid + (i - 1) * 286
		centered(canvas, labels[i], Vector2(x, 16), 2, CYAN)
		line(canvas, values[i], Vector2(x, 55), 268, GOLD, 4)
	for side: int in [-1, 1]:
		canvas.draw_rect(Rect2(mid + side * 143, 10, 2, 57), Color("55379b"))
	line(canvas, summary.to_upper(), Vector2(mid, 94 if rush else 114), canvas.size.x, WHITE)
	var new_best := note.begins_with("New personal best") or note.begins_with("New practice PB") or note.begins_with("New Race All PB")
	line(canvas, note.to_upper(), Vector2(mid, 121 if rush else 149), canvas.size.x, GOLD if new_best else MUTED)
	if rush: rush_results(canvas,rush)

static func rush_results(canvas: Label, run: RunState) -> void:
	var columns := [124,322,498,708]
	for i in range(columns.size()):
		centered(canvas,["BOSS","LEG TIME","SPLIT","VS "+run.rival_name()][i],Vector2(columns[i],158),2,CYAN)
	for y in [174,292]:
		canvas.draw_rect(Rect2(14,y,820,2),Color("55379b"))
		canvas.draw_rect(Rect2(414,y,170,2),CYAN)
	for i in range(Rules.RUSH_ORDER.size()):
		var y := 192+i*27
		var cleared := i<run.rush_splits.size()
		var boss := Rules.ENEMY_NAMES[Rules.RUSH_ORDER[i]].to_upper()
		centered(canvas,boss,Vector2(columns[0],y),2,WHITE if cleared else MUTED)
		var split := run.rush_splits[i] if cleared else 0
		var gap := run.split_gap(i)
		centered(canvas,RunState.format_rush_time(run.leg_time(i)) if cleared else "--:--.--",Vector2(columns[1],y),2,WHITE if cleared else MUTED)
		centered(canvas,RunState.format_rush_time(split) if cleared else "--:--.--",Vector2(columns[2],y),2,GOLD if cleared else MUTED)
		centered(canvas,gap if not gap.is_empty() else "---",Vector2(columns[3],y),2,gap_color(gap))
