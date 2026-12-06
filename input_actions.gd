extends Node
## Central input map for Demon Cat 3D.
##
## Registered as an autoload (Project Settings -> Autoload), so it runs once at
## startup and every scene shares the same actions.
##
## Keyboard                                     Xbox-style pad
##   move_*  WASD                                  left stick
##   look_*  arrow keys                            right stick
##   jump    Space                                 A        (press again in the air = double jump)
##   attack  X                                     X
##   interact E                                    Y
##   pause   Esc                                   Start
##
## Nothing is created twice: an action that already exists (for example one you
## add by hand in Project Settings -> Input Map) is left exactly as it is.

const DEADZONE := 0.25


func _ready() -> void:
	_setup_gameplay()
	_setup_menu_stick()
	_setup_menu_buttons()


func _setup_gameplay() -> void:
	# Moving the player: WASD / left stick.
	_action(&"move_left", [_key(KEY_A), _stick(JOY_AXIS_LEFT_X, -1.0)])
	_action(&"move_right", [_key(KEY_D), _stick(JOY_AXIS_LEFT_X, 1.0)])
	_action(&"move_forward", [_key(KEY_W), _stick(JOY_AXIS_LEFT_Y, -1.0)])
	_action(&"move_back", [_key(KEY_S), _stick(JOY_AXIS_LEFT_Y, 1.0)])

	# Moving the camera: arrow keys / right stick.
	_action(&"look_left", [_key(KEY_LEFT), _stick(JOY_AXIS_RIGHT_X, -1.0)])
	_action(&"look_right", [_key(KEY_RIGHT), _stick(JOY_AXIS_RIGHT_X, 1.0)])
	_action(&"look_up", [_key(KEY_UP), _stick(JOY_AXIS_RIGHT_Y, -1.0)])
	_action(&"look_down", [_key(KEY_DOWN), _stick(JOY_AXIS_RIGHT_Y, 1.0)])

	# Jump and attack. Double jump is not a separate action: the player script
	# counts jump presses while airborne and allows one extra.
	_action(&"jump", [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_action(&"attack", [_key(KEY_X), _button(JOY_BUTTON_X)])
	_action(&"interact", [_key(KEY_E), _button(JOY_BUTTON_Y)])

	# Pause: Esc / Start. Esc is also ui_cancel, which stays the tutorial's
	# dismissal while it is up; Start only ever pauses.
	_action(&"pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])


## Menu focus navigation: the D-pad is part of Godot's built-in ui_up/down/
## left/right, so this only adds the left stick, and only if that axis is not
## already bound there.
func _setup_menu_stick() -> void:
	_add_stick_to(&"ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_stick_to(&"ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_stick_to(&"ui_left", JOY_AXIS_LEFT_X, -1.0)
	_add_stick_to(&"ui_right", JOY_AXIS_LEFT_X, 1.0)


## The pad's A/B are the menu's accept and back. Godot's built-in ui_accept and
## ui_cancel do not always carry the pad buttons, so they are added here.
func _setup_menu_buttons() -> void:
	_add_button_to(&"ui_accept", JOY_BUTTON_A)
	_add_button_to(&"ui_cancel", JOY_BUTTON_B)


# ------------------------------------------------------------------ helpers --

func _action(action: StringName, events: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, DEADZONE)
	for event in events:
		InputMap.action_add_event(action, event)


func _add_button_to(action: StringName, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return
	InputMap.action_add_event(action, _button(button))


func _add_stick_to(action: StringName, axis: JoyAxis, value: float) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			if motion.axis == axis and signf(motion.axis_value) == signf(value):
				return
	InputMap.action_add_event(action, _stick(axis, value))


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


func _button(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event


func _stick(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event
