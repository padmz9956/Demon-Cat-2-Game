extends CanvasLayer
## Demon Cat 3D - the game-over screen.
##
## game.gd shows it when the last life is spent: it names the level that beat
## the player and offers the two ways out. Restart plays the room again from its
## first pass; Main Menu hands the player back to the title.
##
## Built here in code, in the same look as pause_menu.gd and the main menu - the
## ui_style.gd buttons, the orange title, the dimmed room behind - so the three
## screens cannot drift apart. It draws on layer 4, above the level's black fade
## (layer 3), and always processes, because game.gd pauses the tree behind it.
##
## game.gd builds it through preload("res://game_over.gd") rather than a class
## name, so the level still parses on a checkout whose class cache is behind.
##
## Files: game_over.gd, game.gd, ui_style.gd, ui_sfx.gd.

signal restart_pressed
signal menu_pressed

const UI_STYLE := preload("res://ui_style.gd")
const UI_SFX := preload("res://ui_sfx.gd")

const CREAM := Color(1.0, 0.92, 0.78)
const CREAM_OUTLINE := Color(0.28, 0.04, 0.14)

## game.gd sets this before adding the screen to the tree.
var level_name := "Living Room"

var _root: Control
var _restart: Button
var _sfx: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 4  # above the level's fade, which is already black
	_sfx = UI_SFX.make_player()
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_sfx)
	_build()
	_restart.grab_focus()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.4)


# ------------------------------------------------------------------ buttons --

func _on_restart() -> void:
	_sfx.play()
	restart_pressed.emit()


func _on_menu() -> void:
	_sfx.play()
	menu_pressed.emit()


# ----------------------------------------------------------------------- UI --

func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Darker than the pause menu: this one is the end of the run.
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.05, 0.03, 0.08, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 20)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)

	var title := Label.new()
	title.name = "Title"
	title.text = "Game Over"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", UI_STYLE.ORANGE)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.04, 0.0))
	title.add_theme_constant_override("outline_size", 24)
	column.add_child(title)

	# The level that beat the player, in the tutorial's lettering.
	var where := Label.new()
	where.name = "Level"
	where.text = level_name
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where.add_theme_font_size_override("font_size", 38)
	where.add_theme_color_override("font_color", CREAM)
	where.add_theme_color_override("font_outline_color", CREAM_OUTLINE)
	where.add_theme_constant_override("outline_size", 14)
	column.add_child(where)

	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(buttons)

	_restart = _button(buttons, "Restart", "Restart")
	_restart.pressed.connect(_on_restart)
	_button(buttons, "Main Menu", "MainMenu").pressed.connect(_on_menu)


## A styled menu button, the same size and font as the pause menu's.
func _button(parent: VBoxContainer, text: String, node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	UI_STYLE.style_button(btn, Vector2(420, 68), 34)
	parent.add_child(btn)
	return btn
