class_name PilotDisplay
extends Control

const TRACKS: Array[String] = ["Hull", "Weapons", "Chaos Core"]
const BOSS_ADVICE: Dictionary = {
	8: "Dodge the marked paths. Hit the open core, then clear the escorts.",
	9: "Follow the clear gap. Pulse interrupts beams and opens the core.",
	10: "Break both weapon pods to expose the core.",
	11: "Move through the formation gaps. Use Pulse to interrupt attacks.",
}
const FRAME := Rect2(552, 138, 500, 584)

var mode: String = ""
var profile: Profile
var part: int = 0
var boss: int = 8
var name_boss: bool = true
var reveal_from: int = 0
var reveal_to: int = 0
var before_levels: Array = []
var detail: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func caption(at: Vector2, value: String, color: Color, font_size: int = 17) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func reticle(center: Vector2, radius: float, color: Color) -> void:
	for i: int in range(4):
		var angle: float = i * PI / 2
		var direction := Vector2.from_angle(angle)
		draw_arc(center, radius, angle + 0.14, angle + 1.42, 24, Color(color, 0.24), 1.0)
		var edge: Vector2 = center + direction * radius
		draw_line(edge - direction.orthogonal() * 12, edge + direction.orthogonal() * 12, color, 2.0)

func _draw() -> void:
	if profile == null or mode.is_empty():
		return
	var era: int = profile.display_era()
	var accent: Color = Visuals.accent(era)
	draw_rect(FRAME, Visuals.background(era).lerp(Visuals.panel(era), 0.45))
	draw_rect(FRAME, Color(accent, 0.35), false, 1)
	draw_line(FRAME.position, FRAME.position + Vector2(100, 0), accent, 3)
	match mode:
		"hangar":
			draw_hangar(era, accent)
		"boss":
			draw_boss(era, accent)
		"reveal":
			draw_reveal(accent)

func draw_hangar(era: int, accent: Color) -> void:
	PixelType.word(self,"YOUR SHIP",Vector2(580, 163),2,accent)
	var center := Vector2(802, 368)
	reticle(center, 156, accent)
	Visuals.draw_ship(self, center, 10, era, profile.levels)
	var source: Vector2 = center + [Vector2(30, -36), Vector2(-68, -8), Vector2(8, 68)][part]
	var inset := Rect2(863, 449, 144, 144)
	draw_line(source, Vector2(inset.position.x, inset.get_center().y), accent, 1)
	draw_rect(Rect2(source - Vector2(4, 4), Vector2(8, 8)), accent, false, 2)
	draw_rect(inset, Visuals.background(era))
	draw_rect(inset, accent, false, 1)
	var family: String = Visuals.SHIP_LAYERS[part]
	var layer: Texture2D = Visuals.component(era, family, int(profile.levels[part])).get_frame_texture("idle", 0)
	var crop: Rect2 = [Rect2(11, 9, 12, 12), Rect2(3, 9, 12, 12), Rect2(10, 14, 12, 12)][part]
	draw_texture_rect_region(layer, inset, crop)
	var y: float = 603
	for line: String in detail.split("\n"):
		caption(Vector2(580, y), line, Color("e6edf5"), 17)
		y += 23

func draw_boss(era: int, accent: Color) -> void:
	var center := Vector2(802, 405)
	reticle(center, 158, accent)
	var texture: Texture2D = Visuals.enemy_portrait(era, boss)
	draw_texture_rect(texture, Rect2(center - Vector2(144, 144), Vector2(288, 288)), false)
	if name_boss: caption(Vector2(580, 180), Rules.ENEMY_NAMES[boss], accent, 24)
	if boss == 10:
		var labels: Array[String] = ["Cannon pod", "Lance pod", "Shielded core"]
		var anchors: Array[Vector2] = [Vector2(592, 511), Vector2(922, 511), Vector2(753, 590)]
		for index: int in range(labels.size()):
			var target: Vector2 = center + ScrapColossus.OFFSETS[index] * 3
			var anchor: Vector2 = anchors[index]
			draw_line(target, anchor + Vector2(0, -7), accent, 1)
			draw_circle(target, 4, accent, false, 2)
			caption(anchor, labels[index], Color("e6edf5"), 15)

func draw_reveal(accent: Color) -> void:
	PixelType.word(self,"YOUR SHIP EVOLVES",Vector2(580, 163),2,accent)
	for index: int in range(2):
		var era: int = reveal_from if index == 0 else reveal_to
		var levels: Array = before_levels if index == 0 else profile.levels
		var center := Vector2(680 + index * 244, 396)
		reticle(center, 103, Visuals.accent(era))
		Visuals.draw_ship(self, center, 7, era, levels)
		caption(center + Vector2(-92, 143), str(Rules.DATA.era_names[era]), Visuals.accent(era))
	draw_line(Vector2(790, 396), Vector2(814, 396), accent, 2)
	draw_line(Vector2(814, 396), Vector2(807, 390), accent, 2)
	draw_line(Vector2(814, 396), Vector2(807, 402), accent, 2)
