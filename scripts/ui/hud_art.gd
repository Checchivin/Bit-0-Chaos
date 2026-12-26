extends RefCounted
## Pixel artwork for the fixed, upright instruments around the arena.
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const PULSE := Color("ce96ff")
const HULL := Color("4af1d0")
const DANGER := Color("ff5379")
const TRACK := Color("302859")
const RULE := Color("402b7a")
const GLYPHS := {
	"shield": ["1001001","1111111","1000001","1000001","1100011","0110110","0011100"],
	"bolt": ["0001110","0011100","0111000","1111111","0001110","0011100","0110000"],
	"target": ["0011100","0101010","1000001","1101011","1000001","0101010","0011100"],
	"bit": ["0011100","0110110","1100011","1001001","1100011","0110110","0011100"],
}

static func icon(canvas: CanvasItem, key: String, origin: Vector2, tint: Color) -> void:
	var rows: Array = GLYPHS[key]
	for y in range(7):
		for x in range(7):
			if rows[y][x] == "1":
				canvas.draw_rect(Rect2(origin + Vector2(x, y)*3, Vector2(3, 3)), tint)

static func score(canvas: Label, points: int, rush_time: String = "") -> void:
	var mid := canvas.size.x / 2
	Arcade.centered(canvas, "SCORE" if rush_time.is_empty() else "TIME", Vector2(mid, 20), 3, Arcade.CYAN)
	for side: int in [-1, 1]:
		for i in range(3):
			var length := 54 - i * 9
			var x := mid + side * (57 + i * 2)
			canvas.draw_rect(Rect2(x - (length if side < 0 else 0), 11 + 7*i, length, 4),
				[Arcade.CYAN, Color("7653ff"), Color("ff419a")][i])
	Arcade.line(canvas, "%08d" % points if rush_time.is_empty() else rush_time, Vector2(mid, 60), canvas.size.x, Arcade.GOLD, 4)

static func caption(canvas: Label, symbol: String, tint: Color) -> void:
	icon(canvas, symbol, Vector2(0, 1), tint)
	PixelType.word(canvas, canvas.text.to_upper(), Vector2(33, 5), 2, tint)

# Each cell has a dark trough and a lit top edge. The last cell is proportional
# so a small hit, a nearly charged Pulse and a sliver of boss HP remain visible.
static func segments(canvas: CanvasItem, rect: Rect2, ratio: float, count: int, tint: Color) -> void:
	var stride := rect.size.x / count
	var bar_width := stride - 2
	var amount := clampf(ratio, 0, 1) * count
	for i in range(count):
		var cell := Rect2(rect.position + Vector2(i * stride + 1, 0), Vector2(bar_width, rect.size.y))
		canvas.draw_rect(cell, TRACK)
		if amount <= i: continue
		var fraction := minf(amount - i, 1.0)
		cell.size.x = maxf(1, floorf(bar_width * fraction))
		canvas.draw_rect(cell, tint)
		canvas.draw_rect(Rect2(cell.position, Vector2(cell.size.x, 2)), tint.lightened(0.55))
		canvas.draw_rect(Rect2(cell.position + Vector2(0, cell.size.y - 3), Vector2(cell.size.x, 3)), tint.darkened(0.35))

static func meter(bar: ProgressBar, count: int) -> void:
	var tint: Color = bar.get_theme_stylebox("fill").bg_color
	segments(bar, Rect2(Vector2.ZERO, bar.size), bar.ratio, count, tint)

static func boss_meter(bar: ProgressBar) -> void:
	meter(bar, 44)
	var percent := ceili(100.0 * bar.ratio)
	Arcade.centered(bar, "%d%%" % percent, Vector2(bar.size.x + 35, 8), 2, Arcade.WHITE)

static func counter(canvas: Label, y: int, symbol: String, title: String, number: String, tint: Color) -> void:
	icon(canvas, symbol, Vector2(0, y-10), tint)
	PixelType.word(canvas, title, Vector2(33, y-7), 2, Arcade.WHITE)
	var pixel := 3 if number.length() <= 6 else 2
	Arcade.centered(canvas, number, Vector2(canvas.size.x-number.length()*3*pixel, y), pixel, tint)

static func grid(canvas: Control) -> void:
	var horizon := canvas.size.y - 28
	var mid := canvas.size.x / 2
	for i in range(-8, 9):
		var reach := minf(1, (mid / maxi(1, absi(i)) - 16) / 36)
		var start := Vector2(mid + i * 16, horizon)
		canvas.draw_line(start, start + Vector2(i * 36, 28) * reach, RULE, 2)
	for z: int in [0, 4, 11, 23]:
		var tint := Color("b744eb").lerp(RULE, z / 23.0)
		canvas.draw_rect(Rect2(0, horizon + z, canvas.size.x, 2), tint)

static func frame(canvas: Control, accent: Color, rail: int) -> void:
	var center := Vector2(408,448)
	canvas.draw_rect(Rect2(21,61,774,774), RULE, false, 2)
	for i in range(4):
		var outward := Vector2.DOWN.rotated(i * PI/2).round()
		var along := outward.orthogonal()
		var edge := center + outward * 387
		for side: int in [-1,1]:
			var corner := edge + along * side * 387
			canvas.draw_line(corner, corner - along * side * 30, accent, 4)
		if i == rail:
			canvas.draw_line(edge - along*60, edge + along*60, accent, 4)
