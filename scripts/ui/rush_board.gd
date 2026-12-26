extends RefCounted
## Filters are independent of the actual setup, including when opened from results.
const Records := preload("res://scripts/core/rush_records.gd")
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const PracticeRecords := preload("res://scripts/core/practice_records.gd")
const RaceAllRecords := preload("res://scripts/core/race_all_records.gd")
const Library := preload("res://scripts/core/shared_ghosts.gd")
enum Mode { PERSONAL, LOCAL, LOCAL_PRACTICE, PRACTICE_FRIENDS, RACE_ALL, FRIENDS, PRACTICE }
const BOARD_NAMES := ["My times","Local pilots","Local practice","Practice friends","Race All PBs","Friends","Practice PBs"]
const PAGE_SIZE := 4
const CUP := [
	"   111111111   ",
	"   123333321   ",
	"111123333321111",
	"1  123333321  1",
	"1  123333321  1",
	" 1 123333321 1 ",
	"  11123332111  ",
	"     11111     ",
	"      121      ",
	"      121      ",
	"    1111111    ",
	"   122222221   ",
]
const COLORS := [Arcade.GOLD,Color("88e8ff"),Color("ff9480"),Arcade.WHITE,Arcade.WHITE]
var previous: String
var return_action := "leaderboard"
var era: int
var wave: int
var mode := Mode.PERSONAL
var local: bool:
	get: return mode==Mode.LOCAL or local_practice
var local_practice: bool:
	get: return mode==Mode.LOCAL_PRACTICE
var boss_index := 0
var selected_boss: int:
	get: return Rules.RUSH_ORDER[boss_index]
var practice_pilots := {}
var practice_incomplete := false
var friends: bool:
	get: return mode==Mode.FRIENDS
var practice_friends: bool:
	get: return mode==Mode.PRACTICE_FRIENDS
var imported: bool:
	get: return friends or practice_friends
var boss_filter: bool:
	get: return local_practice or practice_friends
var library := Library.new()
var practice_library := Library.new(true)
var friend_library: Library:
	get: return practice_library if practice_friends else library
var leaders := {}
var page := 0
var last_friend := {}
var return_to_comparison := false
var comparison := {}
var practice_comparison := {}
var active: String
var pilots := {}
var rows: Array[Dictionary]=[]
var personal := Records.new()
var practice := PracticeRecords.new()
var series_records := RaceAllRecords.new()
var incomplete := false
var race_buttons := {}
var train_buttons := {}
var leg_buttons: Array[Button]=[]
var race_all: Button
signal series_requested
var training_id := -1
var start_race: Callable
var message := ""
var starting_rail := 0

func open(saves: SaveSlots, pilot: String, profile: Profile, source: String, style: int, strength: int) -> void:
	previous=source
	return_action="leaderboard"
	era=style
	wave=strength
	mode=Mode.PERSONAL
	boss_index=0
	practice_pilots.clear()
	active=saves.title(pilot).to_upper()
	pilots.clear()
	personal.read(profile.path)
	practice.read(profile.path)
	series_records.read(profile.path)
	pilots[pilot]={"name":active,"records":personal}
	incomplete=false
	for id: String in SaveSlots.PILOTS:
		if id==pilot or not saves.exists(id): continue
		var other := Records.new()
		other.read(saves.path(id))
		if other.unavailable: incomplete=true
		pilots[id]={"name":saves.title(id).to_upper(),"records":other,"identity":saves.pilot_identity(id)}
	refresh()

func return_to_friend(saves: SaveSlots, profile: Profile, practice_leg: int = -1) -> int:
	mode=Mode.PRACTICE_FRIENDS if practice_leg>=0 else Mode.FRIENDS
	if practice_leg>=0: boss_index=practice_leg
	friend_library.open(saves,profile.path)
	refresh()
	return locate_friend(last_friend)

func locate_friend(entry: Dictionary) -> int:
	var index := friend_library.entries.find(entry)
	for i in range(rows.size()):
		if rows[i].id==index:
			page=i/PAGE_SIZE
			return index
	return -1

func page_count() -> int:
	return maxi(1,ceili(float(rows.size())/PAGE_SIZE)) if imported or mode==Mode.RACE_ALL else 1

# Load the extra replay files only when entering the local practice board.
func load_local_practice(saves: SaveSlots, leg: int) -> void:
	mode=Mode.LOCAL_PRACTICE
	boss_index=leg
	practice_incomplete=false
	practice_pilots.clear()
	for id: String in pilots:
		if pilots[id].records==personal:
			practice_pilots[id]=practice
			continue
		var other := PracticeRecords.new()
		other.read(saves.path(id))
		practice_pilots[id]=other
		if other.unavailable: practice_incomplete=true

func refresh() -> void:
	message=""
	practice_comparison={}
	rows.clear()
	page=0
	leaders.clear()
	if not local_practice: practice_pilots.clear()
	if mode==Mode.PRACTICE:
		var splits := personal.targets(era,wave)
		for i in range(Rules.RUSH_ORDER.size()):
			var boss := Rules.RUSH_ORDER[i]
			rows.append({"id":i,"boss":boss,"time":practice.best(era,wave,boss),
				"rush_leg":RunState.leg_duration(splits,i),"ready":practice.replay(era,wave,boss)!=null})
		return
	if mode==Mode.RACE_ALL:
		for record: Dictionary in series_records.times.values():
			if record.era!=era: continue
			var leader: Dictionary=leaders.get(record.wave,{})
			if leader.is_empty() or record.time<leader.time or (record.time==leader.time and record.pilot<leader.pilot):
				leaders[record.wave]=record
			if record.wave==wave: rows.append(record.duplicate())
	elif local_practice: collect_local_practice()
	elif imported: collect_friends()
	else: collect_pilots()
	if imported or local or mode==Mode.RACE_ALL:
		rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			if a.time!=b.time: return a.time<b.time
			if a.pilot!=b.pilot: return a.pilot<b.pilot
			return mode!=Mode.RACE_ALL and a.id<b.id)
	for i in range(rows.size()):
		rows[i].rank=rows[i-1].rank if i>0 and rows[i-1].time==rows[i].time else i+1

