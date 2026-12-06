extends Control
## Options screen: "Control Layout" and "Audio" tabs, plus a return button.
##
## Return goes to back_scene_path, the main menu by default. The pause menu
## clears it and shows this screen as its own overlay, so Return just closes
## it and the pause menu comes back.
##
## Reachable with keyboard or an Xbox-style pad: arrows / left stick move focus,
## Enter / Space / A selects, Esc / B goes back.
##
## Each audio slider sets the volume of the bus of its name, from
## default_bus_layout.tres: Master, Music (the menu track) and Sound effects.

const ORANGE := Color(1.0, 0.58, 0.12)
const TAB_IDLE := Color(0.45, 0.14, 0.55)
const TAB_IDLE_BORDER := Color(0.2, 0.05, 0.25)
const CREAM := Color(1.0, 0.92, 0.78)
const DIM := Color(0.72, 0.66, 0.8)
const UI_SFX := preload("res://ui_sfx.gd")

## Where Return goes; empty means "close me" (the pause menu's overlay).
@export_file("*.tscn") var back_scene_path: String = "res://main_menu.tscn"

## Action, gamepad, keyboard. Edit this table if a binding ever changes.
const BINDINGS := [
	["Move", "Left stick", "W A S D"],
	["Camera", "Right stick", "Arrow keys"],
	["Jump", "A", "Space"],
	["Double jump", "A again in the air", "Space again in the air"],
	["Attack", "X", "X"],
	["Menu: move", "D-pad or Left stick", "Arrow keys"],
	["Menu: select", "A", "Enter or Space"],
	["Menu: back", "B", "Esc"],
	["Pause (in a level)", "Start", "Esc"],
	["Fullscreen", "-", "F11"],
]

## One row per bus, in the order the audio page shows them. A slider starts
## where its bus sits, so a change survives until the game closes.
const BUSES: Array[String] = ["Master", "Music", "Sound effects"]

var _busy := false
var _tab_group := ButtonGroup.new()
var _sfx: AudioStreamPlayer

@onready var _layout_tab: Button = %LayoutTab
@onready var _audio_tab: Button = %AudioTab
@onready var _layout_page: VBoxContainer = %LayoutPage
@onready var _audio_page: VBoxContainer = %AudioPage
@onready var _return_button: Button = %ReturnButton
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	_style_ui()
	_build_layout_page()
	_build_audio_page()

	_layout_tab.pressed.connect(_show_tab.bind(0))
	_audio_tab.pressed.connect(_show_tab.bind(1))
	# Browsing the tabs with the pad switches them, so you always look at the tab
	# that has focus.
	_layout_tab.focus_entered.connect(_show_tab.bind(0))
	_audio_tab.focus_entered.connect(_show_tab.bind(1))
	_sfx = UI_SFX.make_player()
	add_child(_sfx)
	_return_button.pressed.connect(_back_to_menu)

	_show_tab(0)
	_layout_tab.grab_focus()

	# Fade in from black, continuing the fade the main menu does on the way out.
	# The scene itself starts with a clear Fade: if this script ever fails to
	# load, the screen is plain but readable instead of solid black.
	_fade.modulate.a = 1.0
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.5)


# -------------------------------------------------------------------- input --

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):  # Esc / gamepad B
		get_viewport().set_input_as_handled()
		_back_to_menu()


func _toggle_fullscreen() -> void:
	var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if is_fs else DisplayServer.WINDOW_MODE_FULLSCREEN)


# --------------------------------------------------------------------- tabs --

func _show_tab(index: int) -> void:
	_layout_page.visible = index == 0
	_audio_page.visible = index == 1
	_layout_tab.button_pressed = index == 0
	_audio_tab.button_pressed = index == 1


func _back_to_menu() -> void:
	if _busy:
		return
	_busy = true
	# Return, Esc and gamepad B all leave through here, so each clicks once
	# and the click starts before the fade, so it is heard on the way out.
	_sfx.play()
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.35)
	await tw.finished
	if back_scene_path.is_empty():
		queue_free()  # the pause menu's overlay: closing it is the way back
		return
	get_tree().change_scene_to_file(back_scene_path)


# ---------------------------------------------------------------- building --

func _build_layout_page() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 56)
	grid.add_theme_constant_override("v_separation", 12)
	_layout_page.add_child(grid)

	for heading in ["Action", "Gamepad", "Keyboard"]:
		grid.add_child(_cell(heading, ORANGE, 30))

	for row in BINDINGS:
		grid.add_child(_cell(str(row[0]), CREAM, 32))
		grid.add_child(_cell(str(row[1]), DIM, 30))
		grid.add_child(_cell(str(row[2]), DIM, 30))

	var note := _cell(
		"Bindings are defined in input_actions.gd - edit that file to change or add keys.", DIM, 26)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout_page.add_child(note)


func _build_audio_page() -> void:
	for bus in BUSES:
		_add_volume_row(bus)


func _add_volume_row(bus: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)

	var name_label := _cell(bus, CREAM, 32)
	name_label.custom_minimum_size = Vector2(260, 0)
	row.add_child(name_label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = _bus_percent(bus)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 44)
	slider.focus_mode = Control.FOCUS_ALL  # reachable with the pad
	row.add_child(slider)

	var readout := _cell("%d%%" % int(slider.value), ORANGE, 32)
	readout.custom_minimum_size = Vector2(110, 0)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)

	slider.value_changed.connect(_on_volume_changed.bind(readout, bus))
	_audio_page.add_child(row)


func _on_volume_changed(value: float, readout: Label, bus: String) -> void:
	readout.text = "%d%%" % int(value)
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return  # no bus of that name: the slider moves, nothing is routed through it
	if value <= 0.0:
		AudioServer.set_bus_mute(index, true)
		return
	AudioServer.set_bus_mute(index, false)
	AudioServer.set_bus_volume_db(index, linear_to_db(value / 100.0))


## Where `bus` sits now, as the 0-100% a slider shows.
func _bus_percent(bus: String) -> float:
	var index := AudioServer.get_bus_index(bus)
	if index < 0 or AudioServer.is_bus_mute(index):
		return 0.0
	return snappedf(db_to_linear(AudioServer.get_bus_volume_db(index)) * 100.0, 1.0)


func _cell(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# ---------------------------------------------------------------- styling ---

func _style_ui() -> void:
	_layout_tab.button_group = _tab_group
	_audio_tab.button_group = _tab_group

	for tab in [_layout_tab, _audio_tab]:
		_style_button(tab, Vector2(320, 64), 30)
		tab.mouse_entered.connect(tab.grab_focus)

	_style_button(_return_button, Vector2(460, 68), 32)
	_return_button.mouse_entered.connect(_return_button.grab_focus)


func _style_button(btn: Button, min_size: Vector2, font_size: int) -> void:
	btn.custom_minimum_size = min_size
	btn.pivot_offset = min_size / 2.0
	btn.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		btn.add_theme_color_override(c, Color.WHITE)

	btn.add_theme_stylebox_override("normal", _box(TAB_IDLE, TAB_IDLE_BORDER))
	btn.add_theme_stylebox_override("hover", _box(ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("pressed", _box(ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, Color.WHITE, false))

	btn.focus_entered.connect(_pop.bind(btn, 1.06))
	btn.focus_exited.connect(_pop.bind(btn, 1.0))


func _pop(btn: Button, scale_to: float) -> void:
	create_tween().tween_property(btn, "scale", Vector2.ONE * scale_to, 0.12)


func _box(bg: Color, border: Color, fill: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.draw_center = fill
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(4)
	sb.border_color = border
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
