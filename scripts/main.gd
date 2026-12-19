extends Control
const BUILD_MILESTONE: int = 3
var profile := Profile.new()
var run := RunState.new()
var reports := PlaytestReport.new()
var report_return: String = "title"
var arena: Arena
var viewport: SubViewport
var display: TextureRect
var menu: PanelContainer
var menu_box: VBoxContainer
var hud: Label
var boss_bar: ProgressBar
var sidebar: Label
var hint: Label
var state: String = "title"
var return_state: String = "title"
var remap_action: String = ""
var notice: String = ""
var portal_destination: int = 1
var transition_time: float = 0
var transition_from_rail: int = 0
var transition_visual_angle: float = 0
var transition_overlay: ChaosTransition
var audio: GameAudio
var pause_previous: String = "combat"
var active_controller: int = -1
var disconnected_controller: int = -1
var reconnect_neutral_frames: int = 0
var save_pause_before: bool = false
var save_active_before: bool = false
var practice_boss: int = 8
var practice_wave: int = 10
var practice_rail: int = 0
var practice_seed: int = 0
var practice_elapsed: float = 0
var practice_won: bool = false
var reveal_hangar: bool = false
var visual_return: String = "title"
var saves := SaveSlots.new()
var active_save: String = ""
var delete_target: String = ""
var delete_fingerprint: String = ""
var quitting: bool=false
var title_art: Control
var menu_scroll: ScrollContainer
var pilot_art: PilotDisplay
var dimmer: ColorRect
var hull_meter: ProgressBar
var pulse_meter: ProgressBar
var tutorial_art: TextureRect
var lobby_settings: Dictionary
var pilots_return: String = ""
var hangar_return: String = "title"
var hangar_part: int = 0
var settings_focus: String = ""
var input_gamepad: bool = false
var lesson_key: String = ""
var lesson_left: float = 0
var lesson_queue: Array[String] = []
var bank_message: String = ""
var bank_remaining: float = 0
var death_loss: int = 0
var reveal_audio_era: int = 0
var reveal_preview_left: float = 0
var start_in_progress: bool = false
var save_state_before: String = ""
var hull_value: Label
var pulse_value: Label
var flight_value: Label
func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	InputRouter.setup()
	if "--sandbox-profile" in OS.get_cmdline_user_args():
		var sandbox: String=OS.get_environment("BIT_O_CHAOS_TEST_SAVE_DIR")
		if not sandbox.is_absolute_path(): sandbox="res://builds"
		saves.directory=sandbox.path_join("saves")
		saves.legacy_path=sandbox.path_join("dev-profile.json")
		saves.legacy_reports=sandbox.path_join("playtests")
	lobby_settings=saves.read_defaults()
	profile.settings=lobby_settings.duplicate(true)
	InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone))
	# The fixed-step suites can supply their own direct profile.
	if "--direct-profile" in OS.get_cmdline_user_args():
		active_save="original"; profile=Profile.new(); profile.path=saves.legacy_path; profile.load_profile()
		apply_window_mode()
		InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone))
		reports.directory=saves.legacy_reports; reports.initialize(profile)
		reports.enabled=bool(profile.settings.playtest_reports) and DisplayServer.get_name()!="headless"
	audio=GameAudio.new(); add_child(audio); audio.configure(profile.settings)
	viewport=SubViewport.new(); viewport.size=Vector2i(384,384); viewport.transparent_bg=false; viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS; viewport.world_2d=World2D.new(); add_child(viewport)
	arena=preload("res://scenes/arena.tscn").instantiate(); arena.process_mode=Node.PROCESS_MODE_PAUSABLE
	arena.profile=profile; arena.run=run; arena.reports=reports; viewport.add_child(arena)
	arena.cleared.connect(encounter_cleared); arena.died.connect(on_death); arena.cue.connect(play_arena_cue); arena.lesson.connect(queue_lesson)
	display=TextureRect.new(); display.texture=viewport.get_texture(); display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	display.position=Vector2(24,64); display.size=Vector2(768,768); display.pivot_offset=Vector2(384,384); add_child(display)
	hud=label_at(Vector2(24,16),Vector2(1050,40),22)
	boss_bar=ProgressBar.new(); boss_bar.position=Vector2(24,50); boss_bar.show_percentage=false
	var bar_fill := StyleBoxFlat.new(); bar_fill.bg_color=Visuals.accent(profile.display_era())
	boss_bar.add_theme_stylebox_override("fill",bar_fill)
	var bar_background := StyleBoxFlat.new(); bar_background.bg_color=Color("26333e")
	boss_bar.add_theme_stylebox_override("background",bar_background)
	add_child(boss_bar); boss_bar.size=Vector2(768,8); boss_bar.hide()
	sidebar=label_at(Vector2(817,396),Vector2(245,234),18)
	hint=label_at(Vector2(817,688),Vector2(246,126),16)
	hull_meter=make_meter(Vector2(817,166))
	pulse_meter=make_meter(Vector2(817,274))
	hull_value=label_at(Vector2(817,122),Vector2(245,40),26)
	pulse_value=label_at(Vector2(817,230),Vector2(245,40),26)
	flight_value=label_at(Vector2(817,314),Vector2(245,60),17)
	var figures := SystemFont.new()
	figures.font_names=PackedStringArray(["Menlo","Consolas","DejaVu Sans Mono","Liberation Mono"])
	for value: Label in [hull_value,pulse_value,flight_value]:
		value.add_theme_font_override("font",figures)
	tutorial_art=TextureRect.new()
	tutorial_art.position=Vector2(817,622)
	tutorial_art.size=Vector2(64,64)
	tutorial_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tutorial_art.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	tutorial_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(tutorial_art)
	dimmer=ColorRect.new(); dimmer.size=Vector2(1100,860); dimmer.color=Color(0.015,0.02,0.04,0.72)
	dimmer.mouse_filter=Control.MOUSE_FILTER_IGNORE; dimmer.z_index=1; add_child(dimmer)
	pilot_art=PilotDisplay.new(); pilot_art.z_index=1; add_child(pilot_art)
	menu=PanelContainer.new(); menu.position=Vector2(150,140); menu.size=Vector2(650,560); add_child(menu)
	var style := StyleBoxFlat.new(); style.bg_color=Color("080d16"); style.border_color=Visuals.accent(profile.display_era()); style.set_border_width_all(2); style.content_margin_left=24; style.content_margin_right=24; style.content_margin_top=18; style.content_margin_bottom=18; menu.add_theme_stylebox_override("panel",style)
	title_art=preload("res://scripts/title_screen.gd").new(); title_art.profile=profile; title_art.hide(); add_child(title_art)
	title_art.z_index=1
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size=Vector2(600,500); menu.add_child(scroll); menu_scroll=scroll
	menu_box=VBoxContainer.new(); menu_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; menu_box.add_theme_constant_override("separation",10); scroll.add_child(menu_box)
	transition_overlay=ChaosTransition.new(); transition_overlay.z_index=1; add_child(transition_overlay); transition_overlay.hide()
	menu.z_index=3
	Input.joy_connection_changed.connect(controller_changed)
	get_tree().auto_accept_quit=false
	if active_save.is_empty(): open_home()
	else: show_title()
	update_hud()
func label_at(pos: Vector2, dimensions: Vector2, font_size: int) -> Label:
	var label := Label.new(); label.position=pos; label.size=dimensions; label.add_theme_font_size_override("font_size",font_size); label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; add_child(label); return label
