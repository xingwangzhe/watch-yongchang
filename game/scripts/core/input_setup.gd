class_name InputSetup
extends RefCounted

## 可改键的动作清单。键位默认值只在这里定义，设置页读同一份数据。
const BINDABLE := {
	"move_left": {"keys": [KEY_A, KEY_LEFT], "mouse": []},
	"move_right": {"keys": [KEY_D, KEY_RIGHT], "mouse": []},
	"move_up": {"keys": [KEY_W, KEY_UP], "mouse": []},
	"move_down": {"keys": [KEY_S, KEY_DOWN], "mouse": []},
	"dash": {"keys": [KEY_SPACE], "mouse": []},
	"interact": {"keys": [KEY_E, KEY_ENTER], "mouse": []},
	"attack": {"keys": [], "mouse": [MOUSE_BUTTON_LEFT]},
	"toggle_codex": {"keys": [KEY_C], "mouse": []},
	"toggle_auto_attack": {"keys": [KEY_X], "mouse": []},
}
const ORDER := [
	"move_left", "move_right", "move_up", "move_down",
	"dash", "interact", "attack", "toggle_codex", "toggle_auto_attack",
]
const GAMEPAD_UI_BUTTONS := {
	"ui_accept": [JOY_BUTTON_A],
	"ui_cancel": [JOY_BUTTON_B],
	"ui_focus_next": [JOY_BUTTON_RIGHT_SHOULDER],
	"ui_focus_prev": [JOY_BUTTON_LEFT_SHOULDER],
}


static func ensure_defaults() -> void:
	for action in ORDER:
		_ensure_default_events(action)
	_ensure_gamepad_defaults()
	_ensure_gamepad_ui_defaults()


## Standard Android and Bluetooth pad layout: left stick moves, south button attacks,
## east button dashes, and west button interacts. Kept outside remappable keyboard tokens.
static func _ensure_gamepad_defaults() -> void:
	var axes := {
		"move_left": [[JOY_AXIS_LEFT_X, -1.0]],
		"move_right": [[JOY_AXIS_LEFT_X, 1.0]],
		"move_up": [[JOY_AXIS_LEFT_Y, -1.0]],
		"move_down": [[JOY_AXIS_LEFT_Y, 1.0]],
	}
	for action in axes:
		for binding in axes[action] as Array:
			var event := InputEventJoypadMotion.new()
			event.axis = int(binding[0])
			event.axis_value = float(binding[1])
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	var buttons := {
		"move_left": [JOY_BUTTON_DPAD_LEFT],
		"move_right": [JOY_BUTTON_DPAD_RIGHT],
		"move_up": [JOY_BUTTON_DPAD_UP],
		"move_down": [JOY_BUTTON_DPAD_DOWN],
		"dash": [JOY_BUTTON_B],
		"interact": [JOY_BUTTON_X],
		"attack": [JOY_BUTTON_A],
		"toggle_codex": [JOY_BUTTON_Y],
		"toggle_auto_attack": [JOY_BUTTON_BACK],
	}
	for action in buttons:
		for button in buttons[action] as Array:
			var event := InputEventJoypadButton.new()
			event.device = -1
			event.button_index = int(button)
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)


## UI acceptance and cancel must work without a keyboard on handhelds. Gameplay
## pause uses Start so the east face button can remain dash during battle.
static func _ensure_gamepad_ui_defaults() -> void:
	for action in GAMEPAD_UI_BUTTONS:
		_ensure_action(action)
		for button in GAMEPAD_UI_BUTTONS[action] as Array:
			var event := InputEventJoypadButton.new()
			event.device = -1
			event.button_index = int(button)
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	_ensure_action("pause")
	var pause_defaults := {
		"key": KEY_ESCAPE,
		"button": JOY_BUTTON_START,
	}
	var escape := InputEventKey.new()
	escape.physical_keycode = int(pause_defaults["key"])
	if not InputMap.action_has_event("pause", escape):
		InputMap.action_add_event("pause", escape)
	var start := InputEventJoypadButton.new()
	start.device = -1
	start.button_index = int(pause_defaults["button"])
	if not InputMap.action_has_event("pause", start):
		InputMap.action_add_event("pause", start)


static func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


static func _ensure_default_events(action: String) -> void:
	var meta: Dictionary = BINDABLE[action]
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in meta["keys"] as Array:
		var event := InputEventKey.new()
		event.physical_keycode = int(key)
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
	for button in meta["mouse"] as Array:
		var event := InputEventMouseButton.new()
		event.button_index = int(button)
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


## 用存档里的 "k:65" / "m:1" token 覆盖按键；缺项或坏项回退默认。
static func apply_bindings(bindings: Dictionary) -> void:
	ensure_defaults()
	for action in ORDER:
		var tokens: Array = bindings.get(action, []) as Array
		if tokens.is_empty():
			continue
		var events := _events_from_tokens(tokens)
		if events.is_empty():
			continue
		InputMap.action_erase_events(action)
		for event in events:
			InputMap.action_add_event(action, event)
	_ensure_gamepad_defaults()
	_ensure_gamepad_ui_defaults()


static func _events_from_tokens(tokens: Array) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	for raw in tokens:
		var token := str(raw)
		if token.begins_with("k:"):
			var key := int(token.substr(2))
			if key <= 0:
				continue
			var event := InputEventKey.new()
			event.physical_keycode = key
			events.append(event)
		elif token.begins_with("m:"):
			var button := int(token.substr(2))
			if button <= 0:
				continue
			var event := InputEventMouseButton.new()
			event.button_index = button
			events.append(event)
	return events


## 把一个输入事件序列化成 token；不支持的设备返回空串。
static func token_from_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		var code := int(key_event.physical_keycode)
		if code <= 0:
			code = int(key_event.keycode)
		if code <= 0:
			return ""
		return "k:%d" % code
	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		return "m:%d" % button_event.button_index
	return ""


## 清空全部自定义键位并恢复默认。
static func reset_to_defaults() -> void:
	for action in ORDER:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		_ensure_default_events(action)
	_ensure_gamepad_defaults()
	_ensure_gamepad_ui_defaults()


static func describe(action: String) -> String:
	var parts: Array[String] = []
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			var code := int(key_event.physical_keycode)
			if code <= 0:
				code = int(key_event.keycode)
			if code > 0:
				parts.append(OS.get_keycode_string(code))
		elif event is InputEventMouseButton:
			parts.append(mouse_name((event as InputEventMouseButton).button_index))
	if parts.is_empty():
		return "—"
	return " / ".join(parts)


static func mouse_name(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT:
			return Locale.t("input.mouse_left")
		MOUSE_BUTTON_RIGHT:
			return Locale.t("input.mouse_right")
		MOUSE_BUTTON_MIDDLE:
			return Locale.t("input.mouse_middle")
		_:
			return Locale.t("input.mouse_other", {"index": button})


## 返回已占用同一 token 的其它动作 id；没有冲突返回空串。
static func conflict_for(action: String, token: String) -> String:
	for other in ORDER:
		if other == action:
			continue
		for existing in tokens_for(other):
			if existing == token:
				return other
	return ""


static func tokens_for(action: String) -> Array[String]:
	var tokens: Array[String] = []
	for event in InputMap.action_get_events(action):
		var token := token_from_event(event)
		if not token.is_empty():
			tokens.append(token)
	return tokens
