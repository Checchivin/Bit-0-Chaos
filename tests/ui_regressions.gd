extends SceneTree

var checks: int = 0
var failures: Array[String] = []

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run_tests")

func buttons_in(container: Node) -> Array[Button]:
	var result: Array[Button] = []
	for child: Node in container.get_children():
		if child is Button:
			result.append(child)
	return result

func run_tests() -> void:
	var game: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.arena.set_physics_process(false)
	game.state = "combat"
	game.arena.active = true
	game.run.kind = "normal"
	game.show_layers()
	game.run.health = 10.25
	game.arena.pulse_timer = 4.25
	game.run.score = 123456789
	game.run.pending = 37
	game.lesson_key = "guardian"
	game.update_hud()
	check(is_equal_approx(game.hull_meter.value, 10.25) and game.hull_value.text.begins_with("10.25 / "), "Hull keeps fractional damage in both the value and meter")
	check(is_equal_approx(game.pulse_meter.max_value - game.pulse_meter.value, 4.25) and game.pulse_value.text == "5s", "Pulse fills continuously while the timer rounds up")
	check(game.flight_value.text.contains("123456789") and game.hud.counters.text.contains("37 unbanked"), "large scores and unbanked Bits remain independent")
	check(game.hud.hull_warning.visible and game.hud.hull_warning.text == "LOW", "low Hull has a persistent warning label")
	check(game.hull_meter.get_theme_stylebox("fill") != game.pulse_meter.get_theme_stylebox("fill"), "Hull and Pulse use independent fill styles")
	check(game.hud.hull_warning.modulate == Visuals.threat(game.profile.display_era()), "low Hull warning is not overwritten by Pulse accent")
	var hull_caption: Rect2 = game.get_node("HUD/FlightPanel/Hull/Caption").get_global_rect()
	var hull_value: Rect2 = game.get_node("HUD/FlightPanel/Hull/HullValue").get_global_rect()
	var pulse_caption: Rect2 = game.get_node("HUD/FlightPanel/Pulse/Caption").get_global_rect()
	var pulse_value: Rect2 = game.get_node("HUD/FlightPanel/Pulse/PulseValue").get_global_rect()
	check(not hull_caption.intersects(hull_value) and not pulse_caption.intersects(pulse_value), "Hull and Pulse text bounds do not overlap")
	check(game.hud.tutorial_art.visible and game.hud.tutorial_art.texture != null, "enemy lesson key resolves its portrait separately from formatted copy")
	game.lesson_key = "move"
	game.update_hud()
	check(not game.hud.tutorial_art.visible and not game.hint.text.is_empty(), "non-enemy lesson keeps text and hides stale portrait")
	game.state = "pause"
	game.update_hud()
	check(not game.hud.tutorial_art.visible and game.hint.text.is_empty(), "paused run hides live lesson presentation")
	game.state = "combat"
	game.run.practice = true
	game.lesson_key = "guardian"
	game.arena.pulse_timer = 0
	game.update_hud()
	check(game.hud.counters.text.contains("No rewards") and not game.hud.counters.text.contains("unbanked"), "practice replaces run rewards with its mode indicator")
	check(game.pulse_meter.ratio == 1.0 and game.pulse_value.text == "Ready", "Pulse is full when ready")
	check(not game.hud.tutorial_art.visible, "practice does not show regular-run teaching portraits")
	game.run.practice = false
	game.lesson_key = "guardian"
	game.lesson_left = 0.01
	game.lesson_queue.clear()
	game._physics_process(0.02)
	game._physics_process(0.02)
	check(game.lesson_key.is_empty() and not game.hud.tutorial_art.visible, "expired lesson clears its portrait")
	game.show_shop(false)
	await process_frame
	var footer_buttons: Array[Button] = buttons_in(game.menu_footer)
	check(game.menu_footer.visible and footer_buttons.size() == 1, "Wave stop owns one fixed footer action")
	if footer_buttons.size() == 1:
		var footer_rect: Rect2 = footer_buttons[0].get_global_rect()
		check(Rect2(Vector2.ZERO, Vector2(1100, 860)).encloses(footer_rect), "Continue action and focus rectangle fit the viewport")
		check(footer_buttons[0].get_parent() == game.menu_footer, "Continue is outside the scrolling content")
	game.profile.levels = [5000, 5000, 5000]
	game.profile.bits = 999999
	game.enter_hangar("title")
	await process_frame
	check(game.menu_footer.visible and game.pilot_art.detail.length() < 700, "large-rank Hangar status stays bounded beside its actions")
	game.queue_free()
	await process_frame
	print("%d UI regression checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
