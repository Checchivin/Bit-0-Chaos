class_name PilotDisplay
extends Control

const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const Art := preload("res://scripts/ui/hud_art.gd")
const TRACKS: Array[String] = ["Hull", "Weapons", "Chaos Core"]
const BOSS_ADVICE: Dictionary = {
	8: "Dodge the marked paths.\nHit the open core, then clear escorts.",
	9: "Follow the clear gap.\nPulse stops beams and opens the core.",
	10: "Break both weapon pods\nto expose the core.",
	11: "Move through the formation gaps.\nUse Pulse to interrupt attacks.",
}


var mode: String = ""
var profile: Profile
var part: int = 0
var boss: int = 8
var boss_era: int = -1
var briefing: bool
var wave: int
var receipt: String
var preview_clock := 0.0
const EraReveal := preload("res://scripts/ui/era_reveal.gd")
var reveal: EraReveal
var detail: String = ""
var status: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if not visible or mode not in ["boss","rush"] or profile.settings.reduced_effects: return
	preview_clock += minf(delta, 0.05)
	queue_redraw()

func _draw() -> void:
	if profile == null or mode.is_empty():
		return
	var era: int = profile.display_era()
	var accent: Color = Visuals.accent(era)
	if mode == "hangar":
		draw_hangar(era, accent)
		return
	if mode == "rush":
		draw_rush(boss_era)
		return
	if mode == "boss":
		draw_boss(boss_era if boss_era>=0 else era)
		return
	if mode=="reveal" and reveal!=null: reveal.paint(self)

func draw_hangar(era: int, accent: Color) -> void:
	if wave > 0:
		var headline := "WAVE %03d CLEAR" % wave
		if not receipt.is_empty(): headline += "   ·   " + receipt.to_upper()
		Arcade.line(self, headline, Vector2(550, 27), 990, Arcade.GOLD, 3)
	var left := 279
	var right := 792
	var latest := profile.highest_era
	var next := latest + 1
	Arcade.line(self, "%06d BITS" % profile.bits, Vector2(left, 166), 440, Arcade.GOLD, 3)
	if next < Rules.DATA.available_eras:
		var ranks := Rules.progress(profile.levels)
		var needed := int(Rules.DATA.era_thresholds[next])
		var boss := int(Rules.DATA.era_wave_thresholds[next])
		var beaten := profile.completed_boss_wave >= boss
		Arcade.centered(self, "NEXT  " + str(Rules.DATA.era_names[next]).to_upper(), Vector2(left, 204), 2, Arcade.CYAN)
		Arcade.centered(self, "%d / %d CONTRIBUTING RANKS" % [ranks, needed], Vector2(left, 233), 2, Arcade.GOLD if ranks >= needed else Arcade.WHITE)
		Art.segments(self, Rect2(99, 254, 360, 10), float(ranks) / needed, 24, Arcade.GOLD if ranks >= needed else Arcade.CYAN)
		Arcade.centered(self, "REGULAR RUN  WAVE %d BOSS  %s" % [boss, "CLEARED" if beaten else "NEEDED"], Vector2(left, 288), 2, Arcade.GOLD if beaten else Arcade.WHITE)
	else:
		Arcade.centered(self, "ALL SEVEN ERAS EARNED", Vector2(left, 228), 2, Arcade.CYAN)
		Arcade.centered(self, "COMBAT UPGRADES AVAILABLE", Vector2(left, 270), 2, Arcade.WHITE)
	draw_rect(Rect2(90, 318, 378, 2), Color("59409a"))
	draw_rect(Rect2(90, 606, 378, 2), Color("59409a"))
	if not status.is_empty():
		Arcade.line(self, status.to_upper(), Vector2(550, 742), 980, Arcade.GOLD)
	Arcade.centered(self, str(Rules.DATA.era_names[era]).to_upper(), Vector2(right, 166), 3, accent)
	if era != latest:
		Arcade.centered(self, "LATEST  " + str(Rules.DATA.era_names[latest]).to_upper(), Vector2(right, 200), 2, Arcade.CYAN)
	var center := Vector2(right, 365)
	for i in range(-5, 6):
		var offset := i * 28
		draw_rect(Rect2(right + offset, 225, 1, 281), Color("33225b"))
		draw_rect(Rect2(right - 140, 365 + offset, 281, 1), Color("33225b"))
	for dx: int in [-1, 1]:
		for dy: int in [-1, 1]:
			var point := center + Vector2(dx, dy)*140
			draw_line(point, point - Vector2(dx*25, 0), Arcade.CYAN, 3)
			draw_line(point, point - Vector2(0, dy*25), Arcade.CYAN, 3)
	Visuals.draw_ship(self, center, 9, era, profile.levels)
	var source: Vector2 = center + [Vector2(27, -32), Vector2(-61, -7), Vector2(7, 61)][part]
	var inset := Rect2(904, 411, 108, 108)
	draw_line(source, inset.get_center(), Arcade.GOLD, 2)
	draw_rect(Rect2(source - Vector2(4, 4), Vector2(8, 8)), Arcade.GOLD, false, 2)
	draw_rect(inset, Arcade.SHADOW)
	draw_rect(inset, Arcade.GOLD, false, 2)
	var layer := Visuals.ship_preview(era, part, int(profile.levels[part]))
	var crop: Rect2 = [Rect2(11, 9, 12, 12), Rect2(3, 9, 12, 12), Rect2(10, 14, 12, 12)][part]
	if era < 2:
		crop = [Rect2(10, 8, 12, 12), Rect2(10, 0, 12, 12) if profile.levels[1] == 0 else Rect2(2, 6, 12, 12), Rect2(10, 20, 12, 12)][part]
	var ratio := layer.region.size.x / 32.0
	draw_texture_rect_region(layer.atlas, inset, Rect2(layer.region.position + crop.position * ratio, crop.size * ratio))
	var y := 551
	for row in detail.to_upper().split("\n"):
		var lines := row.split("  ·  ") if row.length() > 40 else PackedStringArray([row])
		for text in lines:
			Arcade.line(self, text, Vector2(right, y), 510, Arcade.GOLD if y == 551 else Arcade.WHITE)
			y += 28

