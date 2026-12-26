extends RefCounted
const Library := preload("res://scripts/core/shared_ghosts.gd")
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
const RushBoard := preload("res://scripts/ui/rush_board.gd")
var board: RushBoard
var practice_library: Library:
	get: return board.practice_library
var library: Library
# An event is either a full rush (-1) or one boss in rush order.
var leg := -1
var event_name: String:
	get: return "Full rush" if leg<0 else Rules.ENEMY_NAMES[Rules.RUSH_ORDER[leg]]
var friend_rows: Array[int]=[]
var last_import := {}
var index := 0
var best := {}
var era := 0
var wave := 10
var pilot := ""
var export_name := ""
var message := ""
var confirming := false
var from_results := false

func open(slots: SaveSlots, profile: Profile, id: String, standings: RushBoard, returning: bool = false) -> void:
	board=standings
	last_import={}
	from_results=returning
	board.library.open(slots,profile.path)
	practice_library.open(slots,profile.path)
	pilot=slots.title(id).to_upper()
	era=board.era
	wave=board.wave
	export_name=slots.pilot_name(id)
	if export_name.is_empty(): export_name="ORIGINAL" if id=="original" else "PILOT"+id
	board.personal.read(profile.path)
	board.practice.read(profile.path)
	confirming=false
	select_event(board.boss_index if returning or board.boss_filter or board.mode in [RushBoard.Mode.PRACTICE,RushBoard.Mode.RACE_ALL] else -1)
	if returning:
		var last := friend_rows.find(library.entries.find(board.last_friend))
		if last>=0: index=last

func select_event(value: int) -> void:
	leg=value
	library=board.library if leg<0 else practice_library
	if leg<0: best=Library.personal(board.personal,export_name,era,wave)
	else: best=Library.personal_practice(board.practice,export_name,era,wave,Rules.RUSH_ORDER[leg])
	message=library.error if library.blocked else ""
	rebuild_rows()

func rebuild_rows() -> void:
	friend_rows.clear()
	index=-1
	for i in range(library.entries.size()):
		var entry := library.entries[i]
		if leg>=0 and entry.boss!=Rules.RUSH_ORDER[leg]: continue
		if index<0 and entry.era==era and entry.wave==wave: index=friend_rows.size()
		friend_rows.append(i)
	index=maxi(index,0)

func selected() -> Dictionary:
	return {} if friend_rows.is_empty() else library.entries[friend_rows[index]]

func remove_selected() -> void:
	confirming=false
	if friend_rows.is_empty(): return
	var previous := index
	if library.remove(friend_rows[index]):
		rebuild_rows()
		index=clampi(previous,0,maxi(0,friend_rows.size()-1))
		message="Ghost removed."
	else: message=library.error

func filename() -> String:
	var suffix := "" if leg<0 else "-"+event_name.replace(" ","-")
	return "BOC-%s%s-E%d-W%d.bocghost"%[export_name,suffix,era+1,wave]

func file_chosen(path: String, exporting: bool) -> bool:
	if exporting:
		if path.get_extension().is_empty() and not FileAccess.file_exists(path+"."+Library.EXTENSION):
			path+="."+Library.EXTENSION
		var saved := library.export_file(path,best)
		message="Ghost exported. Share the .bocghost file." if saved else library.error
		return saved
	# Detect the file independently of the current event. A failed import
	# leaves both the selected ghost and the visible event unchanged.
	var raw: Variant=Library.read_data(path,Library.MAX_FILE)
	var single: bool=raw is Dictionary and raw.get("format") is String and raw.format==Library.PRACTICE_FORMAT
	var target := practice_library if single else board.library
	var count := target.entries.size()
	var result := target.import_data(raw)
	if result<0:
		message=target.error
		return false
	select_event(Rules.RUSH_ORDER.find(target.entries[result].boss) if single else -1)
	index=friend_rows.find(result)
	last_import=selected()
	message="Ghost imported." if target.entries.size()>count else "Already imported. Ghost selected."
	return true

