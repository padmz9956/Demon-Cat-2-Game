extends Node3D
## Demon Cat 3D - main menu
## Builds a cartoony living room from primitive meshes (through the shared
## toon_kit.gd) and fills it with the mice from holy_mouse.tscn; Mittens
## himself comes from mittens.tscn, so there are no art assets.

# Drag your scenes here in the Inspector, or paste their paths.
@export_file("*.tscn") var game_scene_path: String = "res://game.tscn"
@export_file("*.tscn") var options_scene_path: String = "res://options_menu.tscn"

enum State { TITLE, MENU, BUSY }

const ORANGE := Color(1.0, 0.58, 0.12)
const DARK_ORANGE := Color(0.78, 0.33, 0.05)
const HALO_GOLD := Color(1.0, 0.85, 0.3)
const CAT_Y := 0.04

# Glow / bloom knobs (lower = dimmer).
const BLOOM_INTENSITY := 0.55
const GLOW_HALO := 1.4
const GLOW_WINDOW := 1.2
const CAM_Z_TITLE := 6.6
const CAM_Z_MENU := 5.6

const ToonKit := preload("res://toon_kit.gd")
const MITTENS_SCENE := preload("res://mittens.tscn")
const HOLY_MOUSE_SCENE := preload("res://holy_mouse.tscn")
const UI_SFX := preload("res://ui_sfx.gd")

var state: State = State.TITLE
var camera_z: float = CAM_Z_TITLE  # tweened when the menu opens

var _time: float = 0.0
var _cat: Mittens
var _tail_curve: Array[float] = [-0.45, -0.2, 0.05, 0.3, 0.4]
var _kit := ToonKit.new()
var _mice: Array[Node3D] = []
var _toast_tween: Tween
var _sfx: AudioStreamPlayer
var _box_idle: StyleBoxFlat
var _box_active: StyleBoxFlat

@onready var _camera: Camera3D = $Camera3D
@onready var _sun: DirectionalLight3D = $Sun
@onready var _world: Node3D = $World
@onready var _title: Label = %Title
@onready var _press_enter: Label = %PressEnter
@onready var _menu: VBoxContainer = %Menu
@onready var _play_button: Button = %PlayButton
@onready var _options_button: Button = %OptionsButton
@onready var _exit_button: Button = %ExitButton
@onready var _toast: Label = %Toast
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	_setup_environment()
	_build_room()
	_build_cat()
	_build_mice()
	_setup_ui()

	# Fade in from black.
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.8)


# ---------------------------------------------------------------- per-frame --

func _process(delta: float) -> void:
	_time += delta

	# Slow camera sway.
	_camera.position = Vector3(sin(_time * 0.35) * 0.5, 1.9 + sin(_time * 0.5) * 0.08, camera_z)
	_camera.look_at(Vector3(0, 1.3, 0))

	# Cat: tail wag + breathing. `_cat` is typed as Mittens, so the tail
	# segments are read straight off him.
	for i in _cat.tail_segments.size():
		var wave := sin(_time * 2.6 - i * 0.6) * (0.10 + i * 0.04)
		_cat.tail_segments[i].rotation.z = _tail_curve[i] + wave
	_cat.scale.y = 1.0 + sin(_time * 2.0) * 0.015

	# Mice: flyers hover and flap; walkers pace back and forth on two feet.
	for m in _mice:
		var phase: float = m.get_meta("phase")
		var home: Vector3 = m.get_meta("home")
		if m.get_meta("kind") == "flyer":
			m.position = home + Vector3(
				cos(_time * 0.8 + phase) * 0.25,
				sin(_time * 1.7 + phase) * 0.18,
				sin(_time * 0.8 + phase) * 0.25)
			var flap: float = 0.5 + sin(_time * 14.0 + phase) * 0.6
			var wing_l: Node3D = m.get_meta("wing_l")
			var wing_r: Node3D = m.get_meta("wing_r")
			wing_l.rotation.z = -flap
			wing_r.rotation.z = flap
		else:
			var path_len: float = m.get_meta("range")
			var speed: float = m.get_meta("speed")
			var a := _time * speed + phase
			m.position.x = home.x + sin(a) * path_len
			m.position.z = home.z
			# Turn to face the direction of travel.
			var target_yaw := -PI / 2.0 if cos(a) > 0.0 else PI / 2.0
			m.rotation.y = lerp_angle(m.rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))
			# Step cycle: bob, waddle and alternate the feet.
			var w := _time * 9.0 + phase
			m.position.y = home.y + absf(sin(w)) * 0.05
			m.rotation.z = sin(w) * 0.06
			var foot_l: Node3D = m.get_meta("foot_l")
			var foot_r: Node3D = m.get_meta("foot_r")
			var s := sin(w)
			foot_l.position.y = -0.47 + maxf(0.0, s) * 0.06
			foot_r.position.y = -0.47 + maxf(0.0, -s) * 0.06
			foot_l.position.z = -0.08 + s * 0.08
			foot_r.position.z = -0.08 - s * 0.08

	# Title wobble and blinking prompt.
	_title.pivot_offset = _title.size / 2.0
	_title.rotation = sin(_time * 1.4) * 0.03
	var pulse := 1.0 + sin(_time * 2.0) * 0.02
	_title.scale = Vector2(pulse, pulse)
	if state == State.TITLE:
		_press_enter.modulate.a = 0.55 + 0.45 * sin(_time * 4.0)