func clear_menu(title: String, text_value: String) -> void:
	for node: Node in menu_box.get_children():
		if node is Control: node.release_focus()
		menu_box.remove_child(node)
		node.queue_free()
	menu_scroll.scroll_vertical=0
	menu_scroll.follow_focus=true
	menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	menu_box.add_theme_constant_override("separation",8)
	pilot_art.mode=""
	pilot_art.queue_redraw()
	var split: bool=state in ["hangar","shop","boss_ready","practice_menu","practice_setup","era_reveal"]
	var home: bool=state in ["title","startup_title"]
	menu.position=Vector2(48,138) if split else Vector2(237,147)
	menu_scroll.custom_minimum_size=Vector2(434,512) if split else Vector2(576,510)
	if state in ["save_select","save_delete_list"]:
		menu.position=Vector2(237,108)
		menu_scroll.custom_minimum_size.y=630
	if state=="controls_settings":
		menu.position=Vector2(237,97)
		menu_scroll.custom_minimum_size.y=666
	if state in ["leave_run","new_run_confirm","save_error","profile_recovery"]:
		menu.position=Vector2(267,235)
		menu_scroll.custom_minimum_size=Vector2(520,300)
	if state=="pause":
		menu.position=Vector2(267,279)
		menu_scroll.custom_minimum_size=Vector2(520,208 if notice.is_empty() else 252)
	if home:
		menu.position=Vector2(64,344) if state=="title" else Vector2(378,490)
		menu_scroll.custom_minimum_size=Vector2(414,423) if state=="title" else Vector2(344,210)
	if state=="boss_ready" or state=="era_reveal":
		menu_scroll.custom_minimum_size.y=322
	menu.add_theme_stylebox_override("panel",menu_style(Visuals.panel(profile.display_era()),Visuals.trim(profile.display_era()),1,20))
	if home: menu.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var title_label := Label.new()
	title_label.text=title
	title_label.add_theme_font_size_override("font_size",30)
	title_label.modulate=Visuals.accent(profile.display_era())
	if title in ["Hangar","Pilots","Pause"]:
		title_label.add_theme_color_override("font_color",Color.TRANSPARENT)
		title_label.draw.connect(func() -> void:
			PixelType.word(title_label,title.to_upper(),Vector2(0,6),3,Color.WHITE))
	menu_box.add_child(title_label)
	var body := Label.new()
	body.text=text_value
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x=398 if split else 340
	body.add_theme_font_size_override("font_size",17)
	body.add_theme_color_override("font_color",Color("d1dce7"))
	menu_box.add_child(body)
	if home: title_label.hide()
	if text_value.is_empty(): body.hide()
	menu.reset_size()
	show_layers()
	apply_presentation()
func button(text_value: String, callback: Callable, focus: bool = false) -> Button:
	var item := Button.new()
	item.text=text_value
	item.alignment=HORIZONTAL_ALIGNMENT_LEFT
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	item.custom_minimum_size.y=40
	item.add_theme_font_size_override("font_size",18)
	var era_value: int=profile.display_era()
	var accent: Color=Visuals.accent(era_value)
	item.add_theme_stylebox_override("normal",menu_style(Visuals.background(era_value),Color(accent,0.54),1,12))
	item.add_theme_stylebox_override("hover",menu_style(Visuals.panel(era_value).lightened(0.13),accent,1,12))
	item.add_theme_stylebox_override("focus",menu_style(accent,Color.WHITE,3,12))
	item.add_theme_stylebox_override("pressed",menu_style(accent.darkened(0.2),Color.WHITE,3,12))
	item.add_theme_color_override("font_focus_color",Color("080d16"))
	item.add_theme_color_override("font_pressed_color",Color("080d16"))
	item.add_theme_color_override("font_hover_pressed_color",Color("080d16"))
	item.pressed.connect(func() -> void:
		if item.get_parent()!=menu_box or not item.is_visible_in_tree() or item.disabled: return
		audio.play_cue("ui")
		callback.call())
	menu_box.add_child(item)
	if focus: focus_button.call_deferred(item)
	return item

func menu_style(fill: Color, border: Color, width: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(width)
	style.content_margin_left=padding
	style.content_margin_right=padding
	style.content_margin_top=6
	style.content_margin_bottom=6
	return style

func make_meter(at: Vector2) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.position=at
	meter.size=Vector2(244,10)
	meter.show_percentage=false
	meter.add_theme_stylebox_override("background",menu_style(Color("293746"),Color("526273"),1,0))
	meter.add_theme_stylebox_override("fill",StyleBoxFlat.new())
	add_child(meter)
	return meter

func show_layers() -> void:
	var flight: bool=state in ["combat","transition","pause","leave_run"]
	display.visible=flight
	hud.visible=flight
	sidebar.visible=flight
	hint.visible=flight
	hull_meter.visible=flight
	pulse_meter.visible=flight
	hull_value.visible=flight
	pulse_value.visible=flight
	flight_value.visible=flight
	if not flight:
		boss_bar.hide()
		tutorial_art.hide()
	dimmer.visible=state in ["pause","leave_run"]
	transition_overlay.visible=state=="transition" or (dimmer.visible and pause_previous=="transition")
	title_art.visible=state in ["title","startup_title"]
	pilot_art.visible=state in ["hangar","shop","boss_ready","practice_menu","practice_setup","era_reveal"]
	menu.visible=state not in ["combat","transition"]
	queue_redraw()
func apply_presentation() -> void:
	var era_value: int=profile.display_era()
	if menu!=null:
		var style: StyleBoxFlat=menu.get_theme_stylebox("panel") as StyleBoxFlat
		if style!=null: style.bg_color=Visuals.panel(era_value); style.border_color=Visuals.trim(era_value)
	if hud!=null: hud.modulate=Visuals.accent(era_value)
	sync_audio()
	queue_redraw()
func sync_audio() -> void:
	if quitting or audio==null or arena==null: return
	var mode: String="menu"
	if state=="transition" or (get_tree().paused and pause_previous=="transition" and state!="save_error"): mode="shift"
	elif arena.active and (state=="combat" or get_tree().paused): mode="combat" if run.kind=="normal" else "boss"
	if state in ["save_select","save_delete_list","save_delete_confirm","profile_recovery"]: mode="menu"
	var era: int=reveal_audio_era if state=="era_reveal" and reveal_preview_left>0 else profile.display_era()
	audio.set_context(era,mode,get_tree().paused)
func play_arena_cue(name_value: String) -> void:
	if quitting: return
	sync_audio(); audio.play_cue(name_value)
func _draw() -> void:
	var era_value: int=profile.display_era()
	var accent: Color=Visuals.accent(era_value)
	draw_rect(Rect2(0,0,1100,860),Visuals.background(era_value))
	if display==null or not display.visible: return
	draw_rect(Rect2(800,64,284,768),Visuals.panel(era_value))
	draw_rect(Rect2(800,64,284,768),Color(accent,0.4),false,1)
	draw_rect(Rect2(23,63,770,770),Color(accent,0.4),false,1)
	draw_line(Vector2(817,192),Vector2(1062,192),Color(accent,0.38))
	draw_line(Vector2(817,303),Vector2(1062,303),Color(accent,0.38))
	draw_line(Vector2(817,379),Vector2(1062,379),Color(accent,0.38))
	var font: Font=ThemeDB.fallback_font
	PixelType.word(self,"FLIGHT",Vector2(817,80),2,accent)
	draw_string(font,Vector2(817,122),"Hull",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
	draw_string(font,Vector2(817,228),"Pulse",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)

func show_art(mode: String, boss: int = -1) -> void:
	pilot_art.profile=profile
	pilot_art.mode=mode
	if boss>=0: pilot_art.boss=boss
	pilot_art.name_boss=state=="practice_menu"
	pilot_art.queue_redraw()
func focus_button(item: Button) -> void:
	if is_instance_valid(item) and item.is_inside_tree() and item.is_visible_in_tree() and not item.disabled: item.grab_focus()
func show_startup_title() -> void:
	get_tree().paused=false
	state="startup_title"; arena.active=false
	apply_window_mode()
	clear_menu("Bit-O-Chaos",notice)
	title_art.profile=profile; title_art.opening=true; title_art.queue_redraw()
	var start: Button=button("Start run",start_first_run,true)
	start.custom_minimum_size.y=50
	button("Settings",func() -> void: show_settings("startup_title"))
	button("Quit",quit_game)

func open_home() -> void:
	var entries: Array[Dictionary]=saves.entries()
	var remembered: Dictionary=saves.remembered_pilot()
	if not remembered.is_empty():
		for entry: Dictionary in entries:
			if entry.id==remembered.id and saves.pilot_identity(entry.id)==remembered.get("identity",""):
				load_save(entry.id)
				return
		notice="The last pilot is unavailable. Choose a pilot to continue."
		show_save_select()
	elif entries.size()==1:
		load_save(entries[0].id)
	elif not entries.is_empty():
		show_save_select()
	else:
		show_startup_title()

func start_first_run() -> void:
	if state!="startup_title" or start_in_progress: return
	start_in_progress=true
	if not saves.entries().is_empty():
		open_home()
	else:
		var id: String=saves.create_slot(lobby_settings)
		if id.is_empty():
			notice=saves.error
			show_startup_title()
		else:
			load_save(id)
			new_run()
	start_in_progress=false
func show_save_select(deleting: bool = false) -> void:
	reports.finish("change_save",run.health)
	leave_practice()
	get_tree().paused=false; arena.active=false; arena.clear_transients()
	active_save=""; profile=Profile.new(); profile.settings=lobby_settings.duplicate(true)
	apply_window_mode()
	run=RunState.new(); arena.profile=profile; arena.run=run
	audio.reset(); audio.configure(profile.settings)
	delete_target=""; delete_fingerprint=""
	reports=PlaytestReport.new(); arena.reports=reports
	InputRouter.setup(); InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone))
	remap_action=""; active_controller=-1
	lesson_key=""; lesson_queue.clear(); bank_remaining=0
	arena.player_x=192; arena.pulse_timer=0; arena.invulnerable=0; arena.apply_art()
	display.rotation=0; display.scale=Vector2.ONE; display.modulate=Color.WHITE
	state="save_delete_list" if deleting else "save_select"
	var entries: Array[Dictionary]=saves.entries()
	var free: int=SaveSlots.COUNT
	for index: int in range(1,SaveSlots.COUNT+1):
		if saves.exists(str(index)): free-=1
	var summary: String=("%d empty numbered slot%s" % [free,"" if free==1 else "s"]) if free>0 else "All three numbered slots are occupied."
	if deleting: summary="Choose a pilot to review its deletion details."
	if not notice.is_empty(): summary+="\n"+notice
	clear_menu("Manage pilot" if deleting else "Pilots",summary)
	for index: int in range(entries.size()):
		var entry: Dictionary=entries[index]
		var id: String=entry.id
		var card: Button=button("%s\n%s"%[entry.title,entry.summary],func() -> void:
			if deleting: show_manage_pilot(id)
			else: load_save(id),index==0)
		card.custom_minimum_size.y=62
		card.add_theme_font_size_override("font_size",16)
		var candidate: Profile=entry.profile
		if not candidate.load_blocked:
			card.icon=Visuals.ship_icon(candidate.display_era(),candidate.levels)
	if not deleting:
		if free>0: button("Create pilot",create_save,entries.is_empty())
		if not entries.is_empty(): button("Manage pilot",func() -> void: show_save_select(true))
		button("Settings",func() -> void: show_settings("save_select"))
		button("Quit",quit_game)
	if deleting or saves.exists(pilots_return) or entries.is_empty(): button("Back",close_pilots)