func paint(canvas: Control, profile: Profile) -> void:
	var x := 272
	Arcade.centered(canvas,"YOUR BEST   ·   "+pilot,Vector2(x,176),2,Arcade.CYAN)
	Arcade.line(canvas,"%s  ·  WAVE %d"%[str(Rules.DATA.era_names[era]).to_upper(),wave],Vector2(x,213),465,Arcade.WHITE)
	var time := board.personal.best(era,wave) if leg<0 else board.practice.best(era,wave,Rules.RUSH_ORDER[leg])
	Arcade.centered(canvas,"--:--.--" if time==0 else RunState.format_rush_time(time),Vector2(x,266),5,Arcade.GOLD)
	if best.is_empty():
		var hint := "SET A RECORDED BEST TO EXPORT"
		if time>0: hint="TIE OR BEAT YOUR PB TO RECORD"
		if (board.practice.unavailable if leg>=0 else board.personal.unavailable): hint="RECORDS UNAVAILABLE"
		Arcade.centered(canvas,hint,Vector2(x,316),2,Arcade.MUTED)
	for y in [201,680]:
		canvas.draw_rect(Rect2(532,y,512,2),Arcade.CYAN)
		canvas.draw_rect(Rect2(675,y,226,2),Color("ff419a"))
	x=788
	Arcade.centered(canvas,"FRIENDS" if leg<0 else "PRACTICE  ·  FRIENDS",Vector2(x,166),3,Arcade.CYAN)
	var entry := selected()
	if entry.is_empty():
		for i in range(3):
			Visuals.draw_ship(canvas,Vector2(x+(i-1)*117,355+abs(i-1)*48),3,era,[i*3,i*3,i*3])
		Arcade.centered(canvas,"GHOSTS UNAVAILABLE" if library.blocked else "NO GHOSTS YET",Vector2(x,506),3,Arcade.WHITE)
		Arcade.centered(canvas,"CHECK SAVE ACCESS" if library.blocked else "IMPORT A .BOCGHOST FILE TO RACE",Vector2(x,566),2,Arcade.CYAN)
	else:
		var unlocked: bool=entry.era<=profile.highest_era
		if unlocked: Visuals.draw_ship(canvas,Vector2(x,280),4,entry.era,entry.ghost.levels)
		else: Arcade.centered(canvas,"ERA LOCKED",Vector2(x,280),3,Arcade.MUTED)
		Arcade.centered(canvas,entry.pilot,Vector2(x,369),5,Arcade.WHITE)
		Arcade.line(canvas,"%s  ·  WAVE %d"%[str(Rules.DATA.era_names[entry.era]).to_upper(),entry.wave],Vector2(x,418),498,Arcade.CYAN)
		Arcade.centered(canvas,RunState.format_rush_time(entry.time),Vector2(x,465),4,Arcade.GOLD)
		if leg>=0:
			if unlocked:
				var texture := Visuals.preview(entry.era,Visuals.ENEMY_ART[entry.boss],0)
				canvas.draw_texture_rect(texture,Rect2(x-206,535,96,96),false)
			Arcade.centered(canvas,event_name.to_upper(),Vector2(x+50,543),3,Arcade.WHITE)
			var pb := board.practice.best(entry.era,entry.wave,entry.boss)
			var gap := RunState.time_gap(pb,entry.time)
			var label := "YOUR PB  "+(RunState.format_rush_time(pb) if pb>0 else "--:--.--")
			Arcade.centered(canvas,label,Vector2(x+50,591),2,Arcade.CYAN)
			Arcade.centered(canvas,gap if pb>0 else "NO PRACTICE PB YET",Vector2(x+50,630),2,Arcade.gap_color(gap))
		else:
			for i in range(Rules.RUSH_ORDER.size()):
				Arcade.centered(canvas,Rules.ENEMY_NAMES[Rules.RUSH_ORDER[i]].to_upper(),Vector2(x-99,528+i*36),2,Arcade.WHITE)
				Arcade.centered(canvas,RunState.format_rush_time(entry.splits[i]),Vector2(x+119,528+i*36),2,Arcade.CYAN)
	var status := message
	if confirming: status="Remove this imported ghost? The shared file stays on disk."
	elif status.is_empty() and leg<0: status="Change event to share or race a single boss."
	elif status.is_empty(): status="Export uses the leaderboard era and strength. Race uses the imported event."
	Arcade.line(canvas,status.to_upper(),Vector2(550,748),1030,Arcade.GOLD if confirming or not message.is_empty() else Arcade.MUTED)