# -------------------------------------------------------------------- input --

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return

	match state:
		State.TITLE:
			if event.is_action_pressed("ui_accept"):  # Enter, Space, gamepad A
				get_viewport().set_input_as_handled()
				_show_menu()
		State.MENU:
			if event.is_action_pressed("ui_cancel"):  # Esc / gamepad B
				get_viewport().set_input_as_handled()
				_show_title()


func _toggle_fullscreen() -> void:
	var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if is_fs else DisplayServer.WINDOW_MODE_FULLSCREEN)


# ------------------------------------------------------------- state changes --

func _show_menu() -> void:
	state = State.MENU
	_press_enter.hide()
	_menu.modulate.a = 0.0
	_menu.show()
	_play_button.grab_focus()

	var tw := create_tween().set_parallel(true)
	tw.tween_property(_menu, "modulate:a", 1.0, 0.4)
	tw.tween_property(self, "camera_z", CAM_Z_MENU, 0.9).set_trans(Tween.TRANS_SINE)
	_cat_hop()


func _show_title() -> void:
	state = State.TITLE
	_menu.hide()
	_press_enter.show()
	create_tween().tween_property(self, "camera_z", CAM_Z_TITLE, 0.7).set_trans(Tween.TRANS_SINE)


func _cat_hop() -> void:
	var tw := create_tween()
	tw.tween_property(_cat, "position:y", CAT_Y + 0.5, 0.18)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cat, "position:y", CAT_Y, 0.22)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _fade_out() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.6)
	await tw.finished


# ------------------------------------------------------------------ buttons --

func _on_play_pressed() -> void:
	if state != State.MENU:
		return
	if not ResourceLoader.exists(game_scene_path):
		_show_toast("Game scene not found: %s" % game_scene_path)
		return
	state = State.BUSY
	await _fade_out()
	get_tree().change_scene_to_file(game_scene_path)


func _on_options_pressed() -> void:
	if state != State.MENU:
		return
	if ResourceLoader.exists(options_scene_path):
		state = State.BUSY
		await _fade_out()
		get_tree().change_scene_to_file(options_scene_path)
	else:
		_show_toast("Options screen not found: %s" % options_scene_path)


func _on_exit_pressed() -> void:
	if state != State.MENU:
		return
	state = State.BUSY
	await _fade_out()
	get_tree().quit()


func _show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


# ----------------------------------------------------------------------- UI --

func _setup_ui() -> void:
	_menu.hide()

	_box_idle = _button_box(Color(0.45, 0.14, 0.55), Color(0.2, 0.05, 0.25))
	_box_active = _button_box(ORANGE, Color.WHITE)

	for btn in [_play_button, _options_button, _exit_button]:
		_style_button(btn)

	# The click starts before the fade, so it is heard on the way out.
	_sfx = UI_SFX.make_player()
	add_child(_sfx)
	_play_button.pressed.connect(_sfx.play)
	_play_button.pressed.connect(_on_play_pressed)
	_options_button.pressed.connect(_sfx.play)
	_options_button.pressed.connect(_on_options_pressed)
	_exit_button.pressed.connect(_sfx.play)
	_exit_button.pressed.connect(_on_exit_pressed)

	# Browsers can't quit.
	if OS.has_feature("web"):
		_exit_button.hide()