func collect_friends() -> void:
	for index in range(friend_library.entries.size()):
		var entry := friend_library.entries[index]
		if entry.era!=era: continue
		if practice_friends:
			if entry.wave!=wave: continue
			leaders[entry.boss]=int(leaders.get(entry.boss,0))+1
			if entry.boss==selected_boss:
				rows.append({"id":index,"pilot":entry.pilot,"time":entry.time,"levels":entry.ghost.levels,"ready":true})
			continue
		if not leaders.has(entry.wave) or entry.time<leaders[entry.wave].time:
			leaders[entry.wave]=entry
		if entry.wave==wave:
			rows.append({"id":index,"pilot":entry.pilot,"time":entry.time,"rail":entry.rail,"ready":true})

func collect_pilots() -> void:
	for id: String in pilots:
		var records: Records=pilots[id].records
		if not local and records!=personal: continue
		for entry: Dictionary in records.entries(era,wave):
			var ready := local and records!=personal and records.replay(era,wave)!=null
			rows.append({"id":id,"pilot":pilots[id].name,"time":entry.time,"rail":entry.rail,"ready":ready})
			if local: break

func collect_local_practice() -> void:
	for id: String in practice_pilots:
		var records: PracticeRecords=practice_pilots[id]
		for kind in Rules.RUSH_ORDER:
			var time := records.best(era,wave,kind)
			if time==0: continue
			var ready := records!=practice and records.replay(era,wave,kind)!=null
			if ready: leaders[kind]=int(leaders.get(kind,0))+1
			if kind==selected_boss:
				rows.append({"id":id,"pilot":pilots[id].name,"time":time,"ready":ready,
					"slot":"OG" if id=="original" else "P"+id})

# Recheck the selected slot before launch. A replacement pilot or an updated
# record must never silently substitute a different ghost for the displayed one.
func same_pilot(saves: SaveSlots, id: String) -> bool:
	if not local or not race_buttons.has(id) or not saves.exists(id) or pilots[id].records==personal: return false
	return saves.pilot_identity(id)==pilots[id].identity and saves.title(id).to_upper()==pilots[id].name

func practice_opponent(saves: SaveSlots, id: String) -> RunState.Ghost:
	if not local_practice or not same_pilot(saves,id): return null
	var displayed: PracticeRecords=practice_pilots[id]
	var fresh := PracticeRecords.new()
	fresh.read(saves.path(id))
	if fresh.best(era,wave,selected_boss)!=displayed.best(era,wave,selected_boss): return null
	var ghost := fresh.replay(era,wave,selected_boss)
	if ghost==null or not ghost.same_recording(displayed.replay(era,wave,selected_boss)): return null
	return ghost

func opponent(saves: SaveSlots, id: String) -> Records:
	if mode!=Mode.LOCAL or not same_pilot(saves,id): return null
	var fresh := Records.new()
	fresh.read(saves.path(id))
	var entries := fresh.entries(era,wave)
	if entries.is_empty() or entries[0]!=pilots[id].records.entries(era,wave)[0]: return null
	return fresh

# Only build the table when a recording gains focus. Never look up a ghost
# by name or finish time, as both may be shared by multiple recordings.
func compare_friend(entry: Dictionary) -> void:
	var pb := personal.targets(era,wave)
	var rival: Array[int]=entry.splits
	var legs: Array[Dictionary]=[]
	for i in range(Rules.RUSH_ORDER.size()):
		var split := pb[i] if not pb.is_empty() else 0
		legs.append({"practice_best":practice.best(era,wave,Rules.RUSH_ORDER[i]),"pb_leg":RunState.leg_duration(pb,i),"ghost_leg":RunState.leg_duration(rival,i),
			"pb_split":split,"ghost_split":rival[i],"gap":RunState.time_gap(split,rival[i])})
	comparison={"pilot":entry.pilot,"legs":legs,"time":entry.time,"best":personal.best(era,wave)}

# Single-boss files only share an exported pilot name. Keep the exact
# highlighted recording for this race, even if a faster namesake exists.
func compare_practice_friend(entry: Dictionary) -> void:
	var fastest := {}
	for other in practice_library.entries:
		if other.era!=era or other.wave!=wave or other.pilot!=entry.pilot: continue
		if not fastest.has(other.boss) or other.time<fastest[other.boss].time:
			fastest[other.boss]=other
	fastest[entry.boss]=entry
	var fights: Array[Dictionary]=[]
	var ahead := 0
	var even := 0
	var behind := 0
	var count := 0
	var total := 0
	for boss in Rules.RUSH_ORDER:
		var best := practice.best(era,wave,boss)
		var recording: Dictionary=fastest.get(boss,{})
		var rival: int=recording.get("time",0)
		if rival>0:
			count+=1
			total+=rival
		fights.append({"best":best,"rival":rival,"gap":RunState.time_gap(best,rival),"recording":recording})
		if best==0 or rival==0: continue
		if best<rival: ahead+=1
		elif best==rival: even+=1
		else: behind+=1
	practice_comparison={"pilot":entry.pilot,"fights":fights,"ahead":ahead,"even":even,"behind":behind,
		"count":count,"total":total,"series_best":series_records.best(entry.pilot,era,wave)}

func preview_practice(id: int) -> void:
	clear_legs()
	compare_practice_friend(practice_library.entries[id])
	build_leg_buttons(id)

func clear_comparison() -> void:
	if training_id>=0: return
	clear_legs()
	practice_comparison={}
	comparison={}

func focus_splits() -> bool:
	if training_id>=0: return leave_splits()
	for id: int in race_buttons:
		if race_buttons[id].has_focus():
			select_legs(id)
			return true
	return false

func clear_legs() -> void:
	training_id=-1
	if race_all!=null:
		race_all.hide()
		race_all.queue_free()
		race_all=null
	for item in leg_buttons:
		item.hide()
		item.queue_free()
	leg_buttons.clear()