func close_pilots() -> void:
	if state in ["save_delete_list","manage_pilot","save_delete_confirm"]:
		show_save_select()
		focus_menu("Manage pilot")
	elif saves.exists(pilots_return):
		load_save(pilots_return)
	elif saves.entries().is_empty():
		show_startup_title()
	else:
		focus_menu("Quit")

func show_manage_pilot(id: String) -> void:
	if not saves.exists(id):
		show_save_select(true)
		return
	state="manage_pilot"
	clear_menu("Manage "+saves.title(id),"Review the pilot before deleting.")
	button("Back",func() -> void: show_save_select(true),true)
	button("Delete "+saves.title(id)+"…",func() -> void: show_delete_confirmation(id))
func create_save() -> void:
	var id: String=saves.create_slot(lobby_settings)
	if id.is_empty(): notice=saves.error; show_save_select(); return
	load_save(id)
func load_save(id: String) -> void:
	var selected: Profile=saves.load_slot(id)
	if selected==null: notice=saves.error; show_save_select(); return
	activate_pilot(id,selected)

func activate_pilot(id: String, selected: Profile) -> void:
	notice=selected.error
	reports.finish("change_save",run.health)
	active_save=id; profile=selected; arena.profile=profile
	if not profile.load_blocked and saves.remembered_pilot()!={"id":id,"identity":saves.pilot_identity(id)}:
		saves.remember_pilot(id)
	apply_window_mode()
	audio.reset(); audio.configure(profile.settings)
	run=RunState.new(); arena.run=run; arena.player_x=192; arena.pulse_timer=0
	InputRouter.setup(); InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone))
	practice_boss=8; practice_wave=10; practice_rail=0; practice_seed=0
	reports=PlaytestReport.new(); reports.directory=saves.reports_path(id); reports.initialize(profile)
	reports.baseline.save_id=id
	reports.enabled=bool(profile.settings.playtest_reports) and DisplayServer.get_name()!="headless"; arena.reports=reports
	lesson_key=""; lesson_queue.clear(); bank_remaining=0
	show_title(); update_hud()
func change_save() -> void:
	pilots_return=active_save
	if run.practice: show_save_select(); return
	# Keep the current save active if its pending write needs a retry.
	save_then(func() -> void: notice=""; show_save_select())
func show_delete_confirmation(id: String) -> void:
	delete_target=id; delete_fingerprint=saves.fingerprint(id); state="save_delete_confirm"
	clear_menu("Delete "+saves.title(id)+"?", "This removes the pilot’s Bits, upgrades, records and saved run from the list. A local recovery copy is kept.")
	button("Cancel",func() -> void: show_save_select(),true)
	button("Delete "+saves.title(id),confirm_save_deletion)
func confirm_save_deletion() -> void:
	if state!="save_delete_confirm" or delete_target.is_empty(): return
	var id: String=delete_target; delete_target=""
	notice=saves.title(id)+" deleted." if saves.delete_slot(id,delete_fingerprint) else saves.error
	show_save_select()
func show_title() -> void:
	if profile.load_blocked:
		show_profile_recovery()
		return
	reports.finish("title",run.health)
	leave_practice()
	get_tree().paused=false; state="title"; arena.active=false; arena.clear_transients(); arena.apply_art()
	display.rotation=0; display.scale=Vector2.ONE; display.modulate=Color.WHITE
	var pilot: String=saves.title(active_save) if not active_save.is_empty() else "Pilot"
	var title_info: String="%s   ·   %s\n%d Bits   ·   Best wave %d"%[
		pilot,Rules.DATA.era_names[profile.display_era()],profile.bits,profile.record]
	if not notice.is_empty(): title_info+="\n"+notice
	clear_menu("Bit-O-Chaos",title_info)
	title_art.profile=profile; title_art.opening=false; title_art.queue_redraw()
	if profile.checkpoint.is_empty():
		button("Start run",new_run,true)
	else:
		button(checkpoint_action(),resume_run,true)
	if BUILD_MILESTONE>=2: button("Hangar",func() -> void: enter_hangar("title"))
	button("Boss practice",show_practice_menu)
	if not profile.checkpoint.is_empty(): button("New run…",confirm_new_run)
	button("Pilots",change_save)
	button("Settings",func() -> void: show_settings("title"))
	button("Quit",quit_game)

func focus_menu(prefix: String) -> void:
	if prefix.is_empty(): return
	for node: Node in menu_box.get_children():
		if node is Button and node.text.begins_with(prefix):
			focus_button.call_deferred(node)
			return

func checkpoint_action() -> String:
	var cp: Dictionary=profile.checkpoint
	if cp.is_empty(): return "Start run"
	return "Continue wave %d"%int(cp.wave) if cp.kind=="normal" else "Continue boss encounter"

func confirm_new_run() -> void:
	state="new_run_confirm"
	clear_menu("Start a new run?", "This replaces your saved encounter and starts at wave 1. You keep your banked Bits, upgrades and earned eras.")
	button("Cancel",cancel_new_run,true)
	button("Replace run",new_run)

func cancel_new_run() -> void:
	show_title()
	focus_menu("New run")
func leave_practice() -> void:
	if not run.practice: return
	run=RunState.new()
	if not profile.checkpoint.is_empty(): run.restore(profile.checkpoint)
	arena.run=run; arena.pulse_timer=run.pulse_cooldown; arena.player_x=run.entry_x
func prepare_practice_menu() -> void:
	reports.finish("practice_exit",run.health)
	leave_practice(); get_tree().paused=false; arena.active=false; arena.clear_transients(); arena.apply_art()
	display.rotation=0; display.scale=Vector2.ONE; display.modulate=Color.WHITE; transition_overlay.hide()