func _style_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(340, 68)
	btn.pivot_offset = btn.custom_minimum_size / 2.0
	btn.add_theme_font_size_override("font_size", 34)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		btn.add_theme_color_override(c, Color.WHITE)

	btn.add_theme_stylebox_override("normal", _box_idle)
	btn.add_theme_stylebox_override("hover", _box_active)
	btn.add_theme_stylebox_override("pressed", _button_box(DARK_ORANGE, Color.WHITE))
	btn.add_theme_stylebox_override("focus", _button_box(Color.TRANSPARENT, Color.WHITE, false))

	btn.focus_entered.connect(_on_button_focus.bind(btn, true))
	btn.focus_exited.connect(_on_button_focus.bind(btn, false))
	btn.mouse_entered.connect(btn.grab_focus)


func _on_button_focus(btn: Button, focused: bool) -> void:
	var target := Vector2.ONE * (1.08 if focused else 1.0)
	create_tween().tween_property(btn, "scale", target, 0.12)
	btn.add_theme_stylebox_override("normal", _box_active if focused else _box_idle)


func _button_box(bg: Color, border: Color, fill: bool = true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.draw_center = fill
	sb.set_corner_radius_all(26)
	sb.set_border_width_all(5)
	sb.border_color = border
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if fill:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 4)
	return sb


# -------------------------------------------------------------- 3D building --

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.08, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.88, 0.8)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true  # makes halos, eyes and the window bloom
	env.glow_intensity = BLOOM_INTENSITY
	$WorldEnvironment.environment = env

	_camera.fov = 55.0
	_sun.rotation_degrees = Vector3(-50, 25, 0)
	_sun.light_energy = 0.9
	_sun.light_color = Color(1.0, 0.95, 0.85)
	_sun.shadow_enabled = true


func _build_room() -> void:
	var room := Node3D.new()
	room.name = "Room"
	_world.add_child(room)

	var wood := Color(0.55, 0.33, 0.18)

	# Floor with plank seams.
	_kit.add(room, _kit.box(30, 0.2, 20), Color(0.72, 0.48, 0.28), Vector3(0, -0.1, 0))
	for z in range(-9, 10):
		_kit.add(room, _kit.box(30, 0.01, 0.04), Color(0.5, 0.3, 0.15), Vector3(0, 0.005, z))

	# Striped wallpaper.
	_kit.add(room, _kit.box(30, 7, 0.2), Color(1.0, 0.88, 0.78), Vector3(0, 3.5, -3.6))
	for i in range(-15, 15):
		if i % 2 == 0:
			_kit.add(room, _kit.box(1, 7, 0.02), Color(0.98, 0.78, 0.7), Vector3(i + 0.5, 3.5, -3.49))
	_kit.add(room, _kit.box(30, 0.35, 0.12), wood, Vector3(0, 0.175, -3.45))

	# Window with a suspiciously holy glow.
	_kit.add(room, _kit.box(2.6, 3.0, 0.12), wood, Vector3(-4.5, 3.4, -3.47))
	_kit.add(room, _kit.box(2.2, 2.6, 0.06), Color(1.0, 0.97, 0.8), Vector3(-4.5, 3.4, -3.4), Vector3.ZERO, Vector3.ONE, GLOW_WINDOW)
	_kit.add(room, _kit.box(2.2, 0.1, 0.08), wood, Vector3(-4.5, 3.4, -3.36))
	_kit.add(room, _kit.box(0.1, 2.6, 0.08), wood, Vector3(-4.5, 3.4, -3.36))
	_kit.add(room, _kit.box(3.0, 0.12, 0.4), wood, Vector3(-4.5, 2.0, -3.3))

	# Couch.
	var teal := Color(0.2, 0.55, 0.6)
	_kit.add(room, _kit.box(3.2, 0.7, 1.4), teal, Vector3(4.8, 0.35, -2.55))
	_kit.add(room, _kit.box(3.2, 1.0, 0.35), teal, Vector3(4.8, 1.2, -3.25))
	_kit.add(room, _kit.box(0.4, 1.0, 1.4), teal.darkened(0.15), Vector3(3.0, 0.5, -2.55))
	_kit.add(room, _kit.box(0.4, 1.0, 1.4), teal.darkened(0.15), Vector3(6.6, 0.5, -2.55))
	_kit.add(room, _kit.box(2.8, 0.25, 1.1), teal.lightened(0.2), Vector3(4.8, 0.82, -2.45))
	_kit.add(room, _kit.box(0.7, 0.7, 0.2), Color(1.0, 0.85, 0.3), Vector3(5.6, 1.3, -2.8), Vector3(0, 0, 20))

	# Framed picture of an angel mouse above the couch.
	_kit.add(room, _kit.box(1.2, 1.5, 0.08), Color(0.8, 0.6, 0.2), Vector3(4.8, 3.6, -3.45))
	_kit.add(room, _kit.box(1.0, 1.3, 0.03), Color(0.6, 0.8, 1.0), Vector3(4.8, 3.6, -3.4))
	_kit.add(room, _kit.sphere(0.25), Color(0.95, 0.95, 0.95), Vector3(4.8, 3.45, -3.38))
	_kit.add(room, _kit.torus(0.14, 0.2), HALO_GOLD, Vector3(4.8, 3.85, -3.38), Vector3(90, 0, 0), Vector3.ONE, GLOW_HALO)

	# Rug (cat's throne).
	_kit.add(room, _kit.cyl(2.8, 2.8, 0.03), Color(0.55, 0.2, 0.3), Vector3(0, 0.015, 0.3))
	_kit.add(room, _kit.cyl(2.2, 2.2, 0.035), Color(0.95, 0.78, 0.4), Vector3(0, 0.0175, 0.3))
	_kit.add(room, _kit.cyl(1.7, 1.7, 0.04), Color(0.55, 0.2, 0.3), Vector3(0, 0.02, 0.3))

	# Food bowl and yarn ball.
	_kit.add(room, _kit.cyl(0.28, 0.22, 0.14), Color(0.85, 0.15, 0.2), Vector3(-2.6, 0.07, 1.8))
	_kit.add(room, _kit.cyl(0.24, 0.24, 0.02), Color(0.45, 0.28, 0.15), Vector3(-2.6, 0.14, 1.8))
	_kit.add(room, _kit.sphere(0.3), Color(0.9, 0.25, 0.4), Vector3(2.8, 0.3, 1.9))

	# Holy light pouring in from the window...
	var holy := OmniLight3D.new()
	holy.position = Vector3(-3.5, 3.2, -1.0)
	holy.light_color = Color(1.0, 0.9, 0.6)
	holy.light_energy = 2.5
	holy.omni_range = 12.0
	room.add_child(holy)

	# ...and a hellish red rim light behind the cat.
	var hell := OmniLight3D.new()
	hell.position = Vector3(0, 1.5, -1.5)
	hell.light_color = Color(1.0, 0.2, 0.2)
	hell.light_energy = 1.2
	hell.omni_range = 5.0
	room.add_child(hell)