func leave_splits() -> bool:
	if training_id<0: return false
	var pilot: Button=race_buttons[training_id]
	clear_legs()
	pilot.grab_focus()
	return true

func select_legs(id: int, selected: int = 0, series: bool = false) -> void:
	if not imported or not race_buttons.has(id): return
	if practice_friends:
		# Focusing a practice pilot also builds the clickable comparison.
		race_buttons[id].grab_focus()
		selected=boss_index
	else:
		clear_legs()
		compare_friend(library.entries[id])
		build_leg_buttons(id)
	training_id=id
	var available: Array[Button]=[]
	if race_all!=null and not race_all.disabled:
		race_all.focus_mode=Control.FOCUS_ALL
		available.append(race_all)
	for item in leg_buttons:
		if item.disabled: continue
		item.focus_mode=Control.FOCUS_ALL
		available.append(item)
	for i in range(available.size()):
		var item := available[i]
		item.focus_neighbor_top=item.get_path_to(available[i-1])
		item.focus_neighbor_bottom=item.get_path_to(available[(i+1)%available.size()])
		item.focus_previous=item.focus_neighbor_top
		item.focus_next=item.focus_neighbor_bottom
	if series and race_all!=null and not race_all.disabled: race_all.grab_focus()
	else: leg_buttons[selected].grab_focus()

func comparison_button(canvas: Control, label: String, y: int, action: Callable) -> Button:
	var item := Button.new()
	item.text=label
	item.set_meta("action_id","practice_leg")
	item.position=Vector2(32,y)
	item.size=Vector2(1036,36)
	item.self_modulate.a=0
	item.focus_mode=Control.FOCUS_NONE
	item.disabled=not action.is_valid()
	if not item.disabled:
		item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		item.pressed.connect(action)
		item.focus_entered.connect(canvas.set_race_hint.bind(true))
		item.mouse_entered.connect(canvas.queue_redraw)
		item.mouse_exited.connect(canvas.queue_redraw)
		item.gui_input.connect(func(event: InputEvent) -> void:
			if training_id>=0 and event is InputEventMouseMotion and not item.has_focus(): item.grab_focus())
	canvas.add_child(item)
	return item

func build_leg_buttons(id: int) -> void:
	var canvas := (race_buttons[id] as Button).get_parent()
	var entry := friend_library.entries[id]
	if practice_friends:
		var complete: bool=practice_comparison.count==Rules.RUSH_ORDER.size()
		race_all=comparison_button(canvas,"Race all bosses against "+entry.pilot,515,series_requested.emit if complete else Callable())
		race_all.position.x=431
		race_all.size.x=650
	for i in range(Rules.RUSH_ORDER.size()):
		var recording: Dictionary=practice_comparison.fights[i].recording if practice_friends else entry
		var label := "Practice %s against %s"%[Rules.ENEMY_NAMES[Rules.RUSH_ORDER[i]],entry.pilot]
		var action := start_race.bind(id,recording,i) if not recording.is_empty() else Callable()
		leg_buttons.append(comparison_button(canvas,label,626+37*i,action))

func leave() -> void:
	clear_actions()
	practice_pilots.clear()

func clear_actions() -> void:
	clear_legs()
	clear_comparison()
	start_race=Callable()
	for item: Button in race_buttons.values()+train_buttons.values():
		item.hide()
		item.queue_free()
	race_buttons.clear()
	train_buttons.clear()

func add_actions(canvas: Control, toggle: Button, back: Button, rail: int, start: Callable) -> void:
	starting_rail=rail
	start_race=start
	var previous_button := toggle
	var offset := page*PAGE_SIZE
	for i in range(mini(PAGE_SIZE,rows.size()-offset)):
		var row := rows[offset+i]
		if not row.ready: continue
		# Native controls cover the painted rows so mouse, keyboard and pad
		# all launch the same pilot, even when multiple pilots share a rank.
		var item := Button.new()
		if mode==Mode.PRACTICE:
			item.text="Race %s PB ghost  %s"%[Rules.ENEMY_NAMES[row.boss],RunState.format_rush_time(row.time)]
			item.set_meta("action_id","race_practice")
			item.position=Vector2(431,262+i*69)
			item.size=Vector2(650,60)
		else:
			item.text="Race %s ghost  %s"%[row.pilot,RunState.format_rush_time(row.time)]
			if local_practice: item.text="Race %s %s · %s · %s"%[row.pilot,row.slot,Rules.ENEMY_NAMES[selected_boss],RunState.format_rush_time(row.time)]
			if practice_friends: item.text="Race %s · %s · %s"%[row.pilot,Rules.ENEMY_NAMES[selected_boss],RunState.format_rush_time(row.time)]
			item.set_meta("action_id","race_friend" if imported else "race_local")
			item.position=Vector2(431,268+i*55)
			item.size=Vector2(553 if imported else 650,46)
		item.self_modulate.a=0
		item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		item.pressed.connect(start.bind(row.id,friend_library.entries[row.id]) if imported else start.bind(row.id))
		if imported:
			var train := Button.new()
			train.text="Practice a boss against "+row.pilot
			train.clip_text=true
			train.position=Vector2(984,item.position.y)
			train.size=Vector2(97,46)
			train.focus_mode=Control.FOCUS_NONE
			train.self_modulate.a=0
			train.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			train.pressed.connect(select_legs.bind(row.id))
			train.mouse_entered.connect(canvas.queue_redraw)
			train.mouse_exited.connect(canvas.queue_redraw)
			canvas.add_child(train)
			train_buttons[row.id]=train
			if practice_friends: item.focus_entered.connect(preview_practice.bind(row.id))
			else: item.focus_entered.connect(compare_friend.bind(library.entries[row.id]))
			item.focus_exited.connect(clear_comparison)
		if imported or local_practice:
			# Real pointer motion selects the same row that confirm would race.
			# Rebuilding a page under a stationary cursor must not move focus.
			item.gui_input.connect(func(event: InputEvent) -> void:
				if training_id<0 and event is InputEventMouseMotion and not item.has_focus(): item.grab_focus())
			item.mouse_exited.connect(func() -> void:
				# Keep the comparison open while moving down to its race buttons.
				if practice_friends and canvas.get_local_mouse_position().y>=268: return
				if item.has_focus() and item.is_visible_in_tree(): toggle.grab_focus())
		item.focus_entered.connect(canvas.set_race_hint.bind(true))
		item.focus_exited.connect(canvas.set_race_hint.bind(false))
		item.mouse_entered.connect(canvas.queue_redraw)
		item.mouse_exited.connect(canvas.queue_redraw)
		canvas.add_child(item)
		race_buttons[row.id]=item
		previous_button.focus_neighbor_bottom=previous_button.get_path_to(item)
		item.focus_neighbor_top=item.get_path_to(previous_button)
		previous_button=item
	previous_button.focus_neighbor_bottom=previous_button.get_path_to(back)
	back.focus_neighbor_top=back.get_path_to(previous_button)