func show_practice_menu() -> void:
	if profile.load_blocked:
		show_profile_recovery()
		return
	prepare_practice_menu()
	state="practice_menu"
	clear_menu("Boss practice", "Try a boss with your current ship. Practice preserves your saved run and awards no Bits, score or records.")
	show_art("boss",practice_boss)
	for kind: int in Rules.PRACTICE_BOSSES:
		var item: Button=button(Rules.ENEMY_NAMES[kind],func() -> void: select_practice_boss(kind),kind==practice_boss)
		item.icon=Visuals.enemy_portrait(profile.display_era(),kind)
		item.add_theme_constant_override("icon_max_width",48)
		item.focus_entered.connect(func() -> void: show_art("boss",kind))
	button("Back",show_title)
func select_practice_boss(kind: int) -> void:
	if kind not in Rules.PRACTICE_BOSSES: return
	if kind!=practice_boss: practice_wave=int(Rules.PRACTICE_BOSSES[kind].wave)
	practice_boss=kind; show_practice_setup()
func show_practice_setup(focus: String = "Start practice") -> void:
	prepare_practice_menu(); state="practice_setup"
	clear_menu(Rules.ENEMY_NAMES[practice_boss], str(PilotDisplay.BOSS_ADVICE[practice_boss])+"\n\nHull %d / Weapons %d / Chaos Core %d"%[int(profile.levels[0]),int(profile.levels[1]),int(profile.levels[2])])
	show_art("boss",practice_boss)
	button("Start practice",func() -> void: start_practice())
	button("Strength · Wave %d"%practice_wave,func() -> void:
		practice_wave=Rules.PRACTICE_WAVES[(Rules.PRACTICE_WAVES.find(practice_wave)+1)%Rules.PRACTICE_WAVES.size()]
		show_practice_setup("Strength"))
	button("Starting rail · "+Rules.RAILS[practice_rail].capitalize(),func() -> void:
		practice_rail=(practice_rail+1)%4
		show_practice_setup("Starting rail"))
	button("Choose another boss",show_practice_menu)
	button("Back",show_practice_menu)
	focus_menu(focus)
func start_practice(repeat_pattern: bool = false) -> void:
	if profile.load_blocked: show_profile_recovery(); return
	if state=="save_error" or practice_boss not in Rules.PRACTICE_BOSSES: return
	if practice_wave not in Rules.PRACTICE_WAVES or practice_rail not in range(4): return
	if not repeat_pattern or practice_seed==0:
		var previous_seed: int=practice_seed
		var rng := RandomNumberGenerator.new(); rng.randomize(); practice_seed=rng.randi_range(1,100000000)
		if practice_seed==previous_seed: practice_seed=practice_seed%100000000+1
	run=RunState.new(); run.practice=true; run.practice_boss=practice_boss; run.kind="super" if practice_boss==11 else "regular"
	run.wave=practice_wave; run.rail=practice_rail; run.seed_value=practice_seed
	run.run_id="practice-"+str(Time.get_ticks_usec()); run.health=Rules.max_health(profile.levels)
	arena.run=run; arena.player_x=192; arena.pulse_timer=0; arena.movement_armed=false; arena.fire_armed=false
	practice_elapsed=0; begin_saved_encounter(); update_hud()
func finish_practice(won: bool) -> void:
	reports.finish("cleared" if won else "died",run.health)
	arena.active=false; practice_elapsed=arena.elapsed; practice_won=won
	run.pending=0; run.score=0; arena.clear_transients(); show_practice_result()
func show_practice_result() -> void:
	state="practice_result"; get_tree().paused=false
	clear_menu("PRACTICE / "+("BOSS DEFEATED" if practice_won else "SESSION ENDED"), "%s / wave %d strength\nTime %02d:%02d / Hull %d of %d\nNo Bits, score, or records awarded."%[str(Rules.PRACTICE_BOSSES[practice_boss].name),practice_wave,int(practice_elapsed)/60,int(practice_elapsed)%60,ceili(run.health),Rules.max_health(profile.levels)])
	button("Retry same pattern",func() -> void: start_practice(true),true)
	button("Retry new pattern",func() -> void: start_practice())
	button("Change practice setup",show_practice_setup)
	button("Choose another boss",show_practice_menu)
	button("Return to menu",show_title)
	button("Settings",func() -> void: show_settings("practice_result"))

func show_playtest_report(previous: String = "title") -> void:
	report_return=previous; state="playtest_report"
	reports.flush()
	var body: String=reports.overview()
	if not reports.error.is_empty(): body+="\n"+reports.error+"\nGameplay and progression saves remain available."
	clear_menu("PLAYTEST REPORT",body)
	button("Back",close_playtest_report,true)
	button("Recording: "+("On" if reports.enabled else "Off"),toggle_playtest_reports)
	button("Open reports folder",func() -> void:
		var result: Error=OS.shell_open(ProjectSettings.globalize_path(reports.directory))
		if result!=OK:
			var label := Label.new(); label.text="Could not open the reports folder."; menu_box.add_child(label))
func toggle_playtest_reports() -> void:
	reports.finish("recording_changed",run.health)
	profile.settings.playtest_reports=not reports.enabled
	var requested: bool=bool(profile.settings.playtest_reports)
	save_then(func() -> void:
		reports.enabled=requested
		show_playtest_report(report_return))
func close_playtest_report() -> void:
	match report_return:
		"pause": state=pause_previous; pause_game()
		"settings": show_settings(return_state); focus_menu("Playtest reporting")
		"death": show_death()
		"practice_result": show_practice_result()
		_: show_title()
func show_profile_recovery() -> void:
	state="profile_recovery"; get_tree().paused=false; arena.active=false
	clear_menu(saves.title(active_save)+" needs recovery", profile.error+"\n\nYour save files are preserved.")
	button("Retry load",retry_profile_load,true)
	button("Choose another pilot",func() -> void: notice=""; show_save_select())
	button("Quit",quit_game)
func retry_profile_load() -> void:
	if not FileAccess.file_exists(profile.path) and not FileAccess.file_exists(profile.path+".bak"):
		profile.error="Restore this pilot’s profile or backup file, then retry."
		show_profile_recovery()
		return
	profile.load_profile()
	activate_pilot(active_save,profile)
func new_run() -> void:
	notice=""
	bank_remaining=0
	reports.finish("new_run",run.health)
	run=RunState.new(); arena.run=run
	var rng := RandomNumberGenerator.new(); rng.randomize()
	run.seed_value=rng.randi_range(1,100000000)
	run.run_id=str(Time.get_unix_time_from_system())+"-"+str(Time.get_ticks_usec())
	run.health=Rules.max_health(profile.levels)
	arena.player_x=192; arena.pulse_timer=0; start_encounter()
func resume_run() -> void:
	if profile.checkpoint.is_empty():
		show_title()
		return
	reports.finish("boundary_restart",run.health)
	leave_practice()
	run.restore(profile.checkpoint); arena.player_x=run.entry_x; arena.pulse_timer=run.pulse_cooldown; start_encounter()
func save_then(next: Callable) -> void:
	if profile.save():
		if state=="save_error":
			state=save_state_before
			get_tree().paused=save_pause_before; arena.active=save_active_before
			show_layers()
		next.call()
		return
	if state!="save_error":
		save_pause_before=get_tree().paused; save_active_before=arena.active; save_state_before=state
	state="save_error"; get_tree().paused=true; arena.active=false
	clear_menu("Could not save", "Your progress is still in memory. Free up storage or restore access to the save folder, then choose Retry save. Keep the game open until the save succeeds.\n"+profile.error)
	button("Retry save",func() -> void: save_then(next),true)
func checkpoint(next: Callable) -> void:
	if run.practice: next.call(); return
	run.pulse_cooldown=arena.pulse_timer
	profile.checkpoint=run.checkpoint()
	save_then(next)
func start_encounter() -> void:
	checkpoint(begin_saved_encounter)
func begin_saved_encounter(keep_pulse: bool = false) -> void:
	get_tree().paused=false; state="combat"; menu.hide(); transition_overlay.hide()
	display.scale=Vector2.ONE; display.modulate=Color.WHITE
	display.rotation=Rules.angle(run.rail); arena.begin(keep_pulse)
	show_layers(); update_hud(); sync_audio()