func draw_rush(era: int) -> void:
	var elapsed := 0.0 if profile.settings.reduced_effects else preview_clock
	var tint := Visuals.accent(era)
	Arcade.centered(self,"4 BOSSES   ·   1 HULL",Vector2(790,197),3,Arcade.GOLD)
	for index in range(Rules.RUSH_ORDER.size()):
		var kind := Rules.RUSH_ORDER[index]
		var center := Vector2(667+246*(index%2),314+194*(index/2))
		var bob := roundf(4*sin(elapsed*2+index)) if elapsed>0 else 0.0
		var at := center+Vector2(0,bob-5)
		var pose := Visuals.boss_pose(kind,"idle",1,era,elapsed)
		var texture := Visuals.preview(era,Visuals.ENEMY_ART[kind],pose)
		draw_circle(center,81,Color(Arcade.SHADOW,0.6))
		for side: int in [-1,1]:
			for edge: int in [-1,1]:
				var corner := center+Vector2(side*98,edge*76)
				draw_line(corner,corner-Vector2(side*21,0),tint,3)
				draw_line(corner,corner-Vector2(0,edge*14),tint,3)
		draw_texture_rect(texture,Rect2(at-Vector2(84,84),Vector2(168,168)),false)
		draw_components(at,era,elapsed,kind,1.75)
		Arcade.centered(self,"%02d"%(index+1),center+Vector2(-72,-62),2,Arcade.GOLD)
		Arcade.centered(self,Rules.ENEMY_NAMES[kind].to_upper(),center+Vector2(0,93),2,Arcade.WHITE)
	Arcade.centered(self,"HULL AND PULSE COOLDOWN CARRY OVER",Vector2(790,659),2,tint)
	Arcade.centered(self,"DEFEAT ALL FOUR IN ONE RUN",Vector2(790,687),2,Arcade.WHITE)

func draw_boss(era: int) -> void:
	var center := Vector2(550, 350) if briefing else Vector2(790, 412)
	var tint := Color("ff547e") if briefing else Arcade.CYAN
	var elapsed := 0.0 if profile.settings.reduced_effects else preview_clock
	if briefing:
		Arcade.centered(self, "BOSS ENCOUNTER  ·  WAVE %03d" % wave, Vector2(550, 30), 2, Arcade.GOLD)
		if not status.is_empty():
			Arcade.line(self, status.to_upper(), Vector2(550, 615), 700, Arcade.CYAN)
	else:
		Arcade.centered(self, Rules.ENEMY_NAMES[boss].to_upper(), Vector2(center.x, 197), 3, Arcade.GOLD)
	# The display uses only the portrait atlas. Never create a live combat actor.
	draw_target(center, tint, elapsed)
	var pose := Visuals.boss_pose(boss, "idle", 1, era, elapsed)
	var portrait := Visuals.preview(era, Visuals.ENEMY_ART[boss], pose)
	var ship_center := center + Vector2(0, roundf(sin(elapsed * 2.0) * 5))
	draw_texture_rect(portrait, Rect2(ship_center - Vector2(192, 192), Vector2(384, 384)), false)
	draw_components(ship_center, era, elapsed, boss, 4)
	if boss == 10: draw_pod_labels(ship_center)
	var advice: String = BOSS_ADVICE[boss]
	var lines := Arcade.wrap_copy(advice.replace("\n", " ") if briefing else advice, 820 if briefing else 470)
	for i in range(lines.size()):
		Arcade.centered(self, lines[i], Vector2(center.x, (564 if briefing else 648) + i * 26), 2, Arcade.WHITE)