func trophy(canvas: Control, center: Vector2) -> void:
	var colors := [Color("dd623a"),Arcade.GOLD,Color("fff6c1")]
	for y in range(CUP.size()):
		for x in range(CUP[y].length()):
			var tile := int(CUP[y][x])
			if tile>0:
				canvas.draw_rect(Rect2(center+Vector2(x-7.5,y-6)*6,Vector2(6,6)),colors[tile-1])
	for side: int in [-1,1]:
		for i in range(3):
			var star := center+Vector2(side*(65+28*i),-12+10*i)
			canvas.draw_rect(Rect2(star-Vector2(2,7),Vector2(4,14)),Arcade.GOLD)
			canvas.draw_rect(Rect2(star-Vector2(7,2),Vector2(14,4)),Arcade.GOLD)

func paint(canvas: Control) -> void:
	var left := 229
	trophy(canvas,Vector2(left,182))
	if mode==Mode.RACE_ALL:
		paint_series_records(canvas)
		return
	if mode==Mode.PRACTICE:
		paint_practice(canvas)
		return
	Arcade.centered(canvas,"YOUR PRACTICE PB" if boss_filter else "PERSONAL BEST",Vector2(left,246),2,Arcade.CYAN)
	var best := "UNAVAILABLE" if personal.unavailable else personal.best_text(era,wave)
	var practice_time := practice.best(era,wave,selected_boss)
	if boss_filter:
		best=RunState.format_rush_time(practice_time) if practice_time>0 else "--:--.--"
		if practice.unavailable: best="UNAVAILABLE"
	Arcade.line(canvas,best,Vector2(left,289),364,Arcade.GOLD,5)
	var rivals := local or imported
	var heading: String= "BOSS RUSH  ·  "+("MY TOP FIVE" if not rivals else BOARD_NAMES[mode].to_upper())
	if boss_filter: heading="PRACTICE  ·  "+Rules.ENEMY_NAMES[selected_boss].to_upper()
	Arcade.centered(canvas,heading,Vector2(742,176),3,Arcade.GOLD)
	for y in [210,553]:
		canvas.draw_rect(Rect2(431,y,650,2) if rivals else Rect2(454,y,570,2),Arcade.CYAN)
		canvas.draw_rect(Rect2(587,y,304,2),Color("ff419a"))
	var columns := [467,594,729,870] if rivals else [491,622,782,932]
	if imported:
		columns=[462,570,697,822]
		Arcade.centered(canvas,"GHOST",Vector2(987,240),2,Arcade.CYAN)
	elif local: Arcade.centered(canvas,"GHOST",Vector2(1022,240),2,Arcade.CYAN)
	for col in range(columns.size()):
		Arcade.centered(canvas,["RANK","PILOT" if rivals else "GAP","SHIP" if practice_friends else "SLOT" if local_practice else "RAIL","TIME"][col],Vector2(columns[col],240),2,Arcade.CYAN)
	if rows.is_empty():
		var empty := "TIMES UNAVAILABLE" if personal.unavailable else "NO TIMES YET"
		var help := "CHECK SAVE ACCESS" if personal.unavailable else "DEFEAT ALL FOUR TO SET A TIME"
		if local_practice:
			empty="NO PRACTICE TIMES YET"
			help="TRY ANOTHER BOSS OR TRAIN ON THE FRIENDS BOARD"
		elif practice_friends:
			empty="GHOSTS UNAVAILABLE" if practice_library.blocked else "NO IMPORTS FOR THIS FIGHT"
			help="CHECK SAVE ACCESS" if practice_library.blocked else "IMPORT A PRACTICE GHOST IN GHOST EXCHANGE"
		elif friends:
			empty="GHOSTS UNAVAILABLE" if library.blocked else "NO FRIENDS AT THIS STRENGTH"
			help="CHECK SAVE ACCESS" if library.blocked else "IMPORT A RUN IN GHOST EXCHANGE"
		Arcade.centered(canvas,empty,Vector2(740,353),3,Arcade.WHITE)
		Arcade.centered(canvas,help,Vector2(740,397),2,Arcade.MUTED)
		for index in range(4):
			var kind := Rules.RUSH_ORDER[index]
			var texture := Visuals.preview(era,Visuals.ENEMY_ART[kind],0)
			canvas.draw_texture_rect(texture,Rect2(554+99*index,430,76,76),false)
	else:
		var selected := ""
		var selected_gap := ""
		for i in range(PAGE_SIZE if rivals else Records.LIMIT):
			var index := page*PAGE_SIZE+i
			var y := 291+i*55
			if index>=rows.size():
				for col in range(columns.size()):
					Arcade.centered(canvas,["%02d"%(index+1),"---","---","--:--.--"][col],Vector2(columns[col],y),2,Arcade.MUTED)
				continue
			var row := rows[index]
			var rank: int=row.rank
			var ink: Color=COLORS[mini(rank-1,COLORS.size()-1)]
			if rivals:
				var action: Button=race_buttons.get(row.id)
				var training: bool=imported and training_id==row.id
				var focused := training or (action!=null and action.has_focus())
				var label := "YOU" if local and pilots[row.id].records==personal else "RACE" if row.ready else "TIME" if local_practice else "--"
				var tint := Arcade.CYAN if row.ready else Arcade.MUTED
				if focused:
					selected=row.pilot
					if local_practice: selected_gap=RunState.time_gap(practice_time,row.time)
					canvas.draw_rect(Rect2(431,y-23,650,46),Color("292550"))
					canvas.draw_rect(Rect2(431,y-23,650,46),Arcade.GOLD,false,2)
					if local: Arcade.arrows(canvas,Vector2(1022,y),49)
					tint=Arcade.GOLD
				elif action!=null and action.is_hovered():
					canvas.draw_rect(Rect2(431,y-23,650,46),Arcade.CYAN,false,2)
				if imported:
					var train: Button=train_buttons.get(row.id)
					var marked := training or (train!=null and train.is_hovered())
					Arcade.centered(canvas,label,Vector2(940,y),2,Arcade.CYAN if training else tint)
					if marked: canvas.draw_rect(Rect2(988,y-15,89,30),Arcade.GOLD)
					else: canvas.draw_rect(Rect2(988,y-15,89,30),Arcade.CYAN,false,2)
					Arcade.centered(canvas,"BOSSES" if practice_friends else "TRAIN",Vector2(1032,y),2,Arcade.SHADOW if marked else Arcade.CYAN)
				else: Arcade.centered(canvas,label,Vector2(1022,y),2,tint)
			Arcade.line(canvas,"%02d"%rank,Vector2(columns[0],y),68,ink,3)
			var detail: String=row.pilot if rivals else "BEST" if rank==1 else "+"+RunState.format_rush_time(row.time-rows[0].time)
			Arcade.line(canvas,detail,Vector2(columns[1],y),166,ink,3)
			if practice_friends:
				Visuals.draw_ship(canvas,Vector2(columns[2],y),1,era,row.levels)
			else:
				Arcade.centered(canvas,row.slot if local_practice else Rules.RAILS[row.rail],Vector2(columns[2],y),2,ink)
			Arcade.line(canvas,RunState.format_rush_time(row.time),Vector2(columns[3],y),176,ink,3)
		if friends and not comparison.is_empty():
			paint_comparison(canvas)
			return
		if practice_friends:
			canvas.draw_rect(Rect2(431,483,650,70),Color("090920cc"))
			if not practice_comparison.is_empty():
				paint_practice_comparison(canvas)
				return
		if rivals:
			var prompt := "CHOOSE A PILOT MARKED RACE" if not race_buttons.is_empty() else "NO OTHER GHOSTS AT THIS STRENGTH"
			if local_practice and race_buttons.is_empty(): prompt="NO RIVAL GHOSTS  ·  TRY ANOTHER BOSS OR STRENGTH"
			if friends: prompt="HIGHLIGHT A GHOST TO COMPARE  ·  %d IMPORTED"%rows.size()
			if practice_friends: prompt="HIGHLIGHT A FRIEND TO COMPARE ALL FOUR BOSSES"
			if not selected.is_empty(): prompt="VS %s   ·   YOUR RAIL   %s"%[selected,Rules.RAILS[starting_rail]]
			if not selected_gap.is_empty(): prompt="YOUR PB  %s   ·   %s RAIL"%[selected_gap,Rules.RAILS[starting_rail]]
			Arcade.line(canvas,prompt,Vector2(754,519),642,Arcade.CYAN if not race_buttons.is_empty() else Arcade.MUTED)
	if boss_filter:
		paint_boss_counts(canvas)
		return
	var caption := active+"   ·   "+str(Rules.DATA.era_names[era]).to_upper()+"   ·   BEST TIMES"
	if friends: caption="FRIENDS   ·   "+str(Rules.DATA.era_names[era]).to_upper()+"   ·   FASTEST GHOSTS"
	elif personal.unavailable: caption="PERSONAL TIMES UNAVAILABLE"
	elif local and incomplete: caption="SOME PILOT TIMES ARE UNAVAILABLE"
	if not message.is_empty(): caption=message
	paint_strengths(canvas,caption)