func encounter_cleared() -> void:
	arena.active=false
	if run.practice:
		audio.play_cue("clear"); finish_practice(true); return
	var bonus: int = 10+2*run.wave
	if run.kind!="normal": bonus*=25 if run.kind=="super" else 10
	var reward: int=run.pending+bonus
	var report_attempt: int=reports.finish("cleared",run.health)
	var wallet_before: int=profile.bits
	if profile.bank(run.encounter_id(),reward): reward=profile.bits-wallet_before
	else: reward=0
	run.pending=0
	profile.record=maxi(profile.record,run.wave); audio.play_cue("clear")
	if run.kind=="normal" and Rules.boss_after(run.wave)!="none":
		run.kind=Rules.boss_after(run.wave); checkpoint(func() -> void:
			reports.settlement(report_attempt,reward,profile)
			show_banked(reward)
			show_boss_ready())
		return
	var completed: int = run.wave
	var old_era: int=profile.highest_era
	var old_display: int=profile.display_era()
	if run.kind!="normal":
		profile.completed_boss_wave=maxi(profile.completed_boss_wave,completed)
		profile.refresh_era()
	run.wave+=1; run.kind="normal"
	checkpoint(func() -> void:
		reports.settlement(report_attempt,reward,profile)
		show_banked(reward)
		if profile.highest_era>old_era:
			reports.eras_unlocked(old_era,profile)
			arena.apply_art(); show_era_reveal(profile.highest_era,false,old_display,profile.levels)
		elif completed%5==0: show_shop(false)
		else: offer_or_continue(true))
func show_boss_ready() -> void:
	state="boss_ready"
	var boss: int=11 if run.kind=="super" else Rules.regular_boss(run.wave,run.seed_value)
	clear_menu(Rules.ENEMY_NAMES[boss], "Boss encounter · Wave %d\n\n%s%s"%[
		run.wave,PilotDisplay.BOSS_ADVICE[boss],"\n\n"+bank_message if bank_remaining>0 else ""])
	show_art("boss",boss)
	button("Engage",start_encounter,true)

func show_banked(reward: int) -> void:
	bank_message="+%d Bits banked"%reward if reward>0 else ""
	bank_remaining=3.5 if reward>0 else 0.0
func enter_hangar(origin: String) -> void:
	hangar_return=origin
	hangar_part=0
	show_shop(true)

func close_hangar() -> void:
	notice=""
	if hangar_return=="death":
		show_death()
		focus_menu("Visit Hangar")
	else:
		show_title()
		focus_menu("Hangar")

func show_shop(hangar: bool = false, focus: String = "") -> void:
	if BUILD_MILESTONE<2:
		start_encounter()
		return
	state="hangar" if hangar else "shop"; arena.active=false; get_tree().paused=false
	arena.apply_art()
	var era_info: String=era_conditions()
	var displayed: String=str(Rules.DATA.era_names[profile.display_era()])
	var latest: String=str(Rules.DATA.era_names[profile.highest_era])
	var body: String="%d Bits in wallet\nAppearance: %s%s\n\n%s"%[
		profile.bits,displayed,"" if displayed==latest else " · Latest earned: "+latest,era_info]
	if not notice.is_empty(): body+="\n\n"+notice
	elif not hangar and bank_remaining>0: body+="\n\n"+bank_message
	clear_menu("Hangar",body)
	show_art("hangar")
	for index: int in range(3):
		var item: Button=button("%s   ·   Rank %d"%[PilotDisplay.TRACKS[index],int(profile.levels[index])],
			func() -> void: focus_track_purchase(index))
		item.focus_entered.connect(func() -> void: preview_track(index))
	var buy: Button=button("Purchase",func() -> void: purchase(hangar_part,hangar))
	buy.name="Purchase"
	button("Appearance",func() -> void: show_visual_menu("hangar" if hangar else "shop"))
	button("Back" if hangar else "Continue to wave %d"%run.wave,close_hangar if hangar else offer_or_continue)
	preview_track(hangar_part)
	focus_menu(focus if not focus.is_empty() else PilotDisplay.TRACKS[hangar_part] if hangar else "Continue to wave")

func era_conditions() -> String:
	var next: int=profile.highest_era+1
	if next>=int(Rules.DATA.available_eras):
		return "All seven eras earned. Combat upgrades remain available."
	var required_ranks: int=int(Rules.DATA.era_thresholds[next])
	var ranks: int=Rules.progress(profile.levels)
	var boss_wave: int=int(Rules.DATA.era_wave_thresholds[next])
	return "Next: %s\n%d of %d contributing ranks · %s\nWave %d boss in a regular run · %s"%[
		Rules.DATA.era_names[next],ranks,required_ranks,"Met" if ranks>=required_ranks else "In progress",
		boss_wave,"Met" if profile.completed_boss_wave>=boss_wave else "Needed"]

func focus_track_purchase(index: int) -> void:
	preview_track(index)
	var buy: Button=menu_box.get_node("Purchase") as Button
	if not buy.disabled: focus_button(buy)

func preview_track(index: int) -> void:
	hangar_part=index
	var rank: int=int(profile.levels[index])
	var buy: Button=menu_box.get_node_or_null("Purchase") as Button
	if buy==null: return
	pilot_art.part=index
	if rank>=100000:
		pilot_art.detail="%s · Rank %d\nMaximum combat rank reached."%[PilotDisplay.TRACKS[index],rank]
		buy.text="Maximum rank reached"
		buy.disabled=true; buy.focus_mode=Control.FOCUS_NONE
		pilot_art.queue_redraw()
		return
	var price: int=Rules.cost(rank)
	var preview: Array=profile.levels.duplicate()
	preview[index]=rank+1
	var stat: String
	match index:
		0: stat="Max hull %d → %d"%[Rules.max_health(profile.levels),Rules.max_health(preview)]
		1:
			stat="Volley damage %.2f → %.2f  ·  Projectiles %d → %d"%[
				Rules.damage(profile.levels),Rules.damage(preview),Rules.volley_shots(profile.levels),Rules.volley_shots(preview)]
		_: stat="Pulse damage %.1f → %.1f  ·  Cooldown %.1fs → %.1fs"%[
			Rules.pulse(profile.levels),Rules.pulse(preview),Rules.cooldown(profile.levels),Rules.cooldown(preview)]
	var visual: String="Visual detail complete"
	for threshold: int in [1,3,6,10]:
		if threshold>rank:
			visual="%s at rank %d"%[Visuals.detail_name(index,threshold),threshold]
			break
	var needed: int=maxi(0,price-profile.bits)
	pilot_art.detail="%s %d → %d  ·  %d Bits\n%s\n%s%s"%[
		PilotDisplay.TRACKS[index],rank,rank+1,price,stat,visual,
		"  ·  %d more Bits needed"%needed if needed>0 else ""]
	buy.text="Buy %s · %d Bits"%[PilotDisplay.TRACKS[index],price]
	buy.disabled=needed>0
	buy.focus_mode=Control.FOCUS_NONE if buy.disabled else Control.FOCUS_ALL
	if not buy.disabled: pilot_art.detail+="\nConfirm the track to focus Buy."
	pilot_art.queue_redraw()
func show_visual_menu(previous: String = "title") -> void:
	visual_return=previous; state="visual_menu"
	clear_menu("Appearance", "Auto follows your latest earned era. Pick an unlocked look to keep it as you progress.")
	menu_box.add_theme_constant_override("separation",6)
	var selected: int=int(profile.settings.get("visual_era",-1))
	button("Auto / latest unlocked: "+str(Rules.DATA.era_names[Visuals.era(profile.highest_era)]),func() -> void: select_visual_era(-1),selected== -1)
	for index: int in range(Rules.DATA.era_names.size()):
		var choice: int=index
		var unlocked: bool=index<=profile.highest_era
		var text_value: String=str(Rules.DATA.era_names[index])+ (" / selected" if selected==index else "" if unlocked else " / "+Rules.era_requirement(index))
		var item: Button=button(text_value,func() -> void: select_visual_era(choice),selected==index)
		item.disabled=not unlocked
		item.focus_mode=Control.FOCUS_ALL if unlocked else Control.FOCUS_NONE
	button("Back",close_visual_menu)
	for node: Node in menu_box.get_children():
		if node is Button:
			node.custom_minimum_size.y=32
			node.add_theme_font_size_override("font_size",16)
