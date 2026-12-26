extends Control
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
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
var menu_footer: VBoxContainer
var menu_title: Label
var menu_body: Label
var arcade_copy: PackedStringArray
var result_labels: Array
var result_values: Array
var result_summary: String
var result_note: String
var hud: FlightHUD
var boss_bar: ProgressBar
var sidebar: Label
var hint: Label
var state: String = "title"
var return_state: String = "title"
var remap_action: String = ""
var cabinet_inputs: Array[Dictionary]=[]
var captured_axis := -1
var cabinet_cancel_device := -1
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
var practice_era: int = -1
var practice_era_row: Button
var practice_seed: int = 0
var practice_rush := false
const RushBoard := preload("res://scripts/ui/rush_board.gd")
var rush_board := RushBoard.new()
var rush_notice := ""
var rush_board_button: Button
var ghost_button: Button
const PilotEntry := preload("res://scripts/ui/pilot_entry.gd")
var pilot_entry: PilotEntry
const Exchange := preload("res://scripts/ui/ghost_exchange.gd")
var exchange := Exchange.new()
var ghost_dialog: FileDialog
var practice_won: bool = false
var reveal_hangar: bool = false
var reveal_button: Button
const EraGallery := preload("res://scripts/ui/era_gallery.gd")
var gallery: EraGallery
var replay_choice: int
var replay_track: int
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
var early_palettes: Array[ShaderMaterial] = []
var save_state_before: String = ""
var hull_value: Label
var pulse_value: Label
var flight_value: Label
func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name()!="headless":
		get_window().size_changed.connect(fit_playfield)
		fit_playfield()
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
	audio=$GameAudio
	audio.configure(profile.settings)
	viewport=$Playfield/Viewport
	arena=$Playfield/Viewport/Arena
	arena.process_mode=Node.PROCESS_MODE_PAUSABLE
	arena.profile=profile; arena.run=run; arena.reports=reports
	arena.cleared.connect(encounter_cleared); arena.died.connect(on_death); arena.cue.connect(play_arena_cue); arena.lesson.connect(queue_lesson)
	display=$Playfield/Display; display.texture=viewport.get_texture()
	hud=$HUD; boss_bar=hud.boss_health; sidebar=hud.sidebar; hint=hud.hint
	hull_meter=hud.hull_meter; pulse_meter=hud.pulse_meter; hull_value=hud.hull_value; pulse_value=hud.pulse_value; flight_value=hud.flight_value; tutorial_art=hud.tutorial_art
	dimmer=$Dimmer
	dimmer.color=Color(0.015,0.02,0.04,0.72)
	pilot_art=$PilotPreview
	menu=$Menu
	menu_scroll=$Menu/Shell/ScrollContainer
	menu_box=$Menu/Shell/ScrollContainer/MenuBox
	menu_footer=$Menu/Shell/Footer
	menu_title=$Menu/Shell/ScrollContainer/MenuBox/ScreenTitle
	menu_body=$Menu/Shell/ScrollContainer/MenuBox/ScreenBody
	menu_body.draw.connect(func() -> void:
		if state in ["death","practice_result"]:
			Arcade.results(menu_body,result_labels,result_values,result_summary,result_note,run if state=="practice_result" and run.show_splits else null)
			return
		for i in range(arcade_copy.size()):
			Arcade.centered(menu_body,arcade_copy[i],Vector2(menu_body.size.x/2,12+i*24),2,Arcade.MUTED))
	title_art=$TitleArtwork
	title_art.rush_board=rush_board
	rush_board.series_requested.connect(race_practice_series)
	title_art.exchange=exchange
	title_art.profile=profile
	title_art.z_index=1
	transition_overlay=$ChaosTransition
	transition_overlay.z_index=1; transition_overlay.hide()
	Input.joy_connection_changed.connect(controller_changed)
	get_tree().auto_accept_quit=false
	for era in range(2):
		var palette := ShaderMaterial.new()
		palette.shader=preload("res://scripts/presentation/cabinet_palette.gdshader")
		palette.set_shader_parameter("era",era)
		early_palettes.append(palette)
	for surface: Control in [menu, hud, pilot_art, title_art, transition_overlay]:
		inherit_palette(surface)
	if active_save.is_empty(): show_save_select()
	else: show_title()
	update_hud()
# Setup previews the next fight. Paused menus and results use the active run.
func presentation_era() -> int:
	if state in ["rush_board","ghost_exchange"]: return rush_board.era
	if state in ["practice_menu","practice_setup"] and practice_era>=0 and practice_era<=profile.highest_era:
		return practice_era
	return run.display_era(profile)

func clear_menu(title: String, text_value: String) -> void:
	rush_board.clear_actions()
	if pilot_entry!=null:
		pilot_entry.hide()
		pilot_entry.queue_free()
		pilot_entry=null
	if state!="era_reveal":
		pilot_art.reveal=null
		reveal_button=null
	if gallery!=null:
		gallery.hide()
		gallery.queue_free()
		gallery=null
	menu_body.self_modulate=Color.WHITE
	for node: Node in menu_box.get_children():
		if node==menu_title or node==menu_body: continue
		if node is Control: node.release_focus()
		menu_box.remove_child(node)
		node.queue_free()
	for node: Node in menu_footer.get_children():
		if node is Control: node.release_focus()
		menu_footer.remove_child(node)
		node.queue_free()
	menu_footer.hide()
	menu_scroll.scroll_vertical=0
	menu_scroll.follow_focus=true
	menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	menu_box.add_theme_constant_override("separation",8)
	pilot_art.mode=""
	pilot_art.queue_redraw()
	var arcade: bool=state in Arcade.SCREENS
	var home: bool=state=="title"
	var hangar: bool=state in ["hangar","shop"]
	var style := menu_style(Visuals.panel(presentation_era()),Visuals.trim(presentation_era()),1,20)
	if arcade:
		style.draw_center=false
		style.set_border_width_all(0)
		style.set_content_margin_all(0)
		layout_arcade()
		title_art.notice=notice if home else ""
		if state!="era_reveal":
			title_art.configure(state,title,profile,input_gamepad,remap_action=="arcade")
			if run.practice or state in ["practice_menu","practice_setup","rush_board","ghost_exchange"]:
				title_art.preview_era=presentation_era()
	else:
		menu.position=Vector2(237,147)
		menu_scroll.custom_minimum_size=Vector2(576,510)
		if state in ["new_run_confirm","save_error"]:
			menu.position=Vector2(267,235)
			menu_scroll.custom_minimum_size=Vector2(520,300)
	menu.add_theme_stylebox_override("panel",style)
	menu_title.text=title
	menu_title.add_theme_font_size_override("font_size",30)
	menu_title.modulate=Visuals.accent(presentation_era())
	menu_title.visible=not arcade
	menu_body.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if arcade else HORIZONTAL_ALIGNMENT_LEFT
	menu_body.text=text_value
	menu_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_body.custom_minimum_size.x=340
	menu_body.add_theme_font_size_override("font_size",17)
	menu_body.visible=not home and not hangar and state!="boss_ready" and not text_value.is_empty()
	arcade_copy.clear()
	var results: bool=state in ["death","practice_result"]
	if arcade and menu_body.visible and not results and state!="playtest_report":
		arcade_copy=Arcade.wrap_copy(text_value,menu_scroll.custom_minimum_size.x)
	menu_body.custom_minimum_size.y=180 if results else arcade_copy.size()*24
	if state=="practice_result" and run.show_splits: menu_body.custom_minimum_size.y=301
	menu_body.add_theme_color_override("font_color",Color("d1dce7") if arcade_copy.is_empty() and not results else Color.TRANSPARENT)
	menu_body.queue_redraw()
	menu_title.queue_redraw()
	menu.reset_size()
	show_layers()
	apply_presentation()
func layout_arcade() -> void:
	var rect := Rect2(210,294,680,416)
	var spacing := 16
	match state:
		"title": rect=Rect2(244,416,612,350); spacing=8
		"practice_menu": rect=Rect2(48,212,470,520); spacing=12
		"practice_setup": rect=Rect2(48,246,470,464); spacing=15 if practice_rush else 22
		"era_reveal": rect=Rect2(110,657,880,144); spacing=22
		"boss_ready": rect=Rect2(330,651,440,80)
		"practice_result":
			rect=Rect2(126,158,848,624) if run.show_splits else Rect2(126,190,848,552)
			spacing=5 if run.rush_index>=0 or run.rival_id=="practice_friend" else 11 if run.practice_leg>=0 else 14
		"rush_board": rect=Rect2(35,325,388,256); spacing=3 if rush_board.page_count()>1 or rush_board.boss_filter else 10
		"ghost_exchange": rect=Rect2(46,344,452,367); spacing=13
		"death": rect=Rect2(126,244,848,480); spacing=18
		"hangar","shop": rect=Rect2(50,344,458,284); spacing=12
		"save_select","save_delete_list":
			if title_art.first_pilot:
				rect=Rect2(182,435,736,300); spacing=22
			elif title_art.pilot_count <= 2:
				rect=Rect2(182,225,736,530); spacing=18
			else:
				rect=Rect2(182,144,736,606); spacing=10
		"pause","leave_run": rect=Rect2(218,357,664,235)
		"controls_settings": rect=Rect2(174,137,752,628); spacing=4
		"visual_menu": rect=Rect2(38,205,484,520); spacing=8
		"playtest_report": rect=Rect2(178,192,744,540); spacing=8
	menu.position=rect.position
	menu_scroll.custom_minimum_size=rect.size
	menu_box.add_theme_constant_override("separation",spacing)