func paint_strengths(canvas: Control, caption: String) -> void:
	Arcade.line(canvas,caption,Vector2(550,611),990,Arcade.WHITE)
	for i in range(Rules.PRACTICE_WAVES.size()):
		var difficulty := Rules.PRACTICE_WAVES[i]
		var x := 162+i*194
		var chosen := difficulty==wave
		if chosen: canvas.draw_rect(Rect2(x-76,643,152,4),Arcade.GOLD)
		Arcade.centered(canvas,"WAVE %03d"%difficulty,Vector2(x,674),2,Arcade.GOLD if chosen else Arcade.CYAN)
		var time := personal.best_text(era,difficulty)
		if friends or mode==Mode.RACE_ALL:
			var fastest: Dictionary=leaders.get(difficulty,{})
			time="--:--.--" if fastest.is_empty() else RunState.format_rush_time(fastest.time)
			if not fastest.is_empty():
				Arcade.centered(canvas,fastest.pilot,Vector2(x,753),2,Arcade.GOLD if chosen else Arcade.CYAN)
		Arcade.line(canvas,time,Vector2(x,715),182,Arcade.GOLD if chosen else Arcade.WHITE,3)

func paint_series_records(canvas: Control) -> void:
	Arcade.centered(canvas,"FASTEST RACE ALL",Vector2(229,246),2,Arcade.CYAN)
	var fastest := RunState.format_rush_time(rows[0].time) if not rows.is_empty() else "--:--.--"
	Arcade.line(canvas,"UNAVAILABLE" if series_records.unavailable else fastest,Vector2(229,289),364,Arcade.GOLD,5)
	Arcade.centered(canvas,"RACE ALL  ·  PERSONAL BESTS",Vector2(754,176),3,Arcade.GOLD)
	for y in [210,553]:
		canvas.draw_rect(Rect2(431,y,650,2),Arcade.CYAN)
		canvas.draw_rect(Rect2(587,y,304,2),Color("ff419a"))
	var columns := [511,676,815,977]
	for i in range(columns.size()):
		Arcade.centered(canvas,["FRIEND","YOUR PB","GHOSTS","YOUR GAP"][i],Vector2(columns[i],240),2,Arcade.CYAN)
	if rows.is_empty():
		var empty := "NO RACE ALL TIMES YET"
		var help := "FINISH RACE ALL ON THE PRACTICE FRIENDS BOARD"
		if series_records.unavailable:
			empty="RACE ALL TIMES UNAVAILABLE"
			help="CHECK SAVE ACCESS"
		Arcade.centered(canvas,empty,Vector2(754,356),3,Arcade.WHITE)
		Arcade.centered(canvas,help,Vector2(754,401),2,Arcade.MUTED)
	else:
		for i in range(mini(PAGE_SIZE,rows.size()-page*PAGE_SIZE)):
			var row := rows[page*PAGE_SIZE+i]
			var y := 289+i*56
			canvas.draw_rect(Rect2(431,y-23,650,46),Color("090920cc"))
			var ink: Color=COLORS[mini(row.rank-1,COLORS.size()-1)]
			Arcade.line(canvas,row.pilot,Vector2(columns[0],y),148,ink,3)
			Arcade.line(canvas,RunState.format_rush_time(row.time),Vector2(columns[1],y),150,Arcade.GOLD,3)
			Arcade.line(canvas,RunState.format_rush_time(row.target),Vector2(columns[2],y),116,Arcade.CYAN)
			var gap := RunState.time_gap(row.time,row.target)
			Arcade.line(canvas,gap,Vector2(columns[3],y),202,Arcade.gap_color(gap))
		Arcade.centered(canvas,"GHOSTS  ·  TARGET WHEN YOU SET YOUR PB",Vector2(754,523),2,Arcade.WHITE)
	var caption := active+"   ·   "+str(Rules.DATA.era_names[era]).to_upper()+"   ·   FASTEST RACE ALL BY STRENGTH"
	paint_strengths(canvas,caption)