func select_visual_era(selected: int) -> void:
	if profile.select_visual_era(selected):
		notice="Appearance saved."
		arena.apply_art(); apply_presentation(); update_hud(); arena.queue_redraw()
	else: notice=profile.error
	show_visual_menu(visual_return)
func close_visual_menu() -> void:
	match visual_return:
		"hangar": show_shop(true,"Appearance")
		"shop": show_shop(false,"Appearance")
		"pause": state=pause_previous; pause_game()
		"settings": show_settings(return_state)
		_: show_title()
func purchase(index: int, hangar: bool) -> void:
	var old_era: int=profile.highest_era
	var old_display: int=profile.display_era()
	var before: Array=profile.levels.duplicate()
	var old_health: float=Rules.max_health(profile.levels)
	var price: int=Rules.cost(int(profile.levels[index]))
	if profile.buy(index):
		audio.play_cue("upgrade")
		reports.purchased(index,price,old_era,profile)
		if not hangar: run.health+=Rules.max_health(profile.levels)-old_health
		notice="%s upgraded to rank %d."%[PilotDisplay.TRACKS[index],int(profile.levels[index])]
	else:
		notice=profile.error if not profile.error.is_empty() else "More banked Bits needed."
	hangar_part=index
	arena.apply_art()
	if profile.highest_era>old_era: show_era_reveal(profile.highest_era,hangar,old_display,before)
	else: show_shop(hangar,PilotDisplay.TRACKS[index])
func show_era_reveal(era_value: int, hangar: bool, previous_era: int = -1, previous_levels: Array = []) -> void:
	reveal_hangar=hangar; state="era_reveal"; arena.active=false
	var current: String=str(Rules.DATA.era_names[profile.display_era()])
	var applied: String="Your new look is already applied." if profile.display_era()==era_value else "Your chosen look is still %s. You can try the new era in Appearance."%current
	reveal_audio_era=era_value
	reveal_preview_left=1.8
	clear_menu("%s unlocked"%Rules.DATA.era_names[era_value],applied)
	pilot_art.reveal_from=maxi(0,era_value-1) if previous_era<0 else previous_era
	pilot_art.reveal_to=era_value
	pilot_art.before_levels=(profile.levels if previous_levels.is_empty() else previous_levels).duplicate()
	show_art("reveal")
	audio.play_cue("upgrade",true)
	button("Continue",close_reveal,true)

func close_reveal() -> void:
	reveal_preview_left=0
	show_shop(reveal_hangar)
func offer_or_continue(keep_pulse: bool = false) -> void:
	if BUILD_MILESTONE<3: start_encounter(); return
	var completed: int = run.wave-1
	var rng := RandomNumberGenerator.new(); rng.seed=run.seed_value+completed*313
	var gap: int = completed-run.last_portal
	if completed==5 or (completed>5 and completed%10!=0 and gap>=3 and (gap>=10 or rng.randf()<0.25)):
		run.last_portal=completed; open_random_portal()
	else: checkpoint(func() -> void: begin_saved_encounter(keep_pulse))
func portal_choice() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed=run.seed_value+(run.wave-1)*104729+run.rail*17+5779
	return {"rail":(run.rail+rng.randi_range(1,3))%4,"x":float(rng.randi_range(48,336))}
func open_random_portal() -> void:
	var choice: Dictionary=portal_choice()
	open_portal(int(choice.rail),float(choice.x))
func open_portal(destination: int, entry_x: float = 192) -> void:
	# Commit the new rail before animation: Space, quit and resume cannot skip it.
	transition_from_rail=run.rail; transition_visual_angle=Rules.angle(transition_from_rail)
	portal_destination=destination; run.rail=destination; run.entry_x=entry_x
	arena.active=false; arena.clear_transients(); arena.queue_redraw()
	arena.movement_armed=false; arena.fire_armed=false
	checkpoint(begin_portal_transition)
func begin_portal_transition() -> void:
	state="transition"; get_tree().paused=false
	show_layers()
	transition_time=float(Rules.DATA.portal_transition)
	sync_audio(); audio.play_cue("shift")
	update_portal_animation()
func update_portal_animation() -> void:
	var progress: float=clampf(1-transition_time/float(Rules.DATA.portal_transition),0,1)
	var ease: float=progress*progress*(3-2*progress)
	var change: float=wrapf(Rules.angle(run.rail)-transition_visual_angle,-PI,PI)
	var reduced: bool=bool(profile.settings.reduced_effects)
	display.rotation=Rules.angle(run.rail) if reduced else transition_visual_angle+(change+TAU)*ease
	display.scale=Vector2.ONE if reduced else Vector2.ONE*(1-0.22*sin(progress*PI))
	display.modulate=Color.WHITE if reduced else Color(1,1,1,1-0.65*sin(progress*PI))
	if progress>=0.5: arena.player_x=run.entry_x
	transition_overlay.progress=progress; transition_overlay.accent=Visuals.accent(profile.display_era())
	transition_overlay.destination=run.rail; transition_overlay.reduced=reduced
	var movement: String="Left / Right" if run.rail%2==0 else "Up / Down"
	transition_overlay.caption.text="%s rail  ·  %s"%[Rules.RAILS[run.rail].capitalize(),movement]
	if transition_time<=0:
		transition_overlay.caption.text+="\nRelease movement and Fire to continue"
	transition_overlay.caption.modulate=transition_overlay.accent
	transition_overlay.queue_redraw()
func pause_game() -> void:
	if state not in ["combat","transition"]: return
	pause_previous=state; state="pause"; get_tree().paused=true
	clear_menu("Pause",notice)
	button("Resume",unpause,true)
	button("Settings",func() -> void: show_settings("pause"))
	if run.practice: button("Exit practice",show_practice_menu)
	else: button("Return to menu…",show_leave_run)

func show_leave_run() -> void:
	state="leave_run"
	var cp: Dictionary=profile.checkpoint
	var restart: String="Your banked Bits and upgrades are safe."
	if not cp.is_empty():
		var encounter: String="wave %d"%int(cp.wave) if cp.kind=="normal" else "the wave %d boss encounter"%int(cp.wave)
		restart="You’ll restart at the beginning of %s on the %s rail. "%[
			encounter,Rules.RAILS[int(cp.rail)].to_lower()]+restart
	clear_menu("Return to menu?",restart)
	button("Keep paused",return_to_pause,true)
	button("Return to menu",func() -> void: save_then(show_title))

func return_to_pause(focus: String = "Resume") -> void:
	state=pause_previous
	pause_game()
	focus_menu(focus)
func unpause() -> void:
	state=pause_previous; get_tree().paused=false; arena.fire_armed=false; arena.movement_armed=false
	show_layers(); sync_audio()
func show_settings(previous: String, focus: String = "Controls") -> void:
	if state not in ["settings","audio_settings","controls_settings","display_settings","remap_settings","playtest_report"]:
		notice=""
	return_state=previous; state="settings"
	clear_menu("Settings",notice)
	button("Controls",show_controls)
	button("Audio",show_audio_menu)
	button("Display and effects",show_display_settings)
	if not active_save.is_empty():
		button("Playtest reporting",func() -> void: show_playtest_report("settings"))
	button("Back",settings_back)
	focus_menu(focus)

func show_controls(focus: String = "Auto-fire") -> void:
	state="controls_settings"
	clear_menu("Controls",notice if not notice.is_empty() else "Choose an action to rebind its key or controller button.")
	button("Auto-fire · "+on_off(bool(profile.settings.auto_fire)),func() -> void:
		profile.settings.auto_fire=not profile.settings.auto_fire
		save_settings("Auto-fire"))
	button("Stick deadzone · %.2f"%float(profile.settings.deadzone),func() -> void:
		profile.settings.deadzone=0.3 if float(profile.settings.deadzone)>=0.55 else float(profile.settings.deadzone)+0.1
		save_settings("Stick deadzone"))
	for action: String in InputRouter.ACTIONS:
		var title: String=InputRouter.LABELS[action]
		var item: Button=button("%s   ·   %s   /   %s"%[
			title,InputRouter.binding_text(action,false),InputRouter.binding_text(action,true)],
			func() -> void: show_remap(action))
		item.custom_minimum_size.y=34
		item.add_theme_font_size_override("font_size",16)
	button("Restore default bindings",restore_controls)
	button("Back",func() -> void: show_settings(return_state,"Controls"))
	focus_menu(focus)

