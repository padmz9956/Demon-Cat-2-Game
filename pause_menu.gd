class_name PauseMenu
extends CanvasLayer
## Demon Cat 3D - the pause menu.
##
## Esc (keyboard) or Start (gamepad) pauses the level and shows this menu;
## Esc, Start or Resume goes back to play. Options opens the very same
## options screen the main menu uses, with its Return coming back here, and
## Exit to Main Menu leaves the level (and unpauses first).
##
## process_mode is ALWAYS, so the buttons and the toggle still work while
## the tree is paused, and the layer is 2, so it draws above the tutorial.
## game.gd adds it before the tutorial layer: while the tutorial is still
## up, Esc dismisses that (ui_cancel) instead, and Start pauses here.
##
## Files: pause_menu.gd, game.gd, options_menu.gd.

const OPTIONS_SCENE := preload("res://options_menu.tscn")
const MAIN_MENU := "res://main_menu.tscn"

const ORANGE := Color(1.0, 0.58, 0.12)
const TAB_IDLE := Color(0.45, 0.14, 0.55)
const TAB_IDLE_BORDER := Color(0.2, 0.05, 0.25)
const CREAM := Color(1.0, 0.92, 0.78)

var _root: Control
var _buttons: VBoxContainer
var _resume: Button
var _options: Button
var _exit: Button
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 2
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _busy or not event.is_action_pressed("pause"):
		return
	get_viewport().set_input_as_handled()
	if _root.visible:
		_close()
	else:
		_open()


func _open() -> void:
	get_tree().paused = true
	_root.visible = true
	_resume.grab_focus()


func _close() -> void:
	get_tree().paused = false
	_root.visible = false


# ------------------------------------------------------------------ buttons --

func _on_resume() -> void:
	_close()


func _on_options() -> void:
	if _busy:
		return
	_busy = true
	var options := OPTIONS_SCENE.instantiate()
	options.back_scene_path = ""  # return to this menu, not the main menu
	options.tree_exited.connect(_on_options_closed)
	add_child(options)
	_root.visible = false


func _on_options_closed() -> void:
	_busy = false
	_root.visible = true
	_resume.grab_focus()


func _on_exit() -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)


# --------------------------------------------------------------------- UI ----

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.1, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 30)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", ORANGE)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.04, 0.0))
	title.add_theme_constant_override("outline_size", 24)
	column.add_child(title)

	_buttons = VBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 18)
	column.add_child(_buttons)

	_resume = _add_button("Resume")
	_options = _add_button("Options")
	_exit = _add_button("Exit to Main Menu")

	_resume.pressed.connect(_on_resume)
	_options.pressed.connect(_on_options)
	_exit.pressed.connect(_on_exit)


func _add_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(420, 68)
	btn.add_theme_font_size_override("font_size", 34)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		btn.add_theme_color_override(c, CREAM)
	btn.add_theme_stylebox_override("normal", _box(TAB_IDLE, TAB_IDLE_BORDER))
	btn.add_theme_stylebox_override("hover", _box(ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("pressed", _box(ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, Color.WHITE, false))
	btn.mouse_entered.connect(btn.grab_focus)
	_buttons.add_child(btn)
	return btn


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