func _build_cat() -> void:
	# Mittens lives in his own scene so the cutscene shows the same cat.
	_cat = MITTENS_SCENE.instantiate()
	_cat.position = Vector3(0, CAT_Y, 0.3)
	_cat.rotation_degrees.y = -10.0
	_world.add_child(_cat)


## The mouse scene, dressed in the robe and stole for this index.
func _make_mouse(flying: bool, index: int) -> HolyMouse:
	var m := HOLY_MOUSE_SCENE.instantiate() as HolyMouse
	m.flying = flying
	m.robe = HolyMouse.ROBES[index % HolyMouse.ROBES.size()]
	m.stole = HolyMouse.STOLES[index % HolyMouse.STOLES.size()]
	return m


func _build_mice() -> void:
	# Flyers hover in the air and flap their wings.
	var flyers: Array[Vector3] = [Vector3(-2.7, 3.0, 0.6), Vector3(2.8, 3.1, -0.2)]
	# Walkers pace on the floor. Each Vector3 is (center x, z, half path length).
	var walkers: Array[Vector3] = [
		Vector3(-3.6, 0.9, 1.0), Vector3(3.7, 1.0, 1.0),
		Vector3(-5.0, -1.2, 1.2), Vector3(5.0, -1.0, 0.8),
	]

	var idx := 0
	for pos in flyers:
		var m := _make_mouse(true, idx)
		_world.add_child(m)
		m.position = pos
		m.look_at(Vector3(0, 1.4, 0.3))
		m.scale = Vector3.ONE * HolyMouse.SCALE
		m.set_meta("kind", "flyer")
		m.set_meta("home", pos)
		m.set_meta("phase", idx * 1.3)
		_mice.append(m)
		idx += 1

	for w in walkers:
		var m := _make_mouse(false, idx)
		_world.add_child(m)
		var home := Vector3(w.x, HolyMouse.FOOT * HolyMouse.SCALE, w.y)
		m.position = home
		m.scale = Vector3.ONE * HolyMouse.SCALE
		m.set_meta("kind", "walker")
		m.set_meta("home", home)
		m.set_meta("range", w.z)
		m.set_meta("speed", 0.35 + 0.06 * idx)
		m.set_meta("phase", idx * 1.7)
		_mice.append(m)
		idx += 1
