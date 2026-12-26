extends RefCounted
## Single-stroke lettering and drifting rocks for the first two cabinets.
const LETTERS := {
	"B": [[0,0, 6,0, 8,2, 8,4, 6,6, 0,6], [6,6, 8,8, 8,10, 6,12, 0,12, 0,0]],
	"I": [[0,0, 8,0], [4,0, 4,12], [0,12, 8,12]],
	"T": [[0,0, 8,0], [4,0, 4,12]],
	"-": [[1,6, 7,6]],
	"O": [[2,0, 6,0, 8,2, 8,10, 6,12, 2,12, 0,10, 0,2, 2,0]],
	"C": [[8,2, 6,0, 2,0, 0,2, 0,10, 2,12, 6,12, 8,10]],
	"H": [[0,0, 0,12], [0,6, 8,6], [8,0, 8,12]],
	"A": [[0,12, 0,5, 4,0, 8,5, 8,12], [0,7, 8,7]],
	"S": [[8,2, 6,0, 2,0, 0,2, 0,4, 2,6, 6,6, 8,8, 8,10, 6,12, 2,12, 0,10]]
}

static func logo(canvas: Object, era: int) -> void:
	var accent := Visuals.accent(era)
	for row in range(2):
		var word := "BIT-O" if row == 0 else "CHAOS"
		var unit := Vector2(8, 6) if row == 0 else Vector2(12, 9)
		var tint := accent if row == 0 else Visuals.threat(era)
		for i in range(word.length()):
			var start := Vector2(550 + (i * 11 - 26) * unit.x, 105 if row == 0 else 207)
			for path: Array in LETTERS[word[i]]:
				for j in range(2, path.size(), 2):
					var a := start + Vector2(path[j-2], path[j-1]) * unit
					var b := start + Vector2(path[j], path[j+1]) * unit
					canvas.draw_line(a, b, tint, 4 + row)
	for side: int in [-1, 1]:
		for i in range(3):
			var at := Vector2(550 + side * 242, 120 + 18 * i)
			canvas.draw_line(at, at + Vector2(side * (115 - i * 27), 0), accent, 3)

static func rocks(canvas: Object, time: float, tint: Color, small: bool = false) -> void:
	var field := [Vector3(107,228,60), Vector3(967,141,35), Vector3(982,492,72),
			Vector3(192,649,46), Vector3(866,754,22), Vector3(55,485,18)]
	if small: field = [Vector3(65,727,37), Vector3(215,670,18), Vector3(188,790,26)]
	for i in range(field.size()):
		var rock: Vector3 = field[i]
		var center := Vector2(rock.x,rock.y) + Vector2.from_angle(time * 0.24 + i) * 9
		var previous := Vector2.ZERO
		for j in range(13):
			var radius := rock.z * (0.8 + 0.2 * sin(i * 9 + (j % 12) * 17))
			var point := center + Vector2.from_angle(j * TAU / 12 + time * 0.08 + i) * radius
			if j > 0: canvas.draw_line(previous, point, Color(tint,0.62), 2)
			previous = point