func paint_boss_counts(canvas: Control) -> void:
	var caption := "LOCAL PRACTICE  ·  RIVAL GHOSTS BY BOSS"
	if practice_friends: caption="PRACTICE FRIENDS  ·  IMPORTED GHOSTS BY BOSS"
	elif practice_incomplete: caption="SOME PILOT PRACTICE TIMES ARE UNAVAILABLE"
	if not message.is_empty(): caption=message
	Arcade.line(canvas,caption,Vector2(550,610),990,Arcade.WHITE)
	for i in range(Rules.RUSH_ORDER.size()):
		var kind := Rules.RUSH_ORDER[i]
		var count: int=leaders.get(kind,0)
		var x := 184+244*i
		var ink := Arcade.GOLD if i==boss_index else Arcade.CYAN if count else Arcade.MUTED
		if i==boss_index: canvas.draw_rect(Rect2(x-95,638,190,4),ink)
		var texture := Visuals.preview(era,Visuals.ENEMY_ART[kind],0)
		canvas.draw_texture_rect(texture,Rect2(x-34,646,68,68),false,Color.WHITE if count else Color(1,1,1,0.42))
		Arcade.centered(canvas,Rules.ENEMY_NAMES[kind].to_upper(),Vector2(x,732),2,ink)
		Arcade.centered(canvas,"1 GHOST" if count==1 else "%d GHOSTS"%count,Vector2(x,765),2,Arcade.WHITE if count else Arcade.MUTED)