func button(text_value: String, callback: Callable, focus: bool = false, action_id: String = "") -> Button:
	var item := Button.new()
	item.use_parent_material=true
	item.set_meta("action_id", action_id if not action_id.is_empty() else text_value.to_lower().replace(" ","_"))
	item.text=text_value
	item.alignment=HORIZONTAL_ALIGNMENT_LEFT
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	item.custom_minimum_size.y=40
	item.add_theme_font_size_override("font_size",18)
	if state in Arcade.SCREENS:
		Arcade.decorate(item,state)
	else:
		var era_value: int=presentation_era()
		var accent: Color=Visuals.accent(era_value)
		item.add_theme_stylebox_override("normal",menu_style(Visuals.background(era_value),Color(accent,0.54),1,12))
		item.add_theme_stylebox_override("hover",menu_style(Visuals.panel(era_value).lightened(0.13),accent,1,12))
		item.add_theme_stylebox_override("focus",menu_style(accent,Color.WHITE,3,12))
		item.add_theme_stylebox_override("pressed",menu_style(accent.darkened(0.2),Color.WHITE,3,12))
		item.add_theme_color_override("font_focus_color",Color("080d16"))
		item.add_theme_color_override("font_pressed_color",Color("080d16"))
		item.add_theme_color_override("font_hover_pressed_color",Color("080d16"))
	item.pressed.connect(func() -> void:
		if item.get_parent()!=menu_box and item.get_parent()!=menu_footer and (gallery==null or item.get_parent()!=gallery.actions): return
		if not item.is_visible_in_tree() or item.disabled: return
		if action_id!="test_effects": audio.play_cue("ui")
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

func show_layers() -> void:
	update_palette()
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
	title_art.visible=state in Arcade.SCREENS and state!="era_reveal"
	pilot_art.visible=state in ["hangar","shop","boss_ready","practice_menu","practice_setup","era_reveal","visual_menu"]
	menu.visible=state not in ["combat","transition"]
	queue_redraw()
func apply_presentation() -> void:
	var era_value: int=presentation_era()
	if menu!=null:
		var style: StyleBoxFlat=menu.get_theme_stylebox("panel") as StyleBoxFlat
		if style!=null: style.bg_color=Visuals.panel(era_value); style.border_color=Visuals.trim(era_value)
	sync_audio()
	queue_redraw()
func sync_audio() -> void:
	if quitting or audio==null or arena==null: return
	# Rebuilding the gallery must not interrupt its track with the saved menu theme.
	if state=="visual_menu" and gallery==null: return
	var mode: String="boss" if state=="practice_setup" else "menu"
	if state=="transition" or (get_tree().paused and pause_previous=="transition" and state!="save_error"): mode="shift"
	elif arena.active and (state=="combat" or get_tree().paused): mode="combat" if run.kind=="normal" else "boss"
	if state in ["save_select","save_delete_list","save_delete_confirm","profile_recovery"]: mode="menu"
	var era: int=presentation_era()
	if state=="era_reveal" and pilot_art.reveal!=null:
		era=pilot_art.reveal.target
		if pilot_art.reveal.elapsed<PilotDisplay.EraReveal.HANDOFF: mode="unlock"
	if state=="visual_menu" and gallery!=null and not get_tree().paused:
		era=gallery.era
		mode=EraGallery.TRACKS[gallery.track]
	var progress := 0.0
	if era==0 and mode=="combat" and not arena.plan.is_empty():
		progress=1.0-float(arena.targets_remaining())/arena.plan.size()
	elif era==0 and mode=="boss":
		var boss := arena.boss_actor()
		if boss!=null and boss.max_hp>0: progress=1.0-boss.hp/boss.max_hp
	if state!="audio_settings": audio.stop_preview()
	audio.set_context(era,mode,get_tree().paused,progress)
func play_arena_cue(name_value: String) -> void:
	if quitting: return
	sync_audio(); audio.play_cue(name_value)
func _draw() -> void:
	var era_value: int=presentation_era()
	var flight := display != null and display.visible
	var background := Arcade.SHADOW if flight else Visuals.background(era_value)
	draw_rect(Rect2(0,0,1100,860),Color("080a0a") if era_value<2 else background)

func show_art(mode: String, boss: int = -1) -> void:
	pilot_art.profile=profile
	pilot_art.mode=mode
	if boss>=0:
		pilot_art.boss=boss
		pilot_art.boss_era=presentation_era()
	pilot_art.briefing=state=="boss_ready"
	pilot_art.queue_redraw()
func focus_button(item: Button) -> void:
	if is_instance_valid(item) and item.is_inside_tree() and item.is_visible_in_tree() and not item.disabled: item.grab_focus()
# Only the interface inherits this material. Combat renders its own era assets.
func inherit_palette(parent: Control) -> void:
	for child in parent.get_children():
		if child is Control:
			child.use_parent_material=true
			inherit_palette(child)

func update_palette() -> void:
	var era := presentation_era()
	if state=="era_reveal" and pilot_art.reveal!=null: era=pilot_art.reveal.stage_era()
	if state=="visual_menu" and gallery!=null: era=gallery.era
	for surface: Control in [menu,hud,pilot_art,title_art,transition_overlay]:
		surface.material=early_palettes[era] if era<early_palettes.size() else null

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
	var preferred := 0
	var last := saves.remembered_pilot()
	if not deleting and last.has("identity"):
		for i in range(entries.size()):
			if entries[i].id==last.id and saves.pilot_identity(last.id)==last.identity:
				preferred=i
	var summary := "Choose a pilot to continue." if free>0 else "All three numbered slots are occupied."
	if entries.is_empty(): summary="A universe rebuilt one bit at a time."
	if deleting: summary="Choose a pilot to rename or delete."
	if not notice.is_empty(): summary+="\n"+notice
	title_art.pilot_count=entries.size()
	clear_menu("Manage pilot" if deleting else "Select pilot",summary)
	for index: int in range(entries.size()):
		var entry: Dictionary=entries[index]
		var id: String=entry.id
		var card: Button=button("%s\n%s"%[entry.title,entry.summary],func() -> void:
			if deleting: show_manage_pilot(id)
			else: load_save(id),index==preferred)
		card.custom_minimum_size.y=72
		card.add_theme_font_size_override("font_size",16)
		var candidate: Profile=entry.profile
		if not candidate.load_blocked:
			var era := candidate.display_era()
			card.icon=Visuals.ship_icon(era,candidate.levels)
			card.use_parent_material=false
			card.material=early_palettes[era] if era<early_palettes.size() else null
	if not deleting:
		if free>0: button("Create pilot",show_name_entry,entries.is_empty())
		if not entries.is_empty(): button("Manage pilot",func() -> void: show_save_select(true))
		button("Settings",func() -> void: show_settings("save_select"))
		button("Quit",quit_game)
	if deleting or saves.exists(pilots_return): button("Back",close_pilots)

func close_pilots() -> void:
	if state in ["save_delete_list","manage_pilot","save_delete_confirm"]:
		show_save_select()
		focus_menu("Manage pilot")
	elif saves.exists(pilots_return):
		load_save(pilots_return)
	else:
		focus_menu("Quit")

func show_manage_pilot(id: String) -> void:
	if not saves.exists(id):
		show_save_select(true)
		return
	state="manage_pilot"
	clear_menu("Manage pilot",saves.title(id).to_upper())
	button("Back",func() -> void: show_save_select(true),true)
	button("Rename pilot",show_name_entry.bind(id))
	button("Delete "+saves.title(id)+"…",func() -> void: show_delete_confirmation(id))

func show_name_entry(id: String = "") -> void:
	state="pilot_name"
	clear_menu("Enter name" if id.is_empty() else "Rename pilot","")
	menu.hide()
	pilot_entry=PilotEntry.new()
	title_art.add_child(pilot_entry)
	pilot_entry.setup(saves,id)
	pilot_entry.submitted.connect(save_pilot_name)
	pilot_entry.cancelled.connect(cancel_name_entry)
	pilot_entry.changed.connect(audio.play_cue.bind("ui"))

func cancel_name_entry() -> void:
	if pilot_entry.target.is_empty():
		show_save_select()
		focus_menu("Create pilot")
	else:
		show_manage_pilot(pilot_entry.target)
		focus_menu("Rename pilot")

func save_pilot_name(chosen: String) -> void:
	var id := pilot_entry.target
	if id.is_empty():
		id=saves.create_slot(lobby_settings,chosen)
		if not id.is_empty():
			load_save(id)
			return
	elif pilot_entry.identity==saves.pilot_identity(id) and saves.rename_pilot(id,chosen):
		show_manage_pilot(id)
		return
	pilot_entry.message="COULD NOT SAVE NAME  ·  CHECK SAVE ACCESS"
	pilot_entry.queue_redraw()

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
	practice_era=-1
	practice_rush=false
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
	title_art.pilot=pilot
	title_art.queue_redraw()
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
	for container: VBoxContainer in [menu_box,menu_footer]:
		for node: Node in container.get_children():
			if node is Button and (node.text.begins_with(prefix) or str(node.get_meta("action_id", ""))==prefix.to_lower()):
				focus_button.call_deferred(node)
				return

func menu_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	nodes.append_array(rush_board.race_buttons.values())
	nodes.append_array(rush_board.train_buttons.values())
	nodes.append_array(rush_board.leg_buttons)
	if rush_board.race_all!=null: nodes.append(rush_board.race_all)
	nodes.append_array(menu_box.get_children())
	nodes.append_array(menu_footer.get_children())
	if gallery!=null: nodes.append_array(gallery.actions.get_children())
	return nodes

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
	if state=="pause": practice_era=-1
	prepare_practice_menu()
	state="practice_menu"
	clear_menu("Boss practice", "Choose a boss or take on all four.\nYour saved run stays intact.\nRush times are saved separately.")
	show_practice_preview()
	for kind: int in Rules.PRACTICE_BOSSES:
		var item: Button=button(Rules.ENEMY_NAMES[kind],func() -> void: select_practice_boss(kind),not practice_rush and kind==practice_boss)
		item.custom_minimum_size.y=60
		item.icon=Visuals.enemy_portrait(presentation_era(),kind)
		item.add_theme_constant_override("icon_max_width",48)
		item.focus_entered.connect(func() -> void: show_art("boss",kind))
	var rush := button("Boss Rush",select_boss_rush,practice_rush,"boss_rush")
	rush.custom_minimum_size.y=60
	rush.focus_entered.connect(func() -> void: show_art("rush",Rules.RUSH_ORDER[0]))
	button("Back",show_title)

func show_practice_preview() -> void:
	show_art("rush" if practice_rush else "boss",practice_boss)

func select_boss_rush() -> void:
	practice_rush=true
	show_practice_setup()

func select_practice_boss(kind: int) -> void:
	if kind not in Rules.PRACTICE_BOSSES: return
	practice_rush=false
	if kind!=practice_boss: practice_wave=int(Rules.PRACTICE_BOSSES[kind].wave)
	practice_boss=kind; show_practice_setup()
func show_practice_setup(focus: String = "Start") -> void:
	prepare_practice_menu(); state="practice_setup"
	clear_menu("Boss Rush" if practice_rush else "Practice setup", "Your ship\nHull %d / Weapons %d / Chaos Core %d"%[int(profile.levels[0]),int(profile.levels[1]),int(profile.levels[2])])
	show_practice_preview()
	button("Start rush" if practice_rush else "Start practice",func() -> void: start_practice())
	if practice_rush:
		ghost_button=button("Race PB ghost",start_practice.bind(false,true),false,"race_ghost")
	button("Strength · Wave %d"%practice_wave,func() -> void:
		practice_wave=Rules.PRACTICE_WAVES[(Rules.PRACTICE_WAVES.find(practice_wave)+1)%Rules.PRACTICE_WAVES.size()]
		show_practice_setup("Strength"))
	button("Starting rail · "+Rules.RAILS[practice_rail].capitalize(),func() -> void:
		practice_rail=(practice_rail+1)%4
		show_practice_setup("Starting rail"))
	practice_era_row=button("Era",cycle_practice_era,false,"practice_era")
	practice_era_row.set_meta("unlocked",profile.highest_era+1)
	if profile.highest_era==0:
		practice_era_row.disabled=true
		practice_era_row.focus_mode=Control.FOCUS_NONE
	if practice_rush:
		rush_board.personal.read(profile.path)
		rush_board_button=button("Leaderboard",open_rush_board,false,"leaderboard")
	else:
		button("Choose another boss",show_practice_menu)
	refresh_practice_era()
	button("Back",show_practice_menu)
	focus_menu(focus)
func refresh_practice_era() -> void:
	var era := presentation_era()
	practice_era_row.text="Era · "+str(Rules.DATA.era_names[era])
	practice_era_row.set_meta("era",era)
	if practice_rush:
		var best := rush_board.personal.best(era,practice_wave)
		var value := "Best "+RunState.format_rush_time(best) if best>0 else "No time yet"
		rush_board_button.text="Leaderboard · "+("Unavailable" if rush_board.personal.unavailable else value)
		var available := rush_board.personal.replay(era,practice_wave)!=null
		if ghost_button.has_focus() and not available: focus_menu("Start rush")
		ghost_button.disabled=not available
		ghost_button.focus_mode=Control.FOCUS_ALL if available else Control.FOCUS_NONE
		ghost_button.text="Race PB ghost"
		if not available:
			var requirement := "Tie or beat PB" if best>0 else "Clear to unlock"
			ghost_button.text="PB ghost · "+("Unavailable" if rush_board.personal.unavailable else requirement)

func cycle_practice_era(step: int = 1) -> void:
	if state!="practice_setup" or profile.highest_era==0: return
	practice_era=posmod(presentation_era()+step,profile.highest_era+1)
	refresh_practice_era()
	title_art.preview_era=practice_era
	title_art.queue_redraw()
	show_practice_preview()
	update_palette()
	sync_audio()
	queue_redraw()

func start_practice(repeat_pattern: bool = false, race_ghost: bool = false) -> void:
	if profile.load_blocked: show_profile_recovery(); return
	if state=="save_error" or practice_boss not in Rules.PRACTICE_BOSSES: return
	if practice_wave not in Rules.PRACTICE_WAVES or practice_rail not in range(4): return
	var opponent: RunState.Ghost
	if practice_rush: rush_board.personal.read(profile.path)
	if race_ghost:
		if not practice_rush: return
		opponent=rush_board.personal.replay(presentation_era(),practice_wave)
		if opponent==null:
			show_practice_setup()
			return
	elif not repeat_pattern or practice_seed==0:
		var previous_seed: int=practice_seed
		var rng := RandomNumberGenerator.new(); rng.randomize(); practice_seed=rng.randi_range(1,100000000)
		if practice_seed==previous_seed: practice_seed=practice_seed%100000000+1
	begin_practice_run(opponent)

func race_local_ghost(id: String) -> void:
	if state!="rush_board" or not practice_rush or not rush_board.local or id==active_save: return
	if profile.load_blocked: show_profile_recovery(); return
	if rush_board.era not in range(profile.highest_era+1) or rush_board.wave not in Rules.PRACTICE_WAVES: return
	var leg := rush_board.boss_index if rush_board.local_practice else -1
	var opponent: RunState.Ghost
	var targets: Array[int]=[]
	if leg>=0:
		opponent=rush_board.practice_opponent(saves,id)
		if opponent!=null:
			targets.append(rush_board.practice_pilots[id].best(rush_board.era,rush_board.wave,rush_board.selected_boss))
	else:
		var records := rush_board.opponent(saves,id)
		if records!=null:
			opponent=records.replay(rush_board.era,rush_board.wave)
			targets=records.targets(rush_board.era,rush_board.wave)
	if opponent==null:
		rush_board.open(saves,active_save,profile,rush_board.previous,rush_board.era,rush_board.wave)
		show_local_board(leg,"PILOT OR TIME CHANGED  ·  CHOOSE A GHOST AGAIN")
		return
	audio.play_cue("ui")
	practice_era=rush_board.era
	practice_wave=rush_board.wave
	begin_practice_run(opponent,targets,id,saves.pilot_name(id),leg)

func retry_rival() -> void:
	# Rematch the exact replay, even after setting a new personal record.
	if run.series:
		begin_practice_run(run.series_ghosts[0],run.rush_targets,run.rival_id,run.rival_label,0,run.series_ghosts)
		return
	begin_practice_run(run.ghost,run.rush_targets,run.rival_id,run.rival_label,run.practice_leg)

func race_practice_ghost(leg: int) -> void:
	if not practice_rush or leg not in range(Rules.RUSH_ORDER.size()): return
	if profile.load_blocked: show_profile_recovery(); return
	var era := rush_board.era
	var wave := rush_board.wave
	var retry := state=="practice_result" and run.practice_leg==leg and run.rival_id.is_empty()
	if retry:
		era=run.practice_era
		wave=run.wave
	elif state!="rush_board" or rush_board.mode!=RushBoard.Mode.PRACTICE or not rush_board.race_buttons.has(leg):
		return
	if era not in range(profile.highest_era+1) or wave not in Rules.PRACTICE_WAVES: return
	var records := rush_board.practice
	var boss := Rules.RUSH_ORDER[leg]
	var displayed := records.replay(era,wave,boss) if not retry else null
	var previous := records.best(era,wave,boss)
	records.read(profile.path)
	var opponent := records.replay(era,wave,boss)
	var time := records.best(era,wave,boss)
	if opponent==null or (not retry and (previous!=time or not opponent.same_recording(displayed))):
		if retry:
			open_practice_bests()
		else:
			rush_board.refresh()
			show_rush_board("board")
		rush_board.message="PRACTICE GHOST CHANGED  ·  CHOOSE AGAIN"
		return
	audio.play_cue("ui")
	practice_era=era
	practice_wave=wave
	begin_practice_run(opponent,[time],"","",leg)

func begin_practice_run(opponent: RunState.Ghost, targets: Array[int] = [], rival_id: String = "", rival_label: String = "", leg: int = -1, series: Array[RunState.Ghost] = []) -> void:
	rush_board.leave()
	if opponent!=null: practice_seed=opponent.seed_value
	run=RunState.new()
	run.practice=true
	run.series_ghosts=series
	run.practice_leg=leg
	run.set_practice_boss(Rules.RUSH_ORDER[maxi(0,leg)] if practice_rush else practice_boss)
	run.practice_era=practice_era
	run.wave=practice_wave; run.rail=practice_rail; run.seed_value=practice_seed
	if practice_rush:
		run.rush_targets=rush_board.personal.targets(run.display_era(profile),run.wave) if leg<0 and rival_id.is_empty() else targets
		run.rival_id=rival_id
		run.rival_label=rival_label
		run.ghost=opponent
		if leg<0: run.rush_index=0
	run.run_id="practice-"+str(Time.get_ticks_usec()); run.health=Rules.max_health(profile.levels)
	arena.run=run; arena.player_x=192; arena.pulse_timer=0; arena.movement_armed=false; arena.fire_armed=false
	begin_practice_fight()

func begin_practice_fight() -> void:
	if run.practice_leg>=0:
		arena.player_x=run.ghost.position_at(0)
		run.practice_best=rush_board.practice.best(run.practice_era,run.wave,run.practice_boss)
	if practice_rush:
		run.recording=RunState.Ghost.new()
		run.recording.begin(run.seed_value,profile.levels,arena.player_x)
	begin_saved_encounter(run.series and run.practice_leg>0)

func advance_practice_series() -> bool:
	run.rush_splits.append(run.series_time())
	if rush_board.practice.unavailable or rush_board.practice.save_failed:
		run.series_save_failed=true
	elif run.practice_best==0 or run.rush_centiseconds()<run.practice_best:
		run.series_pbs+=1
	if run.practice_leg+1>=run.series_ghosts.size(): return false
	run.practice_leg+=1
	run.set_practice_boss(Rules.RUSH_ORDER[run.practice_leg])
	run.ghost=run.series_ghosts[run.practice_leg]
	run.seed_value=run.ghost.seed_value
	run.practice_seconds=0
	run.health=Rules.max_health(profile.levels)
	arena.pulse_timer=0
	begin_practice_fight()
	return true

func finish_practice(won: bool) -> void:
	reports.finish("cleared" if won else "died",run.health)
	arena.active=false
	run.pending=0
	run.score=0
	if won and run.rush_index>=0:
		run.rush_splits.append(run.rush_centiseconds())
	if won and run.rush_index>=0 and run.rush_index+1<Rules.RUSH_ORDER.size():
		run.rush_index+=1
		run.set_practice_boss(Rules.RUSH_ORDER[run.rush_index])
		begin_saved_encounter(true)
		return
	practice_won=won
	rush_notice=""
	if won and run.practice_leg>=0:
		rush_notice=rush_board.practice.record_clear(saves,profile,run)
		if run.series:
			if advance_practice_series(): return
			rush_notice=rush_board.series_records.record(saves,profile,run)
	elif won and run.rush_index==Rules.RUSH_ORDER.size()-1:
		rush_notice=rush_board.personal.record(saves,profile,run)
	arena.clear_transients()
	show_practice_result()
func show_practice_result() -> void:
	state="practice_result"; get_tree().paused=false
	result_labels=["STRENGTH","TIME","HULL"]
	result_values=["WAVE %d"%practice_wave,run.practice_time(),"%d / %d"%[ceili(run.health),Rules.max_health(profile.levels)]]
	result_summary="Practice · %s · %s rail · %s"%[Rules.ENEMY_NAMES[practice_boss],Rules.RAILS[practice_rail],Rules.DATA.era_names[run.display_era(profile)]]
	result_note="No Bits, score or records awarded."
	var title := "Boss defeated" if practice_won else "Session ended"
	if run.series:
		var total := run.series_time()
		var target := run.rush_targets[-1]
		var delta := total-target
		title="Series ended"
		if practice_won: title="Ghost beaten" if delta<0 else "Dead heat" if delta==0 else "Ghost wins"
		var outcome := "AHEAD" if delta<0 else "BEHIND" if delta>0 else "EVEN"
		result_labels=["YOUR TOTAL" if practice_won else "ELAPSED",run.rival_name(),outcome if practice_won else "GAP"]
		result_values=[RunState.format_rush_time(total),RunState.format_rush_time(target),RunState.format_rush_time(absi(delta)) if practice_won else "---"]
		result_summary="Race all · %d/4 cleared · Wave %d · %s · %s rail"%[run.rush_splits.size(),run.wave,Rules.DATA.era_names[run.practice_era],Rules.RAILS[run.rail]]
		result_note=rush_notice if practice_won else "Stopped by "+Rules.ENEMY_NAMES[run.practice_boss]
		if not practice_won:
			var best := rush_board.series_records.best(run.rival_label,run.practice_era,run.wave)
			if best>0: result_note+=" · Race All PB "+RunState.format_rush_time(best)
		if run.series_save_failed: result_note+=" · Check practice saves"
		elif run.series_pbs>0: result_note+=" · 1 new boss PB" if run.series_pbs==1 else " · %d new boss PBs"%run.series_pbs
	elif run.practice_leg>=0:
		var target := run.rush_targets[0]
		var time := run.rush_centiseconds()
		var delta := time-target
		var outcome := "AHEAD" if delta<0 else "BEHIND" if delta>0 else "EVEN"
		result_labels=["YOUR LEG" if practice_won else "SURVIVED",run.rival_name(),outcome if practice_won else "GAP"]
		result_values=[run.practice_time(),RunState.format_rush_time(target),RunState.format_rush_time(absi(delta)) if practice_won else "---"]
		result_summary="%s · Wave %d · %s rail · %s"%[Rules.ENEMY_NAMES[run.practice_boss],run.wave,Rules.RAILS[run.rail],Rules.DATA.era_names[run.practice_era]]
		result_note=rush_notice
		if not practice_won:
			result_note="Practice PB "+RunState.format_rush_time(run.practice_best) if run.practice_best>0 else "Clear this boss to set a practice PB"
			if rush_board.practice.unavailable: result_note="Practice PBs unavailable"
		if practice_won: title="Ghost beaten" if delta<0 else "Dead heat" if delta==0 else "Ghost wins"
	elif run.rush_index>=0:
		title="Rush complete" if practice_won else "Rush ended"
		result_labels[0]="DEFEATED"
		result_values[0]="%d / %d"%[run.rush_index+int(practice_won),Rules.RUSH_ORDER.size()]
		var mode := "Ghost race" if run.ghost!=null else "Boss Rush"
		if not run.rival_id.is_empty(): mode="VS "+run.rival_name()
		result_summary="%s · Wave %d · %s rail · %s"%[mode,run.wave,Rules.RAILS[run.rail],Rules.DATA.era_names[run.display_era(profile)]]
		if practice_won:
			result_note=rush_notice
			if run.ghost!=null:
				var gap := run.rush_centiseconds()-run.rush_targets[-1]
				title="Ghost beaten" if gap<0 else "Dead heat" if gap==0 else "Ghost wins"
		else:
			result_note="Stopped by %s · No rewards"%Rules.ENEMY_NAMES[run.practice_boss]
	clear_menu(title,"%s\n%s · Time %s · Hull %s\n%s"%[
		result_summary,result_values[0],result_values[1],result_values[2],result_note])
	if run.series:
		button("Rematch all vs "+run.rival_name(),retry_rival,true)
		button("Practice friends",open_rush_board,false,"leaderboard")
		button("Race All PBs",open_series_bests,false,"series_bests")
		button("Practice PBs",open_practice_bests,false,"practice_bests")
	elif run.practice_leg>=0:
		if run.rival_id.is_empty():
			button("Race latest PB ghost",race_practice_ghost.bind(run.practice_leg),true)
		elif run.rival_id=="friend":
			button("Retry "+Rules.ENEMY_NAMES[run.practice_boss],retry_rival,true)
			button("Choose another split",open_rush_board,false,"leaderboard")
		elif run.rival_id=="practice_friend":
			button("Rematch "+run.rival_name(),retry_rival,true)
			button("Practice friends",open_rush_board,false,"leaderboard")
			button("Ghost exchange",open_exchange,false,"exchange")
		else:
			button("Rematch "+run.rival_name(),retry_rival,true)
			button("Local practice",open_rush_board,false,"leaderboard")
		button("Practice PBs",open_practice_bests,false,"practice_bests")
	elif run.ghost!=null:
		if run.rival_id.is_empty():
			button("Retry ghost race",start_practice.bind(false,true),true)
		else:
			button("Rematch "+run.rival_name(),retry_rival,true)
		button("Solo rush / New patterns",func() -> void: start_practice())
	else:
		button("Retry rush / Same patterns" if practice_rush else "Retry same pattern",func() -> void: start_practice(true),true)
		button("Retry rush / New patterns" if practice_rush else "Retry new pattern",func() -> void: start_practice())
	if run.rush_index>=0: button("Leaderboard",open_rush_board)
	button("Change rush setup" if practice_rush else "Change practice setup",show_practice_setup)
	button("Choose another boss",show_practice_menu)
	button("Return to menu",show_title)
	button("Settings",func() -> void: show_settings("practice_result"))
	if run.series:
		for item in menu_box.get_children():
			if item is Button: item.custom_minimum_size.y=34

func open_series_bests() -> void:
	rush_board.open(saves,active_save,profile,state,run.practice_era,run.wave)
	rush_board.return_action="series_bests"
	rush_board.mode=RushBoard.Mode.RACE_ALL
	rush_board.refresh()
	for i in range(rush_board.rows.size()):
		if rush_board.rows[i].pilot==run.rival_label:
			rush_board.page=i/RushBoard.PAGE_SIZE
			break
	show_rush_board("board")

func open_practice_bests() -> void:
	rush_board.open(saves,active_save,profile,state,run.practice_era,run.wave)
	rush_board.return_action="practice_bests"
	rush_board.mode=RushBoard.Mode.PRACTICE
	rush_board.boss_index=run.practice_leg
	rush_board.refresh()
	show_rush_board("board")
	if rush_board.race_buttons.has(run.practice_leg):
		focus_button.call_deferred(rush_board.race_buttons[run.practice_leg])

func open_rush_board() -> void:
	rush_board.open(saves,active_save,profile,state,presentation_era(),practice_wave)
	if run.rival_id in ["friend","practice_friend"]:
		var leg := run.practice_leg if run.rival_id=="practice_friend" else -1
		if run.series: leg=Rules.RUSH_ORDER.find(rush_board.last_friend.boss)
		var index := rush_board.return_to_friend(saves,profile,leg)
		if index<0: rush_board.message="GHOST NO LONGER AVAILABLE  ·  CHOOSE AGAIN"
		show_rush_board("" if index>=0 else "boss" if leg>=0 else "board")
		if index>=0:
			if run.practice_leg>=0 and (rush_board.friends or rush_board.return_to_comparison):
				rush_board.select_legs.call_deferred(index,run.practice_leg,run.series)
			else: focus_button.call_deferred(rush_board.race_buttons[index])
	elif run.rival_id in SaveSlots.PILOTS:
		show_local_board(run.practice_leg)
		if run.practice_leg>=0 and rush_board.race_buttons.has(run.rival_id):
			focus_button.call_deferred(rush_board.race_buttons[run.rival_id])
	else:
		show_rush_board("strength")

func show_local_board(leg: int, message: String = "") -> void:
	if leg>=0: rush_board.load_local_practice(saves,leg)
	else: rush_board.mode=RushBoard.Mode.LOCAL
	rush_board.refresh()
	rush_board.message=message
	show_rush_board("boss" if leg>=0 else "board")

func show_rush_board(focus: String) -> void:
	state="rush_board"
	clear_menu("Leaderboard","")
	var era := button("Era · "+str(Rules.DATA.era_names[rush_board.era]),change_board_filter.bind("era",1),false,"era")
	if profile.highest_era==0:
		era.disabled=true
		era.focus_mode=Control.FOCUS_NONE
	button("Strength · Wave %d"%rush_board.wave,change_board_filter.bind("strength",1),false,"strength")
	var toggle := button("Board · "+RushBoard.BOARD_NAMES[rush_board.mode],change_board_filter.bind("board",1),false,"board")
	if rush_board.boss_filter:
		toggle=button("Boss · "+Rules.ENEMY_NAMES[rush_board.selected_boss],change_board_filter.bind("boss",1),false,"boss")
	var after_rows: Button
	if rush_board.page_count()>1:
		after_rows=button("Page · %d / %d"%[rush_board.page+1,rush_board.page_count()],change_board_filter.bind("page",1),false,"page")
	var share := button("Ghost exchange",open_exchange,false,"exchange")
	button("Back",close_rush_board)
	if rush_board.practice_friends and after_rows!=null:
		for item in menu_box.get_children():
			if item is Button: item.custom_minimum_size.y=34
	if rush_board.mode not in [RushBoard.Mode.PERSONAL,RushBoard.Mode.RACE_ALL]:
		var start := race_board_friend if rush_board.imported else race_local_ghost
		if rush_board.mode==RushBoard.Mode.PRACTICE: start=race_practice_ghost
		rush_board.add_actions(title_art,toggle,after_rows if after_rows!=null else share,practice_rail,start)
	focus_menu(focus)

func open_exchange() -> void:
	var returning := state=="practice_result" and run.rival_id=="practice_friend"
	if returning:
		rush_board.era=run.practice_era
		rush_board.wave=run.wave
		rush_board.boss_index=run.practice_leg
	exchange.open(saves,profile,active_save,rush_board,returning)
	show_exchange("race" if returning else "import" if exchange.best.is_empty() else "export")

func show_exchange(focus: String) -> void:
	state="ghost_exchange"
	clear_menu("Ghost exchange","")
	if exchange.confirming:
		button("Cancel",cancel_remove_ghost,true)
		button("Remove ghost",remove_friend)
		return
	button("Event · "+exchange.event_name,cycle_exchange_event.bind(1),false,"event")
	var send := button("Export PB" if exchange.leg<0 else "Export practice PB",pick_ghost_file.bind(true),false,"export")
	send.disabled=exchange.best.is_empty()
	var receive := button("Import ghost",pick_ghost_file.bind(false),false,"import")
	receive.disabled=rush_board.library.blocked and exchange.practice_library.blocked
	var entry := exchange.selected()
	if not entry.is_empty():
		var count := exchange.friend_rows.size()
		var selector := button("Friend · %d / %d"%[exchange.index+1,count],cycle_friend.bind(1),false,"friend")
		selector.disabled=count<2
		var locked: bool=entry.era>profile.highest_era
		var race := button("Unlock era to race" if locked else "Race "+entry.pilot,race_friend,false,"race")
		race.disabled=locked
		button("Remove ghost",confirm_remove_ghost,false,"remove")
	button("Back",close_exchange)
	for item: Node in menu_box.get_children():
		if item is Button and item.disabled: item.focus_mode=Control.FOCUS_NONE
	if focus=="race" and (entry.is_empty() or entry.era>profile.highest_era): focus="import"
	if focus=="import" and receive.disabled: focus="event"
	focus_menu(focus)

func cycle_exchange_event(step: int) -> void:
	if exchange.confirming: return
	exchange.select_event(posmod(exchange.leg+1+step,Rules.RUSH_ORDER.size()+1)-1)
	show_exchange("event")

func cycle_friend(step: int) -> void:
	if exchange.friend_rows.size()<2 or exchange.confirming: return
	exchange.index=posmod(exchange.index+step,exchange.friend_rows.size())
	exchange.message=""
	show_exchange("friend")

func confirm_remove_ghost() -> void:
	exchange.confirming=true
	show_exchange("Cancel")

func cancel_remove_ghost() -> void:
	exchange.confirming=false
	show_exchange("remove")

func remove_friend() -> void:
	if not exchange.confirming: return
	exchange.remove_selected()
	show_exchange("import")

func close_exchange() -> void:
	if exchange.confirming: cancel_remove_ghost()
	elif exchange.from_results:
		show_practice_result()
		focus_menu("exchange")
	else:
		# After importing from Practice Friends, reveal that exact replay,
		# including a new filter or page, without bypassing the era lock.
		var entry := exchange.last_import
		if rush_board.practice_friends and entry.has("boss") and entry.era<=profile.highest_era and rush_board.practice_library.entries.has(entry):
			rush_board.era=entry.era
			rush_board.wave=entry.wave
			rush_board.boss_index=Rules.RUSH_ORDER.find(entry.boss)
			rush_board.refresh()
			var index := rush_board.locate_friend(entry)
			show_rush_board("")
			focus_button.call_deferred(rush_board.race_buttons[index])
			return
		if rush_board.imported:
			var page := rush_board.page
			rush_board.refresh()
			rush_board.page=mini(page,rush_board.page_count()-1)
		show_rush_board("exchange")

func race_practice_series() -> void:
	if state!="rush_board" or not practice_rush or not rush_board.practice_friends: return
	if profile.load_blocked: show_profile_recovery(); return
	if rush_board.era not in range(profile.highest_era+1) or rush_board.wave not in Rules.PRACTICE_WAVES: return
	var comparison := rush_board.practice_comparison
	if comparison.is_empty() or comparison.count!=Rules.RUSH_ORDER.size(): return
	# Recheck the four displayed recordings together. Never silently substitute
	# a new fastest time or a tied recording after an external library change.
	var library := rush_board.practice_library
	library.open(saves,profile.path)
	var ghosts: Array[RunState.Ghost]=[]
	var targets: Array[int]=[]
	var total := 0
	for i in range(Rules.RUSH_ORDER.size()):
		var entry: Dictionary=comparison.fights[i].recording
		var replay := RunState.Ghost.new()
		if not library.entries.has(entry) or entry.boss!=Rules.RUSH_ORDER[i] or entry.pilot!=comparison.pilot \
				or entry.era!=rush_board.era or entry.wave!=rush_board.wave or not replay.decode_practice(entry.ghost,entry.time):
			refresh_changed_ghosts()
			return
		ghosts.append(replay)
		total+=entry.time
		targets.append(total)
	rush_board.last_friend=comparison.fights[rush_board.boss_index].recording
	rush_board.return_to_comparison=true
	rush_board.practice.read(profile.path)
	practice_era=rush_board.era
	practice_wave=rush_board.wave
	begin_practice_run(ghosts[0],targets,"practice_friend",comparison.pilot,0,ghosts)

func refresh_changed_ghosts() -> void:
	rush_board.refresh()
	rush_board.message="GHOSTS CHANGED  ·  CHOOSE A RECORDING AGAIN"
	show_rush_board("boss" if rush_board.practice_friends else "board")

func race_board_friend(index: int, entry: Dictionary, leg: int = -1) -> void:
	if state!="rush_board" or not rush_board.imported or not rush_board.race_buttons.has(index): return
	var library := rush_board.friend_library
	if rush_board.practice_friends:
		if leg>=0:
			var fights: Array=rush_board.practice_comparison.get("fights",[])
			if leg>=fights.size() or fights[leg].recording!=entry: return
		elif entry.get("boss")!=rush_board.selected_boss: return
	# An import or removal can shift every index. Match the entire recording.
	library.open(saves,profile.path)
	if not library.entries.has(entry) or entry.era!=rush_board.era or entry.wave!=rush_board.wave:
		refresh_changed_ghosts()
		return
	start_friend_race(entry,leg)

func race_friend() -> void:
	if state=="ghost_exchange": start_friend_race(exchange.selected())

func start_friend_race(entry: Dictionary, leg: int = -1) -> void:
	if leg< -1 or leg>=Rules.RUSH_ORDER.size(): return
	if not practice_rush or entry.is_empty() or entry.era>profile.highest_era: return
	if profile.load_blocked: show_profile_recovery(); return
	var replay := RunState.Ghost.new()
	var practice_file := entry.has("boss")
	var from_comparison := practice_file and leg>=0
	if practice_file:
		if from_comparison and Rules.RUSH_ORDER[leg]!=entry.boss: return
		if not replay.decode_practice(entry.ghost,entry.time): return
		leg=Rules.RUSH_ORDER.find(entry.boss)
		if leg<0: return
	elif not replay.decode(entry.ghost,entry.time): return
	rush_board.last_friend=entry
	rush_board.return_to_comparison=from_comparison
	practice_era=entry.era
	practice_wave=entry.wave
	if practice_file:
		rush_board.practice.read(profile.path)
		begin_practice_run(replay,[entry.time],"practice_friend",entry.pilot,leg)
		return
	var targets: Array[int]=entry.splits
	if leg>=0:
		replay.seek_split(targets[leg-1] if leg>0 else 0)
		targets=[RunState.leg_duration(targets,leg)]
	begin_practice_run(replay,targets,"friend",entry.pilot,leg)

func pick_ghost_file(exporting: bool) -> void:
	if ghost_dialog!=null or (exporting and exchange.best.is_empty()): return
	var dialog := FileDialog.new()
	ghost_dialog=dialog
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	dialog.title="Export personal best" if exporting else "Import a friend's ghost"
	dialog.add_filter("*.bocghost","Bit-O-Chaos ghost")
	dialog.use_native_dialog=true
	dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if exporting:
		dialog.current_file=exchange.filename()
	dialog.file_selected.connect(finish_ghost_dialog.bind(exporting))
	dialog.canceled.connect(finish_ghost_dialog.bind("",exporting))
	add_child(dialog)
	dialog.popup_centered_ratio(0.8)

func finish_ghost_dialog(path: String, exporting: bool) -> void:
	if ghost_dialog==null: return
	ghost_dialog.queue_free()
	ghost_dialog=null
	if state!="ghost_exchange": return
	var success := not path.is_empty() and exchange.file_chosen(path,exporting)
	show_exchange("export" if exporting else "race" if success else "import")

func change_board_filter(filter: String, step: int) -> void:
	match filter:
		"era": rush_board.era=posmod(rush_board.era+step,profile.highest_era+1)
		"strength":
			var waves := Rules.PRACTICE_WAVES
			rush_board.wave=waves[posmod(waves.find(rush_board.wave)+step,waves.size())]
		"board":
			rush_board.mode=posmod(rush_board.mode+step,RushBoard.BOARD_NAMES.size()) as RushBoard.Mode
			if rush_board.imported: rush_board.friend_library.open(saves,profile.path)
			if rush_board.local_practice: rush_board.load_local_practice(saves,rush_board.boss_index)
		"boss":
			if not rush_board.boss_filter: return
			rush_board.boss_index=posmod(rush_board.boss_index+step,Rules.RUSH_ORDER.size())
		"page","race_friend":
			if rush_board.page_count()==1:
				focus_menu("boss" if rush_board.boss_filter else "board")
				return
			rush_board.page=posmod(rush_board.page+step,rush_board.page_count())
			show_rush_board("page" if filter=="page" else "")
			if filter=="race_friend": focus_button.call_deferred(rush_board.race_buttons.values()[0])
			return
		"practice_leg":
			rush_board.leave_splits()
			return
		"race_local","race_practice":
			focus_menu("boss" if rush_board.local_practice else "board")
			return
		_: return
	rush_board.refresh()
	show_rush_board(filter)

func close_rush_board() -> void:
	rush_board.leave()
	if rush_board.previous=="practice_result":
		show_practice_result()
		focus_menu(rush_board.return_action)
	else:
		show_practice_setup("Leaderboard")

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
	pilot_art.status=bank_message if bank_remaining>0 else ""
	pilot_art.wave=run.wave
	clear_menu(Rules.ENEMY_NAMES[boss],"Boss encounter · Wave %d\n%s\n%s"%[run.wave,PilotDisplay.BOSS_ADVICE[boss],pilot_art.status])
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
	clear_menu("Hangar" if hangar else "Upgrades",body)
	pilot_art.wave=0 if hangar else maxi(0,run.wave-1)
	pilot_art.receipt="" if hangar else bank_message
	show_art("hangar")
	pilot_art.status=notice
	for index: int in range(3):
		var item: Button=button("%s   ·   Rank %d"%[PilotDisplay.TRACKS[index],int(profile.levels[index])],
			func() -> void: focus_track_purchase(index))
		item.focus_entered.connect(func() -> void: preview_track(index))
	var buy: Button=button("Purchase",func() -> void: purchase(hangar_part,hangar))
	buy.name="Purchase"
	button("Era Gallery",func() -> void: show_visual_menu("hangar" if hangar else "shop"))
	var footer_action: Button=button("Back" if hangar else "Continue to wave %d"%run.wave,close_hangar if hangar else offer_or_continue,false,"back" if hangar else "continue")
	menu_box.remove_child(footer_action)
	menu_footer.add_child(footer_action)
	menu_footer.show()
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
	if not buy.disabled: pilot_art.detail+="\nSelect %s, then Buy."%PilotDisplay.TRACKS[index]
	pilot_art.queue_redraw()
func show_visual_menu(previous: String = "title", choice: int = -2, track: int = 0, after_replay: bool = false) -> void:
	visual_return=previous
	state="visual_menu"
	if choice< -1 or choice>profile.highest_era: choice=int(profile.settings.visual_era)
	clear_menu("Era Gallery","")
	gallery=EraGallery.new()
	gallery.setup(profile,arena.starfield,choice,track)
	pilot_art.add_child(gallery)
	var selected := int(profile.settings.visual_era)
	for index: int in range(-1,Rules.DATA.era_names.size()):
		var locked := index>profile.highest_era
		var label := "Auto / latest" if index<0 else str(Rules.DATA.era_names[index])
		if locked: label+=" / "+Rules.era_requirement(index)
		elif index==selected: label+=" / active"
		var row := button(label,func() -> void: open_era_actions(index),false,"era_%d"%index)
		row.custom_minimum_size.y=46
		row.set_meta("era_index",index)
		row.set_meta("active_era",index==selected)
		gallery.disable(row,locked)
		if not locked: row.focus_entered.connect(func() -> void: preview_era(index))
		gallery.rows.append(row)
	var exit := button("Back",close_visual_menu)
	gallery.apply_button=gallery.add_action(button("Use era",apply_preview,false,"apply_era"))
	gallery.music_button=gallery.add_action(button("Music",cycle_era_music,false,"era_music"))
	gallery.replay_button=gallery.add_action(button("Replay transition",replay_era,false,"replay_era"))
	for item: Button in gallery.actions.get_children():
		item.focus_entered.connect(title_art.set_gallery_actions.bind(true))
		item.focus_exited.connect(title_art.set_gallery_actions.bind(false))
	exit.focus_neighbor_right=exit.get_path_to(gallery.music_button)
	preview_era(choice)
	focus_button.call_deferred(gallery.replay_button if after_replay else gallery.rows[choice+1])

func preview_era(index: int) -> void:
	if state!="visual_menu" or gallery==null or index< -1 or index>profile.highest_era: return
	if gallery.choice!=index: gallery.status=""
	gallery.preview(index)
	title_art.preview_era=gallery.era
	title_art.queue_redraw()
	update_palette()
	sync_audio()

func open_era_actions(index: int) -> void:
	preview_era(index)
	focus_button(gallery.first_action())

func cycle_era_music() -> void:
	gallery.track=(gallery.track+1)%EraGallery.TRACKS.size()
	gallery.refresh_track()
	sync_audio()

func apply_preview() -> void:
	select_visual_era(gallery.choice)

func replay_era() -> void:
	if state!="visual_menu" or gallery==null or get_tree().paused: return
	var target := gallery.era
	if target<=0 or target>profile.highest_era: return
	replay_choice=gallery.choice
	replay_track=gallery.track
	show_era_reveal(target,visual_return=="hangar",target-1,profile.levels,true)

func select_visual_era(selected: int) -> void:
	var track := gallery.track if gallery!=null else 0
	if profile.select_visual_era(selected):
		notice="Era saved."
		arena.apply_art()
		update_hud()
		arena.queue_redraw()
	else:
		notice=profile.error
	show_visual_menu(visual_return,selected,track)
	gallery.status="ERA SAVED   ·   "+("AUTO" if selected<0 else str(Rules.DATA.era_names[selected]).to_upper()) if profile.error.is_empty() else "SAVE FAILED   ·   PREVIOUS ERA STILL ACTIVE"
	gallery.queue_redraw()

func close_visual_menu() -> void:
	match visual_return:
		"hangar": show_shop(true,"Era Gallery")
		"shop": show_shop(false,"Era Gallery")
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
		if profile.highest_era==old_era: audio.play_cue("upgrade")
		reports.purchased(index,price,old_era,profile)
		if not hangar: run.health+=Rules.max_health(profile.levels)-old_health
		notice="%s upgraded to rank %d."%[PilotDisplay.TRACKS[index],int(profile.levels[index])]
	else:
		notice=profile.error if not profile.error.is_empty() else "More banked Bits needed."
	hangar_part=index
	arena.apply_art()
	if profile.highest_era>old_era: show_era_reveal(profile.highest_era,hangar,old_display,before)
	else: show_shop(hangar,PilotDisplay.TRACKS[index])
func show_era_reveal(era_value: int, hangar: bool, previous_era: int = -1, previous_levels: Array = [], replay: bool = false) -> void:
	reveal_hangar=hangar; state="era_reveal"; arena.active=false
	var current: String=str(Rules.DATA.era_names[profile.display_era()])
	var applied := "ERA %02d OF 07   ·   WAVE %03d BOSS DEFEATED" % [era_value+1,Rules.DATA.era_wave_thresholds[era_value]]
	if profile.display_era()!=era_value: applied="Your chosen look is still %s. Change it in Era Gallery."%current
	var previous := maxi(0,era_value-1) if previous_era<0 else previous_era
	var before: Array=profile.levels if previous_levels.is_empty() else previous_levels
	pilot_art.reveal=PilotDisplay.EraReveal.new(previous,era_value,before,profile)
	pilot_art.reveal.replay=replay
	if replay: applied="ERA REPLAY   ·   %s TO %s"%[Rules.DATA.era_names[previous],Rules.DATA.era_names[era_value]]
	clear_menu(str(Rules.DATA.era_names[era_value])+(" replay" if replay else " unlocked"),applied)
	if not pilot_art.reveal.reduced: menu_body.self_modulate.a=0
	show_art("reveal")
	reveal_button=button("Continue" if pilot_art.reveal.reduced else "Skip",close_reveal,true,"continue")

func advance_reveal(delta: float) -> void:
	var reveal := pilot_art.reveal
	var old_era := reveal.stage_era()
	reveal.advance(delta,audio.unlock_position())
	if reveal.reduced: return
	if old_era!=reveal.stage_era(): update_palette()
	if reveal.elapsed>=reveal.SETTLED and reveal_button.text=="Skip":
		reveal_button.text="Continue"
	menu_body.self_modulate.a=smoothstep(1.65,2.05,reveal.elapsed)
	pilot_art.queue_redraw()

func close_reveal() -> void:
	if pilot_art.reveal.replay:
		show_visual_menu(visual_return,replay_choice,replay_track,true)
	else: show_shop(reveal_hangar)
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
	transition_overlay.wave=run.wave; transition_overlay.waiting=transition_time<=0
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
	button("Return to menu",func() -> void: save_then(func() -> void: notice=""; show_title()))

func return_to_pause(focus: String = "Resume") -> void:
	state=pause_previous
	pause_game()
	focus_menu(focus)
func unpause() -> void:
	notice=""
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
	clear_menu("Controls",notice if not notice.is_empty() else "Bind keys, buttons or axes. F10 restores defaults.")
	button("Auto-fire · "+on_off(bool(profile.settings.auto_fire)),func() -> void:
		profile.settings.auto_fire=not profile.settings.auto_fire
		save_settings("Auto-fire"))
	button("Stick deadzone · %.2f"%float(profile.settings.deadzone),func() -> void:
		profile.settings.deadzone=0.3 if float(profile.settings.deadzone)>=0.55 else float(profile.settings.deadzone)+0.1
		save_settings("Stick deadzone"))
	button("Arcade setup",start_cabinet_setup)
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
	captured_axis=-1
	clear_menu("Bind "+str(InputRouter.LABELS[action]).to_lower(),
		notice if not notice.is_empty() else "Press a key, button or move a stick fully. Escape or B cancels.")
	button("Cancel",cancel_remap,true)

func start_cabinet_setup() -> void:
	state="remap_settings"
	remap_action="arcade"
	cabinet_cancel_device=-1
	cabinet_inputs.clear()
	captured_axis=-1
	show_cabinet_step()

func show_cabinet_step(warning: String = "") -> void:
	var index := cabinet_inputs.size()
	var action: String=InputRouter.CABINET[index]
	var label: String="Fire and confirm" if action=="fire" else InputRouter.LABELS[action]
	var prompt := "Move the stick fully or press a key or button."
	if action=="back": prompt="Use a separate button or repeat Pause for Back."
	if not warning.is_empty(): prompt=warning
	clear_menu("Arcade setup","%d / %d    %s\n%s\nRelease between steps. Escape cancels."%[index+1,InputRouter.CABINET.size(),label,prompt])
	button("Cancel",cancel_remap,true)

func capture_cabinet(entry: Dictionary) -> void:
	var index := cabinet_inputs.size()
	if entry in cabinet_inputs and not (InputRouter.CABINET[index]=="back" and entry==cabinet_inputs[-1]):
		show_cabinet_step("Already assigned. Choose another input.")
		return
	cabinet_inputs.append(entry)
	if cabinet_inputs.size()<InputRouter.CABINET.size():
		show_cabinet_step()
		return
	profile.settings.bindings=InputRouter.cabinet_layout(cabinet_inputs)
	cabinet_inputs.clear()
	remap_action=""
	notice="Arcade layout saved. Fire also confirms."
	save_settings("Arcade setup")

func cancel_remap() -> void:
	var focus: String=InputRouter.LABELS.get(remap_action,"Arcade setup")
	cabinet_inputs.clear()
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

func fit_playfield() -> void:
	# At 800p or 720p a full integer multiple would crop the cabinet.
	var window := get_window()
	var small := window.size.x<window.content_scale_size.x or window.size.y<window.content_scale_size.y
	var stretch := Window.CONTENT_SCALE_STRETCH_FRACTIONAL if small or OS.has_feature("steam_deck") else Window.CONTENT_SCALE_STRETCH_INTEGER
	if window.content_scale_stretch!=stretch: window.content_scale_stretch=stretch

func apply_window_mode() -> void:
	if DisplayServer.get_name()=="headless": return
	var mode: DisplayServer.WindowMode=DisplayServer.WINDOW_MODE_FULLSCREEN if bool(profile.settings.fullscreen) else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode()!=mode: DisplayServer.window_set_mode(mode)

func is_lobby_settings() -> bool:
	return active_save.is_empty() and return_state=="save_select" and state in [
		"settings","controls_settings","display_settings","audio_settings","remap_settings"]
func show_audio_menu(focus_key: String = "volume") -> void:
	state="audio_settings"
	clear_menu("Audio", "Change volume in 25% steps.\nMusic follows your era and changes for bosses."+("\n"+notice if not notice.is_empty() else ""))
	for setting: String in ["volume","effects_volume","music_volume"]:
		var selected: String=setting
		var title: String={"volume":"Master","effects_volume":"Effects","music_volume":"Music"}[setting]
		button("%s volume: %d%%"%[title,roundi(float(profile.settings[setting])*100)],func() -> void: cycle_audio(selected),setting==focus_key)
	button("Test effects",audio.preview_effects,false,"test_effects")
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
	if is_lobby_settings():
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
	arena.apply_background()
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
		"rush_board": show_rush_board("strength")
		"ghost_exchange": show_exchange("import")
		"practice_result": show_practice_result()
		"era_reveal":
			if pilot_art.reveal==null: show_era_reveal(Visuals.era(profile.highest_era),reveal_hangar)
		"visual_menu":
			if gallery==null: show_visual_menu(visual_return)
			else: title_art.update_hint(input_gamepad)
		"pause":
			state=pause_previous; pause_game()
func settings_back() -> void:
	remap_action=""
	notice=""
	match return_state:
		"pause": return_to_pause("Settings")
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
	result_labels=["WAVE","SCORE","BANKED BITS"]
	result_values=["%03d"%run.wave,"%06d"%run.score,"%06d"%profile.bits]
	result_summary="%d unbanked Bits lost in this encounter."%death_loss
	result_note=offer
	clear_menu("Game over","Wave %d · Score %d\nWallet: %d banked Bits\n%s\n%s"%[
		run.wave,run.score,profile.bits,result_summary,result_note])
	button("Retry · Wave 1",new_run,true)
	if BUILD_MILESTONE>=2: button("Visit Hangar",func() -> void: enter_hangar("death"))
	button("Return to menu",show_title)
	button("Settings",func() -> void: show_settings("death"))
func _input(event: InputEvent) -> void:
	if ghost_dialog!=null: return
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
	if title_art.visible and title_art.gamepad!=input_gamepad:
		title_art.update_hint(input_gamepad)
	if state=="save_error": return
	if event.is_echo(): return
	if state=="pilot_name" and event is InputEventKey and not mapped_cabinet_key(event) and pilot_entry.type_key(event):
		get_viewport().set_input_as_handled()
		return
	if state=="ghost_exchange" and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		get_viewport().set_input_as_handled()
		var owner_control := get_viewport().gui_get_focus_owner()
		var step := -1 if event.is_action_pressed("ui_left") else 1
		if owner_control!=null and owner_control.get_meta("action_id","")=="event":
			cycle_exchange_event(step)
		else: cycle_friend(step)
		return
	if state=="rush_board" and rush_board.imported and event.is_action_pressed("special") and not event.is_action_pressed("ui_accept") and not event.is_action_pressed("back"):
		if rush_board.focus_splits():
			audio.play_cue("ui")
			get_viewport().set_input_as_handled()
			return
	if state=="rush_board" or (state=="practice_setup" and profile.highest_era>0):
		for direction in ["ui_left","ui_right"]:
			if event.is_action_pressed(direction) and Input.is_action_just_pressed(direction):
				get_viewport().set_input_as_handled()
				var step := -1 if direction=="ui_left" else 1
				if state=="rush_board":
					var owner_control := get_viewport().gui_get_focus_owner()
					if owner_control!=null: change_board_filter(owner_control.get_meta("action_id",""),step)
				else: cycle_practice_era(step)
				audio.play_cue("ui")
				return
	if event is InputEventKey and event.pressed and (event.keycode==KEY_F10 or event.physical_keycode==KEY_F10):
		if state!="profile_recovery":
			if active_save.is_empty() and not is_lobby_settings():
				profile.settings.bindings={}
				InputRouter.setup()
				InputRouter.restore(profile.settings.bindings,float(profile.settings.deadzone))
				store_lobby_settings()
			else: restore_controls()
			get_viewport().set_input_as_handled()
		return
	if state=="remap_settings" and remap_action=="arcade" and event is InputEventJoypadButton:
		# B is assignable. Hold it and press Start to abandon the staged layout.
		if event.button_index==JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			if event.pressed: cabinet_cancel_device=event.device
			elif event.device==cabinet_cancel_device:
				cabinet_cancel_device=-1
				capture_cabinet(InputRouter.describe(event))
			return
		elif event.pressed and event.button_index==JOY_BUTTON_START and cabinet_cancel_device==event.device:
			get_viewport().set_input_as_handled()
			cancel_remap()
			return
	if state=="remap_settings" and (event is InputEventJoypadMotion or (event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton))):
		get_viewport().set_input_as_handled()
		if event is InputEventJoypadMotion:
			if absf(event.axis_value)<0.25 and captured_axis==event.axis: captured_axis=-1
			if captured_axis>=0 or absf(event.axis_value)<0.7: return
			captured_axis=event.axis
		var escape: bool=event is InputEventKey and (event.physical_keycode==KEY_ESCAPE or event.keycode==KEY_ESCAPE)
		var cancel_button: bool=remap_action!="arcade" and event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B
		if escape or cancel_button: cancel_remap()
		elif remap_action=="arcade":
			var entry := InputRouter.describe(event)
			if not entry.is_empty(): capture_cabinet(entry)
		else:
			var action: String=remap_action
			if InputRouter.bind(action,event,profile.settings.bindings):
				remap_action=""
				notice="Binding saved."
				save_settings(InputRouter.LABELS[action])
			else:
				notice="That binding is already in use. Choose another."
				show_remap(action)
		return
	if event.is_action_pressed("pause") and state in ["combat","transition"]:
		notice=""
		pause_game()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back") and handle_back():
		get_viewport().set_input_as_handled()

