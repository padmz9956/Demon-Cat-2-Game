class_name Tutorial
extends Control
## Demon Cat 3D - the first level's tutorial.
##
## One line across the screen at a time. A line fades off as soon as the cat
## does what it asks, and the next one comes up a moment later. Every line
## names the Xbox control and its keyboard equivalent.
##
## The jump, double jump and attack lines only count input made while they
## are on screen. The look and move lines read the cat's state back instead,
## because turning and walking are continuous: if he is already doing it when
## the line appears, the line goes straight out again.
##
## Esc / gamepad B dismisses the whole tutorial, for a player who has already
## seen it; the line fades and no further lines appear.
##
## When the lines are over - or skipped - `finished` fires and game.gd can hand
## the player a sticky prompt() (the living room's TV), which stays up until the
## world answers it and clear_prompt() takes it away.
##
## The room is played twice and the same screen serves both passes: the second
## one starts ATTACK_STEPS instead, which brings the claw back now that there
## are holy mice to swing at. Its last line is answered by `struck`, the only
## action here that carries an argument.
##
## Files: tutorial.gd, built and started by game.gd.

## Fired when the last control line is done, or the tutorial is dismissed.
signal finished

const FADE_IN := 0.3
const FADE_OUT := 0.35
const GAP := 0.5

## Each line, and the Player signal that completes it (the first two are read
## back from the cat in _process, so their second field is only a label).
const STEPS := [
	["Look around with the RIGHT STICK - or the ARROW KEYS", "looked"],
	["Move with the LEFT STICK - or the W A S D keys", "walked"],
	["Jump with the A button - or the SPACE bar", "jumped"],
	["Double jump: tap A twice in the air - or tap SPACE twice", "double_jumped"],
	["Attack with the X button - or the X key", "attacked"],
]

## The second pass, with the mice in the room: the claw, then the mouse it is
## meant for. `struck` fires only when a swing actually finds one of them.
const ATTACK_STEPS := [
	["Attack with the X button - or the X key", "attacked"],
	["Get close to a mouse and claw it: X button - or the X key", "struck"],
]

var _steps: Array = STEPS
var _label: Label
var _player: Player
var _index := 0
var _busy := false  # true while a line fades in or out
var _done := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_label = Label.new()
	_label.name = "Line"
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 120.0
	_label.offset_right = -120.0
	_label.offset_top = -260.0
	_label.offset_bottom = -60.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 54)
	_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	_label.add_theme_color_override("font_outline_color", Color(0.28, 0.04, 0.14))
	_label.add_theme_constant_override("outline_size", 20)
	_label.modulate.a = 0.0
	add_child(_label)


## Starts the control lines and listens to what the cat does.
func start(player: Player) -> void:
	start_steps(STEPS, player)


## Starts any list of [line, action] pairs. The two read-back actions are
## skipped here, because _process watches the cat for them; `struck` is the
## only one whose signal brings its target along.
func start_steps(steps: Array, player: Player) -> void:
	_steps = steps
	_player = player
	for i in _steps.size():
		var action: String = str(_steps[i][1])
		if action == "looked" or action == "walked":
			continue
		if action == "struck":
			player.struck.connect(_on_struck.bind(i))
		else:
			player.connect(action, _on_step_done.bind(i))
	_show(0)


func _unhandled_input(event: InputEvent) -> void:
	if _done or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	_dismiss()


## Ends the tutorial on the spot: the running line fades and nothing else
## comes up, even mid-transition.
func _dismiss() -> void:
	if _done:
		return
	_done = true
	create_tween().tween_property(_label, "modulate:a", 0.0, FADE_OUT)
	finished.emit()


## A sticky line in the same style, shown once the steps are over: the player
## has to do something in the world to answer it, so it never advances itself.
func prompt(text: String) -> void:
	_done = true
	_busy = false
	_label.text = text
	create_tween().tween_property(_label, "modulate:a", 1.0, FADE_IN)


## Fades the sticky line away once the player has answered it.
func clear_prompt() -> void:
	create_tween().tween_property(_label, "modulate:a", 0.0, FADE_OUT)


func _process(_delta: float) -> void:
	# Both read the cat's state back, so neither line can be missed or hang.
	if _done or _busy or _player == null:
		return
	var action: String = str(_steps[_index][1])
	if action == "looked" and _player.has_looked():
		_advance()
	elif action == "walked" and _player.has_walked():
		_advance()


func _show(index: int) -> void:
	if _done:
		return
	_busy = true
	_index = index
	_label.text = str(_steps[index][0])
	var tw := create_tween()
	tw.tween_property(_label, "modulate:a", 1.0, FADE_IN)
	tw.finished.connect(_on_line_shown)


func _on_line_shown() -> void:
	_busy = false


func _on_step_done(step: int) -> void:
	if _done or _busy or step != _index:
		return
	_advance()


## The claw found something: the signal hands over the target first, then the
## step number bind() put after it.
func _on_struck(_target: Node3D, step: int) -> void:
	_on_step_done(step)


func _advance() -> void:
	if _done or _busy:
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_label, "modulate:a", 0.0, FADE_OUT)
	await tw.finished
	if _done:
		return  # dismissed while this line was fading out
	if _index + 1 >= _steps.size():
		_done = true
		finished.emit()
		return
	await get_tree().create_timer(GAP).timeout
	_show(_index + 1)