func paint_practice(canvas: Control) -> void:
	var count := 0
	for row in rows:
		if row.time>0: count+=1
	Arcade.centered(canvas,"BOSSES TIMED",Vector2(229,246),2,Arcade.CYAN)
	Arcade.line(canvas,"UNAVAILABLE" if practice.unavailable else "%d / %d"%[count,rows.size()],Vector2(229,289),364,Arcade.GOLD,5)
	Arcade.centered(canvas,"GHOST PRACTICE  ·  BEST TIMES",Vector2(751,176),3,Arcade.GOLD)
	for y in [210,553]:
		canvas.draw_rect(Rect2(431,y,650,2),Arcade.CYAN)
		canvas.draw_rect(Rect2(587,y,304,2),Color("ff419a"))
	Arcade.centered(canvas,"BOSS",Vector2(577,240),2,Arcade.CYAN)
	Arcade.centered(canvas,"TRAIN PB",Vector2(753,240),2,Arcade.GOLD)
	Arcade.centered(canvas,"RUSH LEG",Vector2(903,240),2,Arcade.CYAN)
	Arcade.centered(canvas,"GHOST",Vector2(1026,240),2,Arcade.CYAN)
	var focused_name := ""
	var missing := false
	for i in range(rows.size()):
		var row := rows[i]
		var y := 292+69*i
		var action: Button=race_buttons.get(i)
		var focused := action!=null and action.has_focus()
		var marked := focused or (action!=null and action.is_hovered())
		if focused:
			focused_name=Rules.ENEMY_NAMES[row.boss].to_upper()
			canvas.draw_rect(Rect2(431,y-30,650,60),Color("292550"))
		if marked:
			canvas.draw_rect(Rect2(431,y-30,650,60),Arcade.GOLD if focused else Arcade.CYAN,false,2)
		var texture := Visuals.preview(era,Visuals.ENEMY_ART[row.boss],0)
		canvas.draw_texture_rect(texture,Rect2(435,y-26,52,52),false)
		Arcade.line(canvas,Rules.ENEMY_NAMES[row.boss].to_upper(),Vector2(579,y),182,Arcade.GOLD if focused else Arcade.WHITE)
		Arcade.line(canvas,RunState.format_rush_time(row.time) if row.time>0 else "--:--.--",Vector2(753,y),146,Arcade.GOLD if row.time>0 else Arcade.MUTED,3)
		Arcade.line(canvas,RunState.format_rush_time(row.rush_leg) if row.rush_leg>0 else "--:--.--",Vector2(903,y),138,Arcade.CYAN if row.rush_leg>0 else Arcade.MUTED)
		if row.ready:
			if marked: canvas.draw_rect(Rect2(984,y-16,84,32),Arcade.GOLD)
			else: canvas.draw_rect(Rect2(984,y-16,84,32),Arcade.CYAN,false,2)
			Arcade.centered(canvas,"RACE",Vector2(1026,y),2,Arcade.SHADOW if marked else Arcade.CYAN)
		else:
			if row.time>0: missing=true
			Arcade.centered(canvas,"TIME" if row.time>0 else "--",Vector2(1026,y),2,Arcade.MUTED)
	var caption := active+"   ·   "+str(Rules.DATA.era_names[era]).to_upper()+"   ·   PRACTICE CLEARS"
	if not message.is_empty(): caption=message
	if practice.unavailable: caption="PRACTICE PBS UNAVAILABLE  ·  CHECK SAVE ACCESS"
	Arcade.line(canvas,caption,Vector2(550,598),990,Arcade.WHITE)
	for i in range(Rules.PRACTICE_WAVES.size()):
		var difficulty := Rules.PRACTICE_WAVES[i]
		var x := 162+194*i
		var selected := wave==difficulty
		if selected: canvas.draw_rect(Rect2(x-76,627,152,4),Arcade.GOLD)
		Arcade.centered(canvas,"WAVE %03d"%difficulty,Vector2(x,655),2,Arcade.GOLD if selected else Arcade.CYAN)
		for j in range(Rules.RUSH_ORDER.size()):
			var boss := Rules.RUSH_ORDER[j]
			var cleared := practice.best(era,difficulty,boss)>0
			var texture := Visuals.preview(era,Visuals.ENEMY_ART[boss],0)
			var at := Vector2(x-80+41*j,674)
			canvas.draw_texture_rect(texture,Rect2(at,Vector2(38,38)),false,Color.WHITE if cleared else Color(1,1,1,0.26))
			canvas.draw_rect(Rect2(at+Vector2(4,43),Vector2(30,4)),Arcade.GOLD if cleared else Color("494365"))
	var hint := "CHOOSE TRAIN ON THE FRIENDS BOARD TO SET A TIME"
	if missing: hint="TIME ONLY  ·  TIE OR BEAT YOUR PB IN TRAIN TO SAVE A GHOST"
	elif not race_buttons.is_empty(): hint="CHOOSE RACE TO CHALLENGE YOUR PRACTICE GHOST"
	if not focused_name.is_empty(): hint="%s  ·  VS YOUR PB GHOST  ·  %s RAIL"%[focused_name,Rules.RAILS[starting_rail]]
	Arcade.line(canvas,hint,Vector2(550,757),990,Arcade.CYAN)

func paint_comparison_header(canvas: Control, columns: Array, headers: Array, tones: Array) -> void:
	canvas.draw_rect(Rect2(32,586,1036,195),Color("090920cc"))
	for col in range(columns.size()):
		Arcade.centered(canvas,headers[col],Vector2(columns[col],605),2,tones[col])
	for y in [623,777]:
		canvas.draw_rect(Rect2(42,y,1016,2),Color("533699"))
		for col in range(1,columns.size()-1):
			if tones[col]!=Arcade.WHITE: canvas.draw_rect(Rect2(columns[col]-53,y,106,2),tones[col])

func paint_comparison_boss(canvas: Control, i: int, y: int, chosen: bool) -> void:
	if chosen:
		canvas.draw_rect(Rect2(32,y-18,1036,36),Color("292550"))
		canvas.draw_rect(Rect2(32,y-18,1036,36),Arcade.GOLD,false,2)
		Arcade.arrows(canvas,Vector2(550,y),534)
	var boss := Rules.RUSH_ORDER[i]
	var texture := Visuals.preview(era,Visuals.ENEMY_ART[boss],0)
	canvas.draw_texture_rect(texture,Rect2(40,y-16,32,32),false)
	Arcade.centered(canvas,Rules.ENEMY_NAMES[boss].to_upper(),Vector2(166,y),2,Arcade.GOLD if chosen else Arcade.WHITE)

