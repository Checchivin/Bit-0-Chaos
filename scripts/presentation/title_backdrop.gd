extends RefCounted
## Build the static cabinet art once at quarter resolution. No gameplay RNG.
const WIDTH := 275
const HEIGHT := 215
const HORIZON := 185
const NIGHT := Color("070620")
const LETTERS := {
	"B": ["########.","#########","###...###","###...###","########.","###...###","###...###","#########","########."],
	"I": ["#####","#####",".###.",".###.",".###.",".###.",".###.","#####","#####"],
	"T": ["#########","#########","...###...","...###...","...###...","...###...","...###...","...###...","...###..."],
	"-": [".....",".....",".....","#####","#####","#####",".....",".....","....."],
	"O": ["..#####..",".#######.","###...###","###...###","###...###","###...###","###...###",".#######.","..#####.."],
	"C": ["..#######",".########","###......","###......","###......","###......","###......",".########","..#######"],
	"H": ["###...###","###...###","###...###","#########","#########","###...###","###...###","###...###","###...###"],
	"A": ["..#####..",".#######.","###...###","###...###","#########","#########","###...###","###...###","###...###"],
	"S": [".########","#########","###......","########.",".########","......###","......###","#########","########."],
}

static func build(detail: int, logo: bool = true, era: int = 4) -> Texture2D:
	var art := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	art.fill(NIGHT)
	if detail > 0 and era >= 2:
		landscape(art, mini(detail, 1) if era < 4 else detail, era)
	if not logo: return ImageTexture.create_from_image(art)
	# Swept wings behind the chrome lettering.
	for side: int in [-1, 1]:
		for stripe: int in range(4):
			var length := 38 - stripe * 7
			for dy: int in range(3):
				var x := 137 + side * (45 + length - dy)
				art.fill_rect(Rect2i(x - (length if side > 0 else 0), 25 + stripe * 5 + dy, length, 1),
					[Color("64faff"), Color("389bff"), Color("7544ed"), Color("fe42a7")][stripe])
	marquee(art, "BIT-O", 23, 2, ["ffffff","acfaff","5bddff","2276dd","67efff","ffffff"], Color("3548bd"))
	marquee(art, "CHAOS", 44, 3, ["fffbc8","ffe758","ffb52a","ff762a","ff4160","ff8b5e"], Color("bd145a"))
	return ImageTexture.create_from_image(art)

static func marquee(art: Image, word: String, top: int, scale: int, palette: Array, depth: Color) -> void:
	var width := -1
	for c in word:
		width += LETTERS[c][0].length() + 1
	var height := 9 * scale
	var mask := Image.create_empty(WIDTH, height + 2, false, Image.FORMAT_RGBA8)
	var start := (WIDTH - width * scale) / 2
	for c in word:
		for y in range(height):
			var row: String = LETTERS[c][y / scale]
			for x in range(row.length()):
				if row[x] == "#":
					var skew := (height / 2 - y + 2) >> 2
					mask.fill_rect(Rect2i(start + x * scale + skew, y + 1, scale, 1), Color.WHITE)
		start += (LETTERS[c][0].length() + 1) * scale
	# Solid outline, extruded lower edge, then stepped highlights on the face.
	for layer in range(3):
		for y in range(height):
			var band := mini(5, y * 6 / height)
			var color := Color(palette[band])
			for x in range(1, WIDTH - 1):
				if mask.get_pixel(x, y + 1).a == 0: continue
				match layer:
					0: art.fill_rect(Rect2i(x - 2, top + y - 2, 5, scale + 6), Color("10062b"))
					1: art.fill_rect(Rect2i(x, top + y, 1, scale + 2), depth)
					2:
						var face := color
						if mask.get_pixel(x, y).a == 0: face = Color("fffee4")
						elif mask.get_pixel(x - 1, y + 1).a == 0: face = color.lightened(0.48)
						elif mask.get_pixel(x + 1, y + 1).a == 0: face = color.lerp(depth, 0.55)
						art.set_pixel(x, top + y, face)

