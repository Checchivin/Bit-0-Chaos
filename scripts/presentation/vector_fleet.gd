extends RefCounted
## Original stroke drawings in the same local space as the pixel-era art.
## Cache the two poses as a sheet so normal animation, pivots and clocks apply.

const WHITE := "#ebf5e8"
const CYAN := "#4ce2d0"
const AMBER := "#f49f57"
const BOSSES := ["swarm_mother", "prism_warden", "scrap_colossus", "chaos_engine"]

static func sheet(family: String, era: int, resolution: int = 1) -> ImageTexture:
	var size := 96 if family in BOSSES else 32
	var content := ""
	for pose in range(2):
		var paths := drawing(family, pose, era)
		if paths.is_empty(): return null
		content += '<g transform="translate(%d 0)">%s</g>' % [size * pose, paths]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" fill="none" stroke-linejoin="round" stroke-linecap="round">%s</svg>' % [size*2, size, content]
	var image := Image.new()
	if image.load_svg_from_string(svg, resolution) != OK:
		push_error("Could not draw " + family)
		return null
	return ImageTexture.create_from_image(image)

static func stroke(path: String, ink: String = WHITE, weight: float = 1.55) -> String:
	if path.is_empty(): return ""
	return '<path d="%s" stroke="%s" stroke-width="%s"/>' % [path, ink, weight]

static func drawing(family: String, pose: int, era: int) -> String:
	var track := family.get_slice("_", 0)
	if track in ["player", "weapon", "engine"]:
		return ship(track, family.get_slice("_", 1).to_int(), pose, era)
	if family in BOSSES: return boss(family, pose, era)
	var hull := ""
	var detail := ""
	match family:
		"drone": # Fault's loose key seats just before its shot.
			hull = "M5 10H13L15 8H19V23H13V19H8V15H5Z"
			detail = "M23 6H27V12H23Z" if pose == 0 else "M22 15H26V21H22Z"
			if era: detail += " M10 12H16V16H13"
		"diver": # Shunt unfolds vertically into a dive.
			hull = "M21 8H10L7 11V21L10 24H21L17 20H12V12H17Z" if pose == 0 else "M20 4L8 10V21L17 28L15 21L12 19V13Z"
			detail = "M23 13L27 16L23 19Z" if pose == 0 else "M23 16L26 19L23 24Z"
			if era: detail += " M5 13V19"
		"weaver":
			hull = "M14 7H18V25H14Z"
			detail = "M5 11L10 9V21L5 19Z M22 11L27 13V21L22 23Z" if pose == 0 else "M5 15L10 13V25L5 23Z M22 7L27 9V17L22 19Z"
			if era: detail += " M16 12V18"
		"guardian":
			hull = "M4 13L10 8H22L28 13V19L22 24H10L4 19Z"
			detail = "M10 16L16 11L22 16L16 21Z" if pose == 0 else "M12 12H20V20H12Z"
			if era: detail += " M2 12V20 M30 12V20"
		"splitter":
			hull = "M14 6H9L4 14L14 25Z M18 6H23L28 14L18 25Z"
			detail = "M7 14H11 M21 14H25" if pose == 0 else "M9 11V16 M23 11V16"
			if era: detail += " M16 10V19"
		"fragment":
			hull = "M9 16L16 10L23 16L16 22Z" if pose == 0 else "M11 11H21V21H11Z"
			if era: detail = "M14 16H18"
		"lancer":
			hull = "M4 6L13 11L16 7L19 11L28 6L22 17L16 21L10 17Z"
			detail = "M16 13V27" if pose == 0 else "M16 13V24"
			if era: detail += " M10 9L12 14 M22 9L20 14"
		_: return ""
	return stroke(hull) + stroke(detail, AMBER if era else WHITE)

static func ship(track: String, tier: int, pose: int, era: int) -> String:
	var ink := CYAN if era else WHITE
	var hull := ""
	var detail := ""
	match track:
		"player":
			hull = "M16 4L5 25L16 21L27 25Z"
			if tier >= 1: hull += " M9 17L4 15L5 25 M23 17L28 15L27 25"
			if tier >= 2: detail += " M11 19L16 16L21 19"
			if tier >= 3: hull += " M4 15L2 22L5 25 M28 15L30 22L27 25"
			if tier >= 4: detail += " M6 20L8 22 M26 20L24 22"
			if era: detail += " M16 9L13 15L16 13L19 15Z"
		"weapon":
			if tier == 0 or tier >= 3: hull = "M16 4V2"
			if tier >= 1: detail = "M9 16V10 M23 16V10"
			if tier >= 2: detail += " M6 15V8 M26 15V8"
			if tier >= 4: hull += " M4 13V7H7 M28 13V7H25"
		"engine":
			var tip := 30 if pose == 0 else 27
			if tier == 0:
				detail = "M13 23L16 %dL19 23" % tip
			else:
				detail = "M9 24L12 %dL14 23 M18 23L20 %dL23 24" % [tip,tip]
			if tier >= 2: hull = "M12 21H20"
			if tier >= 3: detail += " M16 24V28"
			if tier >= 4: hull += " M6 26L8 29 M26 26L24 29"
	return stroke(hull) + stroke(detail, ink, 1.35)

static func boss(family: String, pose: int, era: int) -> String:
	# Keep openings for the live cores, orbiting nodes and breakable weapons.
	var hull := ""
	var lights := ""
	match family:
		"swarm_mother":
			hull = "M12 40L30 32L36 23H60L66 32L84 40V62L77 72H68L62 63L56 68H40L34 63L28 72H19L12 62Z M34 63V40L40 34H56L62 40V63 M22 35V22 M74 35V22"
			lights = "M17 61V47L23 42L29 47V61 M67 61V47L73 42L79 47V61"
			if pose: lights += " M19 64H27 M69 64H77"
			if era: lights += " M39 28H57 M17 50H29 M67 50H79"
		"prism_warden":
			hull = "M48 6L90 48L48 90L6 48Z M48 22L74 48L48 74L22 48Z M48 6V22 M6 48H22 M48 74V90 M74 48H90"
			lights = "M48 29L67 48L48 67L29 48Z" if pose == 0 else "M48 33L63 48L48 63L33 48Z"
			if era: lights += " M27 27L35 35 M61 35L69 27 M27 69L35 61 M61 61L69 69"
		"scrap_colossus":
			hull = "M7 43V31L18 23H33L39 18H57L63 23H78L89 31V43H64V68L55 77H41L32 68V43Z M32 43V30H64V43 M36 64H60"
			lights = "M14 37L21 30H27 M69 30H75L82 37 M39 36H57"
			if pose: lights += " M44 70H52"
			if era: lights += " M11 32H17 M79 32H85 M42 23H54"
		"chaos_engine":
			for i in range(6):
				var arm := stroke("M31 14L48 8L65 14L61 21L48 18L35 21Z M48 18V34",WHITE,1.5)
				if era: arm += stroke("M41 14L48 12L55 14",AMBER)
				hull += '<g transform="rotate(%d 48 48)">%s</g>' % [60*i + 5*pose,arm]
			return hull + stroke("M48 34L60 41V55L48 62L36 55V41Z", AMBER if era else WHITE, 1.6)
	return stroke(hull, WHITE, 1.6) + stroke(lights, AMBER if era else WHITE, 1.5)
