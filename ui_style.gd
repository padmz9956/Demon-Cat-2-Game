extends RefCounted
## Demon Cat 3D - the shared look of the menus
##
## One palette and one button style for the main menu, Options and the pause
## menu, so the three screens cannot drift apart: purple at rest, orange under
## the focus or the cursor. Each menu still lays out its own buttons.

const ORANGE := Color(1.0, 0.58, 0.12)
const DARK_ORANGE := Color(0.78, 0.33, 0.05)
const TAB_IDLE := Color(0.45, 0.14, 0.55)
const TAB_IDLE_BORDER := Color(0.2, 0.05, 0.25)

const RADIUS := 26
const BORDER := 5
const FOCUS_SCALE := 1.06


## Style a menu button of `min_size`. Keyboard/pad focus and the mouse share
## one highlight: the fill turns orange and the button grows a little.
static func style_button(btn: Button, min_size: Vector2, font_size: int) -> void:
	btn.custom_minimum_size = min_size
	btn.pivot_offset = min_size / 2.0
	btn.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		btn.add_theme_color_override(c, Color.WHITE)

	btn.add_theme_stylebox_override("normal", box(TAB_IDLE, TAB_IDLE_BORDER))
	btn.add_theme_stylebox_override("hover", box(ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("pressed", box(DARK_ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, Color.WHITE, false))

	btn.mouse_entered.connect(btn.grab_focus)
	btn.focus_entered.connect(_on_focus.bind(btn, true))
	btn.focus_exited.connect(_on_focus.bind(btn, false))


## A focused button also swaps its resting fill, so it stays orange when the
## mouse is elsewhere.
static func _on_focus(btn: Button, focused: bool) -> void:
	btn.add_theme_stylebox_override(
		"normal", box(ORANGE, Color.WHITE) if focused else box(TAB_IDLE, TAB_IDLE_BORDER))
	btn.create_tween().tween_property(
		btn, "scale", Vector2.ONE * (FOCUS_SCALE if focused else 1.0), 0.12)


## A round menu box. `fill` off gives the bare outline the focus state uses.
static func box(bg: Color, border: Color, fill: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.draw_center = fill
	sb.set_corner_radius_all(RADIUS)
	sb.set_border_width_all(BORDER)
	sb.border_color = border
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if fill:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 4)
	return sb


## F11 on the menus: windowed to fullscreen and back.
static func toggle_fullscreen() -> void:
	var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if is_fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