static func landscape(art: Image, detail: int, era: int) -> void:
	var sun := Vector2(231, 134)
	for y in range(HORIZON):
		var sky := NIGHT.lerp(Color("31145f"), smoothstep(48, 165, y))
		sky = sky.lerp(Color("ed439a"), smoothstep(120, HORIZON, y))
		if era == 2: sky = NIGHT if y < 140 else Color("251242")
		if era == 5: sky = NIGHT.lerp(Color("119586"), smoothstep(55, 191, y))
		if era == 6: sky = NIGHT.lerp(Color("993bbd"), smoothstep(74, 184, y))
		for x in range(WIDTH):
			var distance := sun.distance_to(Vector2(x, y))
			var tint := sky.lerp(Color("fb3580"), 0.48 * (1.0 - smoothstep(10, 54, distance)))
			if era == 2: tint = sky
			if era == 6 and absf(distance - 30) < 0.5: tint = Color("fff0aa")
			if distance < 24 and (y < 130 or (y - 130) % 5 > (y - 130) / 10):
				tint = Color("ffed8c").lerp(Color("ff307d"), (y - 110.0) / 41.0)
				if era == 2: tint = Color("f5ae52")
				if era == 5: tint = Color("a9ffdf").lerp(Color("26e5ed"), (y-110)/48.0)
			art.set_pixel(x, y, tint)
	# Two ridgelines, lit along the sunward slopes.
	for layer in range(1 if era == 2 else 2):
		var shade := Color("501c86") if layer == 0 else Color("160f42")
		var light := Color("be43b0") if layer == 0 else Color("5534a7")
		for x in range(WIDTH):
			var slope := sin(x * 0.15 + layer * 3) * 7 + sin(x * 0.32) * 3 + sin(x * 1.5)
			var rise := (53 - layer * 14 + slope) * pow(absf(x - 137.0) / 137.0, 1.65)
			var peak := HORIZON - 3 - int(rise)
			if era == 2: peak = 180 - 6 * int(rise / 6)
			art.fill_rect(Rect2i(x, peak, 1, HORIZON - peak), shade)
			if detail == 2:
				for d in range(mini(12, HORIZON - peak)):
					var ridge := sin((x + d * 0.65) * 0.65) + sin(x + d * 0.5)
					if d == 0 or ridge > d * 0.15:
						art.set_pixel(x, peak + d, light.lerp(shade, d / 12.0))
	# Keep the center dark behind the action list.
	for y in range(86, HORIZON):
		for x in range(WIDTH):
			var fade := 1.0 - smoothstep(25, 100, absf(x - 137.0))
			art.set_pixel(x, y, art.get_pixel(x, y).lerp(NIGHT, 0.95 * fade * smoothstep(86, 140, y)))

# Smaller chrome headings use the full pixel alphabet so pilot names and
# confirmation prompts can use the same winged lettering as the logo.
static func heading(value: String, warm: bool, compact: bool = false) -> Texture2D:
	var art := Image.create_empty(550, 60, false, Image.FORMAT_RGBA8)
	var pitch := mini(5, (270 if compact else 370) / (value.length() * 6 - 1))
	var width := (value.length() * 6 - 1) * pitch
	var top := (55 - pitch * 7) / 2
	var colors := ["ffffff","c6ffff","65ebff","358bef","2868d9","55d6ff","b4ffff"]
	if warm: colors = ["ffffcf","ffe458","ffbb36","ff932c","ff623b","ff4962","ff9371"]
	for side: int in [-1, 1]:
		for stripe in range(4):
			var length := (35 - stripe * 7) if compact and width > 200 else (56 - stripe * 10)
			var tint := Color(["64faff","389bff","7544ed","fe42a7"][stripe])
			var x := 275 + side * (width/2 + 16)
			for dy in range(4):
				art.fill_rect(Rect2i(x - (length if side < 0 else 0) - dy * side, 14 + stripe*8 + dy, length, 1), tint)
	for layer in [1, 0]:
		for index in range(value.length()):
			var glyph: Array = PixelType.GLYPHS[value[index]]
			for y in range(pitch * 7):
				var row := y / pitch
				var tint := Color(colors[row]) if layer == 0 else Color("ac195b" if warm else "40239b")
				for x in range(5):
					if glyph[row][x] != "1": continue
					var px := 275 - width/2 + (index * 6 + x) * pitch + (pitch * 3 - y)/5
					art.fill_rect(Rect2i(px, top + y, pitch + (1 if pitch >= 4 else 0), 1 + layer * pitch), tint)
	return ImageTexture.create_from_image(art)