func paint_practice_comparison(canvas: Control) -> void:
	var match_up := practice_comparison
	if practice.unavailable:
		Arcade.centered(canvas,"PRACTICE PBS UNAVAILABLE",Vector2(633,497),2,Arcade.MUTED)
	elif match_up.ahead+match_up.even+match_up.behind==0:
		Arcade.centered(canvas,"NO MATCHING PRACTICE PBS",Vector2(633,497),2,Arcade.MUTED)
	else:
		Arcade.centered(canvas,"%d AHEAD"%match_up.ahead,Vector2(504,497),2,Arcade.gap_color("AHEAD"))
		Arcade.centered(canvas,"%d EVEN"%match_up.even,Vector2(630,497),2,Arcade.GOLD)
		Arcade.centered(canvas,"%d BEHIND"%match_up.behind,Vector2(760,497),2,Arcade.gap_color("BEHIND"))
	Arcade.centered(canvas,"YOUR RAIL  "+Rules.RAILS[starting_rail],Vector2(957,497),2,Arcade.CYAN)

	var active := race_all.has_focus() or (training_id<0 and race_all.is_hovered() and not race_all.disabled)
	var strip := Rect2(433,516,646,33)
	var series_time := RunState.format_rush_time(match_up.series_best) if match_up.series_best>0 else "--:--.--"
	if series_records.unavailable: series_time="N/A"
	if race_all.disabled:
		Arcade.line(canvas,"RACE ALL  ·  PB %s  ·  %d / 4 GHOSTS IMPORTED"%[series_time,match_up.count],strip.get_center(),624,Arcade.MUTED)
	else:
		if active: canvas.draw_rect(strip,Arcade.GOLD)
		else: canvas.draw_rect(strip,Arcade.CYAN,false,2)
		var label := "RACE ALL  ·  PB %s  ·  VS %s %s"%[series_time,match_up.pilot,RunState.format_rush_time(match_up.total)]
		Arcade.line(canvas,label,strip.get_center(),624,Arcade.SHADOW if active else Arcade.GOLD)

	var columns := [148,371,566,815,1006]
	paint_comparison_header(canvas,columns,["BOSS","YOUR PB",match_up.pilot+" GHOST","YOUR GAP","RACE"],
		[Arcade.WHITE,Arcade.GOLD,Arcade.CYAN,Arcade.WHITE,Arcade.CYAN])
	for i in range(Rules.RUSH_ORDER.size()):
		var y := 644+37*i
		var item := leg_buttons[i]
		var chosen := item.has_focus() if training_id>=0 else i==boss_index
		paint_comparison_boss(canvas,i,y,chosen)
		var marked := item.has_focus() or (training_id<0 and not item.disabled and item.is_hovered())
		var ink := Arcade.GOLD if marked else Arcade.CYAN
		if not item.disabled:
			var rect := Rect2(columns[4]-42,y-14,84,28)
			if marked: canvas.draw_rect(rect,ink)
			else: canvas.draw_rect(rect,ink,false,2)
		Arcade.centered(canvas,"--" if item.disabled else "RACE",Vector2(columns[4],y),2,
			Arcade.MUTED if item.disabled else Arcade.SHADOW if marked else ink)
		var fight: Dictionary=match_up.fights[i]
		var best := RunState.format_rush_time(fight.best) if fight.best>0 else "--:--.--"
		var rival := RunState.format_rush_time(fight.rival) if fight.rival>0 else "--:--.--"
		Arcade.line(canvas,"N/A" if practice.unavailable else best,Vector2(columns[1],y),194,Arcade.GOLD if fight.best else Arcade.MUTED,3)
		Arcade.line(canvas,rival,Vector2(columns[2],y),194,Arcade.CYAN if fight.rival else Arcade.MUTED,3)
		Arcade.line(canvas,fight.gap if not fight.gap.is_empty() else "---",Vector2(columns[3],y),238,Arcade.gap_color(fight.gap))

func paint_comparison(canvas: Control) -> void:
	var pb: int=comparison.best
	var finish: String=comparison.legs[-1].gap
	canvas.draw_rect(Rect2(431,483,650,70),Color("090920cc"))
	var summary := "YOUR PB  %s   VS   %s  %s"%[personal.best_text(era,wave),comparison.pilot,RunState.format_rush_time(comparison.time)]
	var status := "FINISH  ·  "+finish
	if personal.unavailable: status="PERSONAL TIMES UNAVAILABLE"
	elif pb==0: status="SET A PERSONAL BEST TO COMPARE"
	elif comparison.legs[0].pb_split==0: status="FINISH ONLY  ·  "+finish
	if training_id>=0:
		for i in range(leg_buttons.size()):
			if not leg_buttons[i].has_focus(): continue
			var leg: Dictionary=comparison.legs[i]
			var record := RunState.format_rush_time(leg.practice_best) if leg.practice_best>0 else "--:--.--"
			summary="TRAIN PB  %s   VS   %s  %s"%[record,comparison.pilot,RunState.format_rush_time(leg.ghost_leg)]
			finish=RunState.time_gap(leg.practice_best,leg.ghost_leg)
			status="PB GAP  ·  "+finish if leg.practice_best>0 else "CLEAR TO SET A PRACTICE PB"
			if practice.unavailable: status="PRACTICE PBS UNAVAILABLE"
			break
	Arcade.line(canvas,summary,Vector2(754,500),640,Arcade.WHITE)
	Arcade.line(canvas,status,Vector2(638,533),398,Arcade.gap_color(finish))
	Arcade.centered(canvas,"YOUR RAIL  "+Rules.RAILS[starting_rail],Vector2(957,533),2,Arcade.CYAN)

	var training := training_id>=0
	var columns := [148,325,453,595,746,953]
	var headers := ["BOSS","PB LEG","GHOST LEG","PB SPLIT","GHOST SPLIT","SPLIT GAP"]
	var tones := [Arcade.WHITE,Arcade.GOLD,Arcade.CYAN,Arcade.GOLD,Arcade.CYAN,Arcade.WHITE]
	if training:
		columns=[148,317,445,614,785,957]
		headers=["PRACTICE","RUSH LEG","GHOST LEG","LEG GAP","TRAIN PB","PB GAP"]
		tones=[Arcade.WHITE,Arcade.WHITE,Arcade.CYAN,Arcade.WHITE,Arcade.GOLD,Arcade.WHITE]
	paint_comparison_header(canvas,columns,headers,tones)
	for i in range(Rules.RUSH_ORDER.size()):
		var y := 644+37*i
		var chosen := training_id>=0 and leg_buttons[i].has_focus()
		paint_comparison_boss(canvas,i,y,chosen)
		var row: Dictionary=comparison.legs[i]
		var times := [row.pb_leg,row.ghost_leg] if training else [row.pb_leg,row.ghost_leg,row.pb_split,row.ghost_split]
		for j in range(times.size()):
			var value: int=times[j]
			var label := RunState.format_rush_time(value) if value>0 else "--:--.--"
			Arcade.line(canvas,label,Vector2(columns[j+1],y),126,tones[j+1] if value>0 else Arcade.MUTED)
		var gap: String=row.gap
		if training:
			var leg_gap := RunState.time_gap(row.pb_leg,row.ghost_leg)
			Arcade.line(canvas,leg_gap if not leg_gap.is_empty() else "---",Vector2(columns[3],y),200,Arcade.gap_color(leg_gap))
			var best: int=row.practice_best
			var label := RunState.format_rush_time(best) if best>0 else "--:--.--"
			Arcade.line(canvas,"N/A" if practice.unavailable else label,Vector2(columns[4],y),122,Arcade.GOLD if best>0 else Arcade.MUTED)
			gap=RunState.time_gap(best,row.ghost_leg)
		Arcade.line(canvas,gap if not gap.is_empty() else "---",Vector2(columns[5],y),208,Arcade.gap_color(gap))
