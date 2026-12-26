extends SceneTree
## Offline design proof: shared runtime artwork + measured Godot menu layout.
## This is not a graphical desktop capture. Run with --headless --script.
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
class SVGCanvas:
	extends RefCounted
	var elements: PackedStringArray=[]
	func color(value: Color) -> String: return "#"+value.to_html(false)
	func draw_rect(rect: Rect2, tint: Color) -> void:
		elements.append('<rect x="%s" y="%s" width="%s" height="%s" fill="%s" opacity="%s"/>'%[rect.position.x,rect.position.y,rect.size.x,rect.size.y,color(tint),tint.a])
	func draw_line(from: Vector2, to: Vector2, tint: Color, width: float) -> void:
		elements.append('<path d="M %s %s L %s %s" fill="none" stroke="%s" stroke-width="%s" opacity="%s"/>'%[from.x,from.y,to.x,to.y,color(tint),width,tint.a])
	func draw_string(_font: Font, at: Vector2, value: String, _alignment: int, _width: float, font_size: int, tint: Color) -> void:
		elements.append('<text x="%s" y="%s" font-family="Arial,sans-serif" font-size="%s" fill="%s">%s</text>'%[at.x,at.y,font_size,color(tint),value.xml_escape()])
	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, source: Rect2) -> void:
		var image: Image=texture.get_image().get_region(Rect2i(source))
		image.resize(int(rect.size.x),int(rect.size.y),Image.INTERPOLATE_NEAREST)
		var encoded: String=Marshalls.raw_to_base64(image.save_png_to_buffer())
		elements.append('<image x="%s" y="%s" width="%s" height="%s" href="data:image/png;base64,%s"/>'%[rect.position.x,rect.position.y,rect.size.x,rect.size.y,encoded])
	func save(path: String) -> void:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string('<svg xmlns="http://www.w3.org/2000/svg" width="1100" height="860" viewBox="0 0 1100 860">'+"\n".join(elements)+'</svg>')

func _initialize() -> void: call_deferred("capture")

func capture() -> void:
	var game: Control=load("res://scenes/main.tscn").instantiate()
	var folder: String="/private/tmp/bit-title-proof-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.make_dir_recursive_absolute("res://builds/ui-proofs")
	OS.set_environment("BIT_O_CHAOS_TEST_SAVE_DIR",folder)
	game.saves.directory=folder.path_join("saves")
	game.saves.legacy_path=folder.path_join("dev-profile.json")
	root.add_child(game); await process_frame
	game.set_physics_process(false); game.arena.set_physics_process(false)
	game.show_save_select(); await process_frame; await process_frame
	var opening_canvas := SVGCanvas.new(); game.title_art.paint(opening_canvas)
	for node: Node in game.menu_nodes():
		if not node is Button: continue
		Arcade.paint_action(opening_canvas, node, node.global_position)
	assert(root.gui_get_focus_owner().text=="Create pilot" and game.active_save.is_empty(),"Pilot selection precedes the title")
	opening_canvas.save("res://builds/ui-proofs/title-opening.svg")
	game.profile=Profile.new(); game.arena.profile=game.profile
	game.profile.path=folder.path_join("proof-profile.json")
	game.reports.enabled=false; game.audio.volume=0
	for era: int in [0,4]:
		game.profile.highest_era=era; game.profile.levels=[0,0,0] if era==0 else [10,10,10]
		game.profile.bits=0 if era==0 else 1280; game.profile.record=0 if era==0 else 42
		game.show_title(); game.title_art.set_process(false); game.title_art.clock=0
		await process_frame; await process_frame
		var canvas := SVGCanvas.new(); game.title_art.paint(canvas)
		for node: Node in game.menu_nodes():
			if not node is Button: continue
			assert(node.get_global_rect().end.y<803,"Every title action must fit above the footer")
			Arcade.paint_action(canvas, node, node.global_position)
		assert(root.gui_get_focus_owner().text=="Start run","Fresh title must focus Launch")
		assert(not game.display.visible and not game.hud.visible,"Title hides combat presentation")
		canvas.save("res://builds/ui-proofs/title-%s.svg"%("monochrome" if era==0 else "full-spectrum"))
	game.new_run(); game.update_hud()
	assert(not game.title_art.visible and game.display.visible,"Launch restores combat")
	game.show_title(); await process_frame; await process_frame
	assert(root.gui_get_focus_owner().text=="Continue wave 1","Existing checkpoint focuses Resume")
	assert(game.menu_box.get_minimum_size().y<=game.menu_scroll.size.y,"Resume and all other title actions fit without scrolling")
	game.profile.checkpoint.kind="regular"
	game.show_title(); await process_frame; await process_frame
	var boss_action: Button=root.gui_get_focus_owner()
	assert(boss_action.text=="Continue boss encounter" and boss_action.size.x>=boss_action.text.length()*18+60,"Longest action fits with both arrows")
	assert(game.menu_scroll.get_v_scroll_bar().visible==false,"All seven actions fit")
	game.profile.checkpoint.kind="normal"
	game.show_settings("title"); await process_frame
	assert(game.title_art.visible and game.title_art.screen=="settings" and not game.menu_title.visible,"Settings uses the shared arcade backdrop")
	game.show_title(); await process_frame
	var event := InputEventJoypadButton.new(); event.button_index=JOY_BUTTON_DPAD_DOWN; event.pressed=true
	Input.parse_input_event(event); await process_frame; await process_frame
	assert(root.gui_get_focus_owner().text=="Hangar","Gamepad moves from Continue to Hangar")
	assert(game.title_art.gamepad and game.title_art.hint.contains("D-PAD"),"Footer follows controller navigation")
	event.pressed=false; Input.parse_input_event(event)
	game.profile.settings.reduced_effects=true
	var previous: float=game.title_art.clock; game.title_art._process(1.0)
	assert(game.title_art.clock==previous,"Reduced effects freezes title motion")
	print("Title proof: fresh/resume layouts, Monochrome and Full Spectrum, focus, gamepad navigation, combat/settings return and reduced effects passed. Offline SVG proofs saved.")
	game.queue_free(); await process_frame; quit()
