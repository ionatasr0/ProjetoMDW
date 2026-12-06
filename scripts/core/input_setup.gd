extends Node
## Registra o mapa de entrada em código (teclado, mouse e controle físico).
## Os controles de toque (TouchControls) disparam as mesmas ações.

const KEYS := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"run": [KEY_SHIFT],
	"crouch": [KEY_C],
	"dodge": [KEY_SPACE],
	"attack": [KEY_J],
	"aim": [KEY_K],
	"block": [KEY_L],
	"interact": [KEY_E],
	"reload": [KEY_R],
	"ability": [KEY_F],
	"orion_scan": [KEY_Q],
	"orion_control": [KEY_G],
	"tablet": [KEY_TAB],
	"inventory": [KEY_I],
	"pause": [KEY_ESCAPE],
	"quick_1": [KEY_1],
	"quick_2": [KEY_2],
	"quick_3": [KEY_3],
	"quick_4": [KEY_4],
	"swap_weapon": [KEY_X],
	"cam_left": [KEY_Z],
	"cam_right": [KEY_V],
	"zoom_in": [KEY_EQUAL],
	"zoom_out": [KEY_MINUS],
	"diagnostics": [KEY_F3],
}

const PAD_BUTTONS := {
	"dodge": [JOY_BUTTON_B],
	"attack": [JOY_BUTTON_X],
	"interact": [JOY_BUTTON_A],
	"reload": [JOY_BUTTON_Y],
	"run": [JOY_BUTTON_LEFT_STICK],
	"crouch": [JOY_BUTTON_RIGHT_STICK],
	"block": [JOY_BUTTON_LEFT_SHOULDER],
	"ability": [JOY_BUTTON_RIGHT_SHOULDER],
	"tablet": [JOY_BUTTON_BACK],
	"pause": [JOY_BUTTON_START],
	"orion_scan": [JOY_BUTTON_DPAD_UP],
	"swap_weapon": [JOY_BUTTON_DPAD_DOWN],
	"cam_left": [JOY_BUTTON_DPAD_LEFT],
	"cam_right": [JOY_BUTTON_DPAD_RIGHT],
}


func _ready() -> void:
	for action in KEYS:
		_ensure(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action in PAD_BUTTONS:
		_ensure(action)
		for b in PAD_BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = b
			InputMap.action_add_event(action, ev)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_axis("aim", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("aim", mb)
	var wu := InputEventMouseButton.new()
	wu.button_index = MOUSE_BUTTON_WHEEL_UP
	InputMap.action_add_event("zoom_in", wu)
	var wd := InputEventMouseButton.new()
	wd.button_index = MOUSE_BUTTON_WHEEL_DOWN
	InputMap.action_add_event("zoom_out", wd)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


func _axis(action: String, axis: JoyAxis, value: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)