func show_remap(action: String) -> void:
	state="remap_settings"
	remap_action=action
	clear_menu("Bind "+str(InputRouter.LABELS[action]).to_lower(),
		notice if not notice.is_empty() else "Press the key or controller button you want to use. Press Escape or B to cancel.")
	button("Cancel",cancel_remap,true)

func cancel_remap() -> void:
	var focus: String=InputRouter.LABELS.get(remap_action,"Auto-fire")
	remap_action=""
	notice=""
	show_controls(focus)

func show_display_settings(focus: String = "Fullscreen") -> void:
	state="display_settings"
	clear_menu("Display and effects",notice)
	button("Fullscreen · "+on_off(bool(profile.settings.fullscreen)),func() -> void:
		profile.settings.fullscreen=not profile.settings.fullscreen
		save_settings("Fullscreen"))
	button("Background detail · "+["Off","Low","Full"][int(profile.settings.background_detail)],func() -> void:
		profile.settings.background_detail=(int(profile.settings.background_detail)+1)%3
		save_settings("Background detail"))
	button("Reduced effects · "+on_off(bool(profile.settings.reduced_effects)),func() -> void:
		profile.settings.reduced_effects=not profile.settings.reduced_effects
		save_settings("Reduced effects"))
	button("Back",func() -> void: show_settings(return_state,"Display and effects"))
	focus_menu(focus)

func on_off(value: bool) -> String:
	return "On" if value else "Off"

func apply_window_mode() -> void:
	if DisplayServer.get_name()=="headless": return
	var mode: DisplayServer.WindowMode=DisplayServer.WINDOW_MODE_FULLSCREEN if bool(profile.settings.fullscreen) else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode()!=mode: DisplayServer.window_set_mode(mode)

func is_lobby_settings() -> bool:
	return active_save.is_empty() and return_state in ["startup_title","save_select"] and state in [
		"settings","controls_settings","display_settings","audio_settings","remap_settings"]
func show_audio_menu(focus_key: String = "volume") -> void:
	state="audio_settings"
	clear_menu("Audio", "Choose a level in 25% steps. Music follows your appearance and changes for boss fights.\n"+notice)
	for setting: String in ["volume","effects_volume","music_volume"]:
		var selected: String=setting
		var title: String={"volume":"Master","effects_volume":"Effects","music_volume":"Music"}[setting]
		button("%s volume: %d%%"%[title,roundi(float(profile.settings[setting])*100)],func() -> void: cycle_audio(selected),setting==focus_key)
	button("Test effects",func() -> void: audio.preview_effects())
	button("Back",func() -> void: show_settings(return_state,"Audio"))
func cycle_audio(setting: String) -> void:
	var value: float=float((floori(float(profile.settings[setting])*4)+1)%5)/4
	var lobby: bool=is_lobby_settings()
	if lobby: profile.settings[setting]=value
	if lobby or profile.set_audio_level(setting,value):
		audio.configure(profile.settings); notice="Audio level updated."; audio.play_cue("ui")
		if lobby: store_lobby_settings()
	else: notice=profile.error+" · Restore save access and try again."
	show_audio_menu(setting)
func restore_controls() -> void:
	InputRouter.setup()
	profile.settings.bindings={}
	remap_action=""
	notice="Default bindings restored."
	save_settings("Restore default bindings")
func save_settings(focus: String = "") -> void:
	var previous_state: String=state
	settings_focus=focus
	if is_lobby_settings() or state=="startup_title":
		store_lobby_settings()
		apply_saved_settings()
		return
	save_then(func() -> void:
		state=previous_state
		apply_saved_settings())
func store_lobby_settings() -> void:
	lobby_settings=profile.settings.duplicate(true)
	if not saves.write_defaults(lobby_settings):
		notice="Settings apply for this session. Restore access to save them."

func apply_saved_settings() -> void:
	InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone)); audio.configure(profile.settings)
	arena.queue_redraw()
	apply_window_mode()
	match state:
		"settings": show_settings(return_state)
		"controls_settings", "remap_settings": show_controls(settings_focus)
		"display_settings": show_display_settings(settings_focus)
		"audio_settings": show_audio_menu()
		"title": show_title()
		"hangar": show_shop(true)
		"shop": show_shop(false)
		"death": show_death()
		"boss_ready": show_boss_ready()
		"practice_menu": show_practice_menu()
		"practice_setup": show_practice_setup()
		"practice_result": show_practice_result()
		"era_reveal": show_era_reveal(Visuals.era(profile.highest_era),reveal_hangar)
		"visual_menu": show_visual_menu(visual_return)
		"pause":
			state=pause_previous; pause_game()
func settings_back() -> void:
	remap_action=""
	notice=""
	match return_state:
		"pause": return_to_pause("Settings")
		"startup_title":
			show_startup_title()
			focus_menu("Settings")
		"save_select":
			show_save_select()
			focus_menu("Settings")
		"practice_result":
			show_practice_result()
			focus_menu("Settings")
		"death":
			show_death()
			focus_menu("Settings")
		_:
			show_title()
			focus_menu("Settings")
func on_death() -> void:
	audio.play_cue("death")
	if run.practice: finish_practice(false); return
	reports.finish("died",run.health)
	death_loss=maxi(arena.lost_pending,run.pending)
	run.pending=0
	arena.active=false; profile.checkpoint={}; save_then(show_death)
func show_death() -> void:
	state="death"
	var offer: String="All three upgrade tracks are at their maximum rank."
	var cheapest: int=-1
	for index: int in range(3):
		if int(profile.levels[index])>=100000: continue
		if cheapest<0 or Rules.cost(int(profile.levels[index]))<Rules.cost(int(profile.levels[cheapest])):
			cheapest=index
	if cheapest>=0:
		var price: int=Rules.cost(int(profile.levels[cheapest]))
		offer="%s upgrade available for %d Bits."%[PilotDisplay.TRACKS[cheapest],price] if price<=profile.bits else "%d more Bits needed for %s."%[price-profile.bits,PilotDisplay.TRACKS[cheapest]]
	clear_menu("Signal lost","Wave %d   ·   Score %d\nWallet: %d banked Bits\n%d unbanked Bits lost in this encounter.\n\n%s"%[
		run.wave,run.score,profile.bits,death_loss,offer])
	button("Retry · Wave 1",new_run,true)
	if BUILD_MILESTONE>=2: button("Visit Hangar",func() -> void: enter_hangar("death"))
	button("Return to menu",show_title)
	button("Settings",func() -> void: show_settings("death"))
func _input(event: InputEvent) -> void:
	if quitting:
		get_viewport().set_input_as_handled()
		return
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and event.device==disconnected_controller and reconnect_neutral_frames>0:
		get_viewport().set_input_as_handled()
		return
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value)>0.5):
		input_gamepad=true
		active_controller=event.device
	elif event is InputEventKey and event.pressed:
		input_gamepad=false
		active_controller=-1
	if state=="save_error": return
	if event.is_echo(): return
	if event is InputEventKey and event.pressed and (event.keycode==KEY_F10 or event.physical_keycode==KEY_F10):
		if state!="profile_recovery":
			if active_save.is_empty() and not is_lobby_settings() and state!="startup_title":
				profile.settings.bindings={}
				InputRouter.setup()
				InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone))
				store_lobby_settings()
			else: restore_controls()
			get_viewport().set_input_as_handled()
		return
	if state=="remap_settings" and event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton):
		var escape: bool=event is InputEventKey and event.physical_keycode==KEY_ESCAPE
		var cancel_button: bool=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B
		if escape or cancel_button: cancel_remap()
		else:
			var action: String=remap_action
			if InputRouter.bind(action,event,profile.settings.bindings):
				remap_action=""
				notice="Binding saved."
				save_settings(InputRouter.LABELS[action])
			else:
				notice="That binding is already in use. Choose another."
				show_remap(action)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and state in ["combat","transition"]:
		notice=""
		pause_game()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back") and handle_back():
		get_viewport().set_input_as_handled()

