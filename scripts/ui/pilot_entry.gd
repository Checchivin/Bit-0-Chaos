extends Control
## Bitmap name plate with native focusable keys for pads, keyboard and mouse.
signal submitted(value: String)
signal cancelled
signal changed
const Arcade := preload("res://scripts/ui/arcade_menu.gd")
var value := ""
var target := ""
var identity := ""
var message := ""
var done: Button
var replacing := false

func setup(slots: SaveSlots, id: String) -> void:
	target=id
	if not id.is_empty():
		identity=slots.pilot_identity(id)
		value=slots.pilot_name(id)
		replacing=true
	size=Vector2(1100,860)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	use_parent_material=true
	for i in range(SaveSlots.LETTERS.length()):
		var key := SaveSlots.LETTERS[i]
		add_key(key,Vector2(550+(i%9-4)*83,355+(i/9)*73),72)
	for i in range(4):
		var item := add_key(["BACK","CLEAR","DEL","DONE"][i],Vector2(274+i*184,686),170)
		if i==3: done=item
	get_child(0).grab_focus.call_deferred()

func add_key(label: String, center: Vector2, width: int) -> Button:
	var item := Button.new()
	item.text=label
	item.size=Vector2(width,60)
	item.position=center-item.size/2
	item.self_modulate.a=0
	item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	item.pressed.connect(choose.bind(label))
	item.focus_entered.connect(queue_redraw)
	item.focus_exited.connect(queue_redraw)
	item.mouse_entered.connect(queue_redraw)
	item.mouse_exited.connect(queue_redraw)
	add_child(item)
	return item

func choose(key: String) -> void:
	message=""
	changed.emit()
	if replacing and key.length()==1: value=""
	replacing=false
	match key:
		"BACK": cancelled.emit(); return
		"DEL": value=value.left(maxi(0,value.length()-1))
		"CLEAR": value=""
		"DONE":
			if SaveSlots.valid_name(value):
				submitted.emit(value)
				return
			message="ENTER A NAME FIRST"
		_:
			if value.length()<SaveSlots.NAME_LENGTH: value+=key
			if value.length()==SaveSlots.NAME_LENGTH: done.grab_focus()
	queue_redraw()

func type_key(event: InputEventKey) -> bool:
	if not event.pressed or event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return false
	if event.keycode==KEY_BACKSPACE or event.keycode==KEY_DELETE:
		choose("DEL")
		return true
	var code := event.unicode if event.unicode!=0 else event.keycode
	if code<32 or code>126: return false
	var key := String.chr(code).to_upper()
	if not SaveSlots.LETTERS.contains(key): return false
	choose(key)
	done.grab_focus()
	return true

func _draw() -> void:
	Arcade.centered(self,"TYPE OR SELECT UP TO 8 LETTERS AND NUMBERS",Vector2(550,162),2,Arcade.CYAN)
	for i in range(SaveSlots.NAME_LENGTH):
		var at := Vector2(270+i*80,233)
		var ink := Arcade.GOLD if i==value.length() else Arcade.CYAN
		if i<value.length(): Arcade.centered(self,value[i],at,8,Arcade.WHITE)
		elif i==value.length(): draw_rect(Rect2(at+Vector2(-17,19),Vector2(34,7)),ink)
		draw_rect(Rect2(at+Vector2(-28,42),Vector2(56,4)),ink)
	for item: Button in get_children():
		var at := item.position+item.size/2
		var ink := Arcade.GOLD if item.has_focus() else Arcade.CYAN if item.is_hovered() or item==done else Arcade.WHITE
		if item.has_focus():
			draw_rect(item.get_rect(),Color("27204b"))
			draw_rect(item.get_rect(),ink,false,3)
		Arcade.centered(self,item.text,at,4 if item.text.length()==1 else 3,ink)
	Arcade.line(self,message,Vector2(550,759),1000,Arcade.GOLD)