func handle_back() -> bool:
	match state:
		"pilot_name": cancel_name_entry()
		"ghost_exchange": close_exchange()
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
		"rush_board":
			if not rush_board.leave_splits(): close_rush_board()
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
		if state=="era_reveal": advance_reveal(delta)
	if state=="combat": update_lesson(delta)
	if state=="transition" and not get_tree().paused:
		transition_time=maxf(0,transition_time-delta); update_portal_animation()
		if transition_time<=0 and InputRouter.movement_neutral() and not Input.is_action_pressed("fire"):
			arena.player_x=run.entry_x; arena.movement_armed=true; start_encounter()
	update_hud()
	sync_audio()
func update_hud() -> void:
	if hud==null or arena==null: return
	hud.update_display(profile,run,arena,state,bank_remaining,bank_message,lesson_key,lesson_text())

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
func mapped_cabinet_key(event: InputEventKey) -> bool:
	for action in ["move_left","move_right","move_up","move_down","confirm","back"]:
		# Default movement has two keys (WASD and arrows). Keep WASD available
		# for typing after a gamepad-only setup. An encoder replaces both.
		if not event.is_action_pressed(action): continue
		var keys := 0
		for entry: Dictionary in profile.settings.bindings.get(action,[]):
			if entry.type=="key": keys+=1
		if keys==1: return true
	return false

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
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and state in ["combat","transition"]:
		notice="Window lost focus."
		pause_game()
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
