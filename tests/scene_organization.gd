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

func run_tests() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var game: Control = packed.instantiate()
	check(game.get_node_or_null("GameAudio") is GameAudio, "main scene saves GameAudio")
	check(game.get_node_or_null("Playfield/Viewport") is SubViewport, "main scene saves the isolated playfield viewport")
	check(game.get_node_or_null("Playfield/Viewport/Arena") is Arena, "main scene saves the Arena instance")
	check(game.get_node_or_null("HUD") is FlightHUD, "main scene saves the HUD instance")
	check(game.get_node_or_null("Menu/Shell/ScrollContainer/MenuBox") is VBoxContainer, "main scene saves the menu shell")
	check(game.get_node_or_null("Menu/Shell/Footer") is VBoxContainer, "menu shell saves a fixed action footer")
	check(game.get_node_or_null("Playfield/Viewport/Arena/PlayerShip") is PlayerShip, "arena scene saves the PlayerShip instance")
	check(game.get_node_or_null("Playfield/Viewport/Arena/PlayerShip/Engine") is AnimatedSprite2D, "ship scene saves Engine")
	check(game.get_node_or_null("Playfield/Viewport/Arena/PlayerShip/Hull") is AnimatedSprite2D, "ship scene saves Hull")
	check(game.get_node_or_null("Playfield/Viewport/Arena/PlayerShip/Weapon") is AnimatedSprite2D, "ship scene saves Weapon")
	check(game.get_child_count() == 8, "packed main scene has one permanent composition")
	root.add_child(game)
	await process_frame
	check(game.get_child_count() == 8, "startup does not duplicate permanent root children")
	var enemy: Actor = load("res://scenes/enemy.tscn").instantiate()
	check(enemy.get_node_or_null("Sprite") is AnimatedSprite2D, "packed enemy resolves Sprite before setup")
	enemy.setup(0, 0)
	check(enemy.get_child_count() == 1, "packed enemy setup does not duplicate Sprite")
	var direct: Actor = Actor.new()
	direct.setup(0, 0)
	check(direct.get_child_count() == 1, "direct Actor.new setup remains safe")
	direct.queue_free()
	enemy.queue_free()
	game.queue_free()
	await process_frame
	print("%d scene organization checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

