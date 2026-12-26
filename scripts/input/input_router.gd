class_name InputRouter
extends RefCounted
const LABELS: Dictionary = {
	"move_left":"Move left", "move_right":"Move right", "move_up":"Move up", "move_down":"Move down",
	"fire":"Fire", "special":"Pulse", "pause":"Pause", "confirm":"Confirm", "back":"Back"
}
const ACTIONS: Array[String] = ["move_left","move_right","move_up","move_down","fire","special","pause","confirm","back"]
const CABINET := ["move_left","move_right","move_up","move_down","fire","special","pause","back"]
const ALL_DEVICES := -1
static func setup() -> void:
	var keys: Array = [[KEY_A,KEY_LEFT],[KEY_D,KEY_RIGHT],[KEY_W,KEY_UP],[KEY_S,KEY_DOWN],[KEY_SPACE],[KEY_SHIFT],[KEY_ESCAPE],[KEY_ENTER,KEY_SPACE],[KEY_ESCAPE]]
	var buttons: Array[int] = [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_START,JOY_BUTTON_A,JOY_BUTTON_B]
	for i: int in range(ACTIONS.size()):
		if not InputMap.has_action(ACTIONS[i]): InputMap.add_action(ACTIONS[i],0.3)
		InputMap.action_erase_events(ACTIONS[i])
		for key: int in keys[i]:
			var event := InputEventKey.new(); event.device=ALL_DEVICES; event.physical_keycode=key; InputMap.action_add_event(ACTIONS[i],event)
		var joy := InputEventJoypadButton.new(); joy.device=ALL_DEVICES; joy.button_index=buttons[i]; InputMap.action_add_event(ACTIONS[i],joy)
		if i<4:
			var motion := InputEventJoypadMotion.new(); motion.device=ALL_DEVICES; motion.axis=JOY_AXIS_LEFT_X if i<2 else JOY_AXIS_LEFT_Y; motion.axis_value=-1.0 if i%2==0 else 1.0; InputMap.action_add_event(ACTIONS[i],motion)
	# Godot Control navigation shares these bindings.
	sync_ui()
static func sync_ui() -> void:
	for pair: Array in [["ui_left","move_left"],["ui_right","move_right"],["ui_up","move_up"],["ui_down","move_down"],["ui_accept","confirm"],["ui_cancel","back"]]:
		InputMap.action_erase_events(pair[0])
		InputMap.action_set_deadzone(pair[0],InputMap.action_get_deadzone(pair[1]))
		for event: InputEvent in InputMap.action_get_events(pair[1]): InputMap.action_add_event(pair[0],event)
static func vector() -> Vector2:
	return Vector2(Input.get_action_strength("move_right")-Input.get_action_strength("move_left"),Input.get_action_strength("move_down")-Input.get_action_strength("move_up"))
static func movement_neutral() -> bool:
	for action: String in ["move_left","move_right","move_up","move_down"]:
		if Input.get_action_strength(action)>=0.2: return false
	return true

static func restore(bindings: Dictionary, deadzone: float) -> void:
	for action: String in ACTIONS:
		InputMap.action_set_deadzone(action,clampf(deadzone,0.15,0.8))
		if bindings.has(action):
			InputMap.action_erase_events(action)
			for entry: Dictionary in bindings[action]:
				var event: InputEvent
				if entry.type=="key":
					var key := InputEventKey.new(); key.physical_keycode=int(entry.code); event=key
				elif entry.type=="button":
					var button := InputEventJoypadButton.new(); button.button_index=int(entry.code); event=button
				elif entry.type=="axis":
					var motion := InputEventJoypadMotion.new(); motion.axis=int(entry.code); motion.axis_value=float(entry.value); event=motion
				else: continue
				event.device=ALL_DEVICES
				InputMap.action_add_event(action,event)
	sync_ui()

static func describe(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key: int=event.physical_keycode if event.physical_keycode else event.keycode
		if key>0: return {"type":"key","code":key}
	elif event is InputEventJoypadButton and event.button_index>=0 and event.button_index<=127:
		return {"type":"button","code":event.button_index}
	elif event is InputEventJoypadMotion and event.axis>=0 and event.axis<JOY_AXIS_MAX and absf(event.axis_value)>=0.7:
		return {"type":"axis","code":event.axis,"value":signf(event.axis_value)}
	return {}

static func replace_binding(action: String, chosen: Dictionary, reserved: Array) -> Array:
	var result := [chosen]
	for event in InputMap.action_get_events(action):
		var prior := describe(event)
		if not prior.is_empty() and prior.type!=chosen.type and not reserved.has(prior):
			result.append(prior)
	return result

# Build the whole cabinet layout before changing live controls. This also
# allows button swaps that would conflict if assigned one action at a time.
static func cabinet_layout(inputs: Array[Dictionary]) -> Dictionary:
	var result := {}
	for action in ACTIONS:
		var index := CABINET.find("fire" if action=="confirm" else action)
		result[action]=replace_binding(action,inputs[index],inputs)
	return result

static func bind(action: String, event: InputEvent, bindings: Dictionary) -> bool:
	# Conflicts within movement or command groups are rejected. Confirm/Fire may share.
	var group: Array = ACTIONS.slice(0,4) if action.begins_with("move_") else ["fire","special","pause"] if action in ["fire","special","pause"] else ["confirm","back"]
	var chosen := describe(event)
	if chosen.is_empty(): return false
	for other: String in group:
		if other==action: continue
		for existing in InputMap.action_get_events(other):
			if describe(existing)==chosen: return false
	bindings[action]=replace_binding(action,chosen,[])
	restore(bindings,InputMap.action_get_deadzone(action)); return true

static func binding_text(action: String, gamepad: bool) -> String:
	var names: PackedStringArray = []
	for event: InputEvent in InputMap.action_get_events(action):
		if gamepad and event is InputEventJoypadButton:
			var buttons: Dictionary = {
				JOY_BUTTON_A:"A", JOY_BUTTON_B:"B", JOY_BUTTON_X:"X", JOY_BUTTON_Y:"Y",
				JOY_BUTTON_START:"Start", JOY_BUTTON_BACK:"Select", JOY_BUTTON_LEFT_SHOULDER:"LB",
				JOY_BUTTON_RIGHT_SHOULDER:"RB", JOY_BUTTON_DPAD_LEFT:"D-pad left", JOY_BUTTON_DPAD_RIGHT:"D-pad right",
				JOY_BUTTON_DPAD_UP:"D-pad up", JOY_BUTTON_DPAD_DOWN:"D-pad down"
			}
			names.append(str(buttons.get(event.button_index,"Button %d"%event.button_index)))
		elif gamepad and event is InputEventJoypadMotion:
			if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] and action.begins_with("move_"):
				names.append("Stick")
			else:
				names.append("Axis %d%s"%[event.axis,"+" if event.axis_value>0 else "-"])
		elif not gamepad and event is InputEventKey:
			var key: int=event.physical_keycode
			if DisplayServer.get_name()!="headless":
				key=DisplayServer.keyboard_get_keycode_from_physical(key)
			var arrows: Dictionary={KEY_LEFT:"←",KEY_RIGHT:"→",KEY_UP:"↑",KEY_DOWN:"↓"}
			names.append(str(arrows.get(key,OS.get_keycode_string(key if key!=0 else event.physical_keycode))))
	return " / ".join(names) if not names.is_empty() else "Unbound"
