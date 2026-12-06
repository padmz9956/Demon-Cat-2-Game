class_name PauseMenu
extends CanvasLayer
## Demon Cat 3D - the pause menu.
##
## Start (gamepad) or Esc (keyboard) pauses the level and shows this menu;
## Esc, Start or Resume goes back to play. Options opens the very same screen
## the main menu uses and its Return comes back here; Exit to Main Menu
## unpauses and leaves the level.
##
## ALWAYS, so the buttons work on a paused tree, and layer 2, so it draws
## above the tutorial. game.gd adds it before the tutorial layer, so while
## the tutorial is up Esc dismisses that and only Start pauses.
##
## Files: pause_menu.gd, game.gd, options_menu.gd, ui_style.gd, ui_sfx.gd.

const OPTIONS_SCENE := preload("res://options_menu.tscn")
const UI_STYLE := preload("res://ui_style.gd")
const UI_SFX := preload("res://ui_sfx.gd")

const MAIN_MENU := "res://main_menu.tscn"
## How long to let the click ring after Exit: its player dies with this node.
const CLICK_TAIL := 0.12

var _root: Control
var _resume: Button
var _sfx: AudioStreamPlayer
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 2
	# ALWAYS with the layer, so the click is heard while the tree is paused.
	_sfx = UI_SFX.make_player()
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx)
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

func _on_options() -> void:
	if _busy:
		return
	_busy = true
	var options := OPTIONS_SCENE.instantiate()
	options.back_scene_path = ""  # come back here, not to the main menu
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
	await get_tree().create_timer(CLICK_TAIL).timeout  # let the click finish
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)


# ----------------------------------------------------------------------- UI --

func _build() -> void:
	# The options screen is added beside _root, not under it, so hiding _root
	# while Options is open leaves the overlay on screen.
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
	title.add_theme_color_override("font_color", UI_STYLE.ORANGE)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.04, 0.0))
	title.add_theme_constant_override("outline_size", 24)
	column.add_child(title)

	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	column.add_child(buttons)

	_resume = _button(buttons, "Resume")
	_resume.pressed.connect(_close)
	_button(buttons, "Options").pressed.connect(_on_options)
	_button(buttons, "Exit to Main Menu").pressed.connect(_on_exit)


## A styled menu button that clicks on every press.
func _button(parent: VBoxContainer, text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	UI_STYLE.style_button(btn, Vector2(420, 68), 34)
	btn.pressed.connect(_sfx.play)
	parent.add_child(btn)
	return btn
