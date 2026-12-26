extends Control
## A display-only flight loop. No actors, simulation timers or pilot writes.
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const Ordnance := preload("res://scripts/presentation/ordnance.gd")
const Reveal := preload("res://scripts/ui/era_reveal.gd")
const TRACKS := ["menu","combat","boss"]
const WINDOW := Rect2(590,199,384,384)
var actions := VBoxContainer.new()
var apply_button: Button
var music_button: Button
var replay_button: Button
var rows: Array[Button] = []
var pilot: Profile
var choice: int
var era: int
var track: int
var status := ""
var clock := 0.0
var field: Node2D

func setup(profile: Profile, source: Node2D, selection: int, music: int) -> void:
	pilot=profile
	choice=selection
	era=profile.highest_era if selection<0 else selection
	track=music
	size=Vector2(1100,860)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	use_parent_material=true
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var window := Control.new()
	window.position=WINDOW.position
	window.size=WINDOW.size
	window.clip_contents=true
	window.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(window)
	# Isolate shader uniforms, including the sky's clock, from the actual arena.
	field=source.duplicate()
	field.z_index=0
	var sky: ColorRect=field.get_node("Sky")
	sky.material=sky.material.duplicate()
	window.add_child(field)
	field.draw.connect(draw_flight)
	actions.position=Vector2(548,594)
	actions.size=Vector2(468,130)
	actions.add_theme_constant_override("separation",4)
	actions.use_parent_material=true
	add_child(actions)

func add_action(item: Button) -> Button:
	item.get_parent().remove_child(item)
	actions.add_child(item)
	return item

func preview(index: int) -> void:
	choice=index
	era=pilot.highest_era if choice<0 else choice
	field.configure(era,int(pilot.settings.background_detail))
	field.queue_redraw()
	var current := int(pilot.settings.visual_era)==choice
	apply_button.text="In use" if current else ("Apply Auto" if choice<0 else "Apply "+str(Rules.DATA.era_names[era]))
	disable(apply_button,current)
	replay_button.text="Replay transition" if era>0 else "No intro for Monochrome"
	disable(replay_button,era==0 or get_tree().paused)
	disable(music_button,get_tree().paused)
	refresh_track()
	var row := rows[choice+1]
	var first := first_action()
	for item: Button in actions.get_children():
		item.focus_neighbor_left=item.get_path_to(row)
	for item in rows:
		item.set_meta("previewing",item==row)
		item.queue_redraw()
		item.focus_neighbor_right=item.get_path_to(first if first!=null else item)
	queue_redraw()

func first_action() -> Button:
	for item: Button in actions.get_children():
		if not item.disabled: return item
	return null

func disable(item: Button, value: bool) -> void:
	item.disabled=value
	item.focus_mode=Control.FOCUS_NONE if value else Control.FOCUS_ALL

func refresh_track() -> void:
	music_button.text="Music  /  "+str(TRACKS[track]).capitalize()
	if pilot.settings.music_volume==0 or pilot.settings.volume==0:
		music_button.text+="  /  Muted"
	if get_tree().paused: music_button.text="Music paused"
	field.queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or pilot.settings.reduced_effects: return
	clock+=minf(delta,0.05)
	field.advance(minf(delta,0.05),false)
	field.queue_redraw()

func _draw() -> void:
	var accent := Visuals.accent(era)
	Arcade.centered(self,"%02d / 07 UNLOCKED"%(pilot.highest_era+1),Vector2(280,170),3,Arcade.CYAN)
	Arcade.centered(self,str(Rules.DATA.era_names[era]).to_upper(),Vector2(782,170),3,accent)
	for y in [193,630]:
		draw_rect(Rect2(73,y,414,2),Color(accent,0.45))
	draw_rect(WINDOW.grow(3),Color(accent,0.42),false,2)
	for x: int in [-1,1]:
		for y: int in [-1,1]:
			var corner := WINDOW.get_center()+Vector2(x,y)*196
			draw_line(corner,corner-Vector2(25*x,0),accent,4)
			draw_line(corner,corner-Vector2(0,25*y),accent,4)
	var caption := "AUTO FOLLOWS YOUR LATEST UNLOCK" if choice<0 else "PREVIEW   ·   "+str(Reveal.FEATURES[era])
	if pilot.settings.visual_era==choice and choice>=0:
		caption="THIS ERA STAYS ACTIVE AS YOU PROGRESS"
	if not status.is_empty(): caption=status
	Arcade.line(self,caption,Vector2(550,755),1000,Arcade.WHITE if status.is_empty() else Arcade.GOLD)

func draw_flight() -> void:
	var still: bool=pilot.settings.reduced_effects
	var frame := int(clock*6)%Visuals.frame_count(era)
	var ship := Vector2(192+roundf(34*sin(clock*1.6)),273+roundf(4*sin(clock*2.5)))
	if TRACKS[track]=="boss":
		draw_boss(still)
	else:
		draw_fleet(ship,frame,still)
	Visuals.draw_ship(field,ship,5,era,pilot.levels,frame)

func draw_fleet(ship: Vector2, frame: int, still: bool) -> void:
	var phase := fposmod(clock,2.4)
	for i in range(3):
		var pos := Vector2(77+115*i+roundf(22*sin(clock*1.6)),71+roundf(8*cos(clock*2+i)))
		if i==1 and phase>1.90:
			Ordnance.explosion(field,pos,era,(phase-1.90)*2,still)
			continue
		var portrait := Visuals.preview(era,Visuals.ENEMY_ART[i],frame)
		field.draw_texture_rect(portrait,Rect2(pos-Vector2(32,32),Vector2(64,64)),false)
		if i!=1:
			var t := fposmod(clock*0.7+i*0.31+0.21,1.0)
			Ordnance.round_shot(field,Vector2(pos.x,106+t*255),Vector2.DOWN,era,still)
	if phase<1.90:
		for i in range(2):
			var y := 197-fposmod(clock*188+64*i+21,128)
			Ordnance.laser(field,Vector2(ship.x,y),era,still)

func draw_boss(still: bool) -> void:
	var center := Vector2(192+roundf(44*sin(clock*1.5)),84)
	var frame := Visuals.boss_pose(8,"idle",1,era,clock)
	var portrait := Visuals.preview(era,Visuals.ENEMY_ART[8],frame)
	field.draw_texture_rect(portrait,Rect2(center-Vector2(96,96),Vector2(192,192)),false)
	field.draw_set_transform(center,0,Vector2(2,2))
	PilotDisplay.draw_swarm_core(field,era)
	field.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var t := fposmod(clock*0.75+0.32,1.0)
	var launch_x := 192+roundf(44*sin((clock-t/0.75)*1.5))
	for side: int in [-1,1]:
		for shot in range(3):
			var velocity := Vector2(side*(0.35+shot*0.12),1)
			var origin := Vector2(launch_x+side*36,136)
			var at := origin+velocity*218*t
			Ordnance.round_shot(field,at,velocity,era,still)