func handle_back() -> bool:
	match state:
		"controls_settings": show_settings(return_state,"Controls")
		"audio_settings": show_settings(return_state,"Audio")
		"display_settings": show_settings(return_state,"Display and effects")
		"settings": settings_back()
		"playtest_report": close_playtest_report()
		"era_reveal": close_reveal()
		"visual_menu": close_visual_menu()
		"save_delete_confirm", "manage_pilot", "save_delete_list", "save_select": close_pilots()
		"profile_recovery": show_save_select()
		"new_run_confirm": cancel_new_run()
		"leave_run": return_to_pause("Return to menu")
		"hangar": close_hangar()
		"practice_menu": show_title()
		"practice_setup", "practice_result": show_practice_menu()
		"pause": focus_menu("Resume")
		_: return false
	return true
func _physics_process(delta: float) -> void:
	if arena==null: return
	update_reconnected_controller()
	if not get_tree().paused:
		bank_remaining=maxf(0,bank_remaining-delta)
		reveal_preview_left=maxf(0,reveal_preview_left-delta)
	if state=="combat": update_lesson(delta)
	if state=="transition" and not get_tree().paused:
		transition_time=maxf(0,transition_time-delta); update_portal_animation()
		if transition_time<=0 and InputRouter.movement_neutral() and not Input.is_action_pressed("fire"):
			arena.player_x=run.entry_x; arena.movement_armed=true; start_encounter()
	update_hud()
	sync_audio()
func update_hud() -> void:
	if hud==null or not hud.visible: return
	var era: int=profile.display_era()
	var accent: Color=Visuals.accent(era)
	var rail: String=Rules.RAILS[run.rail].capitalize()+" rail"
	hud.text="%s  ·  %s"%["Wave %d"%run.wave,rail]
	if run.practice: hud.text="PRACTICE  ·  %s  ·  Wave %d  ·  %s"%[
		Rules.ENEMY_NAMES[run.practice_boss],run.wave,rail]
	if bank_remaining>0 and state=="combat": hud.text+="    "+bank_message
	var max_hull: float=Rules.max_health(profile.levels)
	hull_value.text="%s / %d"%[str(roundi(run.health)) if is_equal_approx(run.health,roundf(run.health)) else String.num(run.health,2),roundi(max_hull)]
	hull_meter.max_value=max_hull
	hull_meter.value=run.health
	hull_meter.get_theme_stylebox("fill").bg_color=Visuals.threat(era) if run.health<=max_hull*0.25 else accent
	pulse_value.text="Ready" if arena.pulse_timer<=0 else "%ds"%ceili(arena.pulse_timer)
	pulse_value.modulate=accent if arena.pulse_timer<=0 else Color("d7e1eb")
	pulse_meter.max_value=Rules.cooldown(profile.levels)
	pulse_meter.value=pulse_meter.max_value-arena.pulse_timer
	pulse_meter.get_theme_stylebox("fill").bg_color=accent
	flight_value.text="Targets  %d\nScore    %d"%[arena.targets_remaining(),run.score]
	var actor: Actor=arena.boss_actor()
	boss_bar.visible=actor!=null and state in ["combat","pause","leave_run"]
	sidebar.text=""
	if actor!=null and boss_bar.visible:
		boss_bar.max_value=actor.max_hp; boss_bar.value=actor.hp
		boss_bar.get_theme_stylebox("fill").bg_color=Visuals.threat(era)
		var status: String=""
		match actor.kind:
			8: status=SwarmMother.status(actor)
			9: status=PrismWarden.status(actor)
			10: status=ScrapColossus.status(actor)
			11: status=ChaosEngine.status(actor)
		sidebar.text="%s\n%s"%[Rules.ENEMY_NAMES[actor.kind].to_upper(),status]
		if actor.kind==10:
			for index: int in range(2):
				var pod: Dictionary=actor.parts[index]
				sidebar.text+="\n%s %s"%[pod.name,"BROKEN" if float(pod.hp)<=0 else "%d/%d"%[ceili(float(pod.hp)),ceili(float(pod.max_hp))]]
			var core: Dictionary=actor.parts[2]
			sidebar.text+="\nCORE %d/%d"%[ceili(float(core.hp)),ceili(float(core.max_hp))] if ScrapColossus.weapons(actor).is_empty() else "\nCORE SHIELDED"
		elif actor.kind==11: sidebar.text+="\n"+ChaosEngine.action_status(actor)
	elif run.kind=="regular" and arena.active and arena.spawn_index>0:
		sidebar.text="CLEAR ESCORTS"
	hint.text=lesson_text() if state=="combat" and run.kind=="normal" else ""
	var enemy: int=int({"guardian":4,"splitter":5,"lancer":7}.get(lesson_key,-1))
	tutorial_art.visible=hud.visible and state=="combat" and run.kind=="normal" and enemy>=0
	if tutorial_art.visible: tutorial_art.texture=Visuals.enemy_portrait(era,enemy)

func queue_lesson(key: String) -> void:
	if run.practice or key in profile.settings.hints_seen or key==lesson_key or key in lesson_queue: return
	lesson_queue.append(key)

func update_lesson(delta: float) -> void:
	if run.practice: return
	if run.wave==1 and arena.elapsed>0.4: queue_lesson("move")
	if run.wave==1 and arena.elapsed>4: queue_lesson("fire")
	if run.wave<=2 and arena.elapsed>9: queue_lesson("pulse")
	if lesson_left>0:
		lesson_left=maxf(0,lesson_left-delta)
	elif not lesson_queue.is_empty():
		lesson_key=lesson_queue.pop_front()
		profile.settings.hints_seen.append(lesson_key)
		lesson_left=4.75
	else: lesson_key=""

func lesson_text() -> String:
	match lesson_key:
		"move":
			var actions: Array=["move_left","move_right"] if run.rail%2==0 else ["move_up","move_down"]
			return "Move along the rail.\n%s\n%s"%[InputRouter.binding_text(actions[0],input_gamepad),InputRouter.binding_text(actions[1],input_gamepad)]
		"fire":
			if bool(profile.settings.auto_fire): return "Auto-fire is on. Line up with a target."
			return "Hold %s to fire."%InputRouter.binding_text("fire",input_gamepad)
		"pulse": return "%s unleashes Pulse and clears hostile shots."%InputRouter.binding_text("special",input_gamepad)
		"return": return "The escaped target returns from the entrance edge. Destroy it to clear the wave."
		"guardian": return "Guardian\nDestroy it to drop the shields on nearby targets."
		"splitter": return "Splitter\nFinish both fragments after it breaks apart."
		"lancer": return "Lancer\nMove out of the marked lane before it fires."
	return ""
func controller_changed(device: int, connected: bool) -> void:
	if connected and device==disconnected_controller:
		reconnect_neutral_frames=2
	elif not connected and device==active_controller:
		disconnected_controller=device
		reconnect_neutral_frames=0
		active_controller=-1
		notice="Controller disconnected. Reconnect or use the keyboard to resume."
		pause_game()

func update_reconnected_controller() -> void:
	if reconnect_neutral_frames<=0: return
	for button_index: int in range(JOY_BUTTON_MAX):
		if Input.is_joy_button_pressed(disconnected_controller,button_index):
			reconnect_neutral_frames=2
			return
	for axis: int in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		if absf(Input.get_joy_axis(disconnected_controller,axis))>=0.2:
			reconnect_neutral_frames=2
			return
	reconnect_neutral_frames-=1
	if reconnect_neutral_frames==0: disconnected_controller=-1
func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready(): notice="Window lost focus."; pause_game()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready(): quit_game()
func quit_game() -> void:
	if quitting: return
	if active_save.is_empty(): finish_quit(); return
	if profile.load_blocked: finish_quit(); return
	if state=="save_error": return
	reports.finish("quit",run.health); reports.flush()
	if run.practice: finish_quit(); return
	save_then(finish_quit)
func finish_quit() -> void:
	if quitting: return
	quitting=true; get_tree().paused=true; audio.set_process(false); audio.reset()
	# Let the audio thread retire stopped playback before destroying the engine.
	var tree: SceneTree=get_tree()
	await tree.create_timer(0.5,true,false,true).timeout
	tree.quit()