func draw_target(center: Vector2, tint: Color, elapsed: float) -> void:
	for i in range(4):
		draw_circle(center, 170 - i * 32, Color(tint, 0.035))
	for i in range(48):
		var angle := TAU * i / 48 + elapsed * 0.12
		var radial := Vector2.from_angle(angle)
		var major := i % 6 == 0
		draw_line(center + radial * (154 if major else 163), center + radial * 169,
			Color(tint, 0.68 if major else 0.28), 4 if major else 2)
	for side: int in [-1, 1]:
		for edge: int in [-1, 1]:
			var at := center + Vector2(side * 194, edge * 166)
			draw_line(at, at - Vector2(side * 30, 0), tint, 4)
			draw_line(at, at - Vector2(0, edge * 18), tint, 4)
		if briefing:
			for step in range(7):
				var point := center + Vector2(side * (252 + step * 24), 0)
				var alpha := 0.7 - step * 0.08
				for row in range(-3, 4):
					draw_rect(Rect2(point + Vector2(row * 3, row * 5), Vector2(14, 5)), Color(tint, alpha))

# The atlas contains the hull. Combat normally draws these components separately.
# Use the same 96-unit coordinates and part offsets, without simulating attacks.
func draw_components(center: Vector2, era: int, elapsed: float, kind: int, zoom: float) -> void:
	var ink := Visuals.threat(era)
	var light := ink.lightened(0.5)
	draw_set_transform(center, 0, Vector2(zoom, zoom))
	match kind:
		8:
			draw_swarm_core(self,era)
		9:
			var diamond := PackedVector2Array([Vector2(0,-9),Vector2(9,0),Vector2(0,9),Vector2(-9,0),Vector2(0,-9)])
			draw_colored_polygon(diamond, Arcade.SHADOW)
			draw_polyline(diamond, ink, 2)
			draw_line(Vector2(-5,-5), Vector2(5,5), light, 2)
		10:
			var cannon: Vector2 = ScrapColossus.OFFSETS[0]
			var lance: Vector2 = ScrapColossus.OFFSETS[1]
			var core: Vector2 = ScrapColossus.OFFSETS[2]
			var casing := Rect2(cannon - Vector2(10,14), Vector2(20,28))
			draw_rect(casing, Arcade.SHADOW)
			draw_rect(casing, ink, false, 2)
			for side in [-5, 5]:
				draw_rect(Rect2(cannon + Vector2(side-2, -8), Vector2(4,24)), ink)
				draw_rect(Rect2(cannon + Vector2(side-2, 12), Vector2(4,4)), light)
			var blade := PackedVector2Array([lance+Vector2.UP*15,lance+Vector2.RIGHT*10,lance+Vector2.DOWN*15,lance+Vector2.LEFT*10,lance+Vector2.UP*15])
			draw_colored_polygon(blade, Arcade.SHADOW)
			draw_polyline(blade, ink, 2)
			draw_line(lance-Vector2(0,10), lance+Vector2(0,12), light, 3)
			var shield := Rect2(core - Vector2(8,9), Vector2(16,18))
			draw_rect(shield, Arcade.SHADOW)
			draw_rect(shield, ink, false, 2)
			for y in [-4, 0, 4]:
				draw_line(core + Vector2(-6,y-2), core + Vector2(6,y+2), light, 1)
		11:
			draw_circle(Vector2.ZERO, 7, ink)
			draw_circle(Vector2.ZERO, 4, light)
			draw_circle(Vector2.from_angle(elapsed * 0.6) * 21, 3, ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

static func draw_swarm_core(canvas: CanvasItem, era: int) -> void:
	canvas.draw_rect(Rect2(-8, -4, 16, 16), Arcade.SHADOW)
	canvas.draw_rect(Rect2(-8, -4, 16, 16), Visuals.accent(era), false, 2)
	canvas.draw_line(Vector2(-6, -2), Vector2(6, 10), Visuals.accent(era), 2)

func draw_pod_labels(center: Vector2) -> void:
	var labels := ["CANNON POD", "LANCE POD", "SHIELDED CORE"]
	var positions := [Vector2(-145, 144), Vector2(145, 144), Vector2(0, -147)]
	for i in range(3):
		var target: Vector2 = center + ScrapColossus.OFFSETS[i] * 4 + Vector2(0, -40 if i == 2 else 64)
		var anchor: Vector2 = center + positions[i]
		var size := Vector2(labels[i].length() * 12 + 16, 26)
		draw_line(target, anchor, Arcade.GOLD, 2)
		draw_rect(Rect2(target - Vector2(3, 3), Vector2(6, 6)), Arcade.GOLD)
		draw_rect(Rect2(anchor - size / 2, size), Arcade.SHADOW)
		Arcade.centered(self, labels[i], anchor, 2, Arcade.GOLD)
