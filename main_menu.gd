extends Node3D
## Demon Cat 3D - main menu
## Builds a cartoony living room, a devilish orange tabby, and a flock of holy
## mice entirely from primitive meshes, so there are no art assets to import.

# Drag your scenes here in the Inspector, or paste their paths.
@export_file("*.tscn") var game_scene_path: String = "res://game.tscn"
@export_file("*.tscn") var options_scene_path: String = "res://options_menu.tscn"

enum State { TITLE, MENU, BUSY }

const ORANGE := Color(1.0, 0.58, 0.12)
const DARK_ORANGE := Color(0.78, 0.33, 0.05)
const CREAM := Color(1.0, 0.92, 0.78)
const HALO_GOLD := Color(1.0, 0.85, 0.3)
const GOLD := Color(1.0, 0.78, 0.2)
const CAT_RIM := Color(1.0, 0.25, 0.15)      # demonic red rim light
const MOUSE_RIM := Color(1.0, 0.92, 0.55)    # holy golden rim light
const OUTLINE_DARK := Color(0.16, 0.04, 0.02)
const MOUSE_LINE := Color(0.35, 0.24, 0.12)
const CAT_Y := 0.04
const MOUSE_SCALE := 1.4
const MOUSE_FOOT := 0.51   # distance from a mouse's origin down to its feet

# Glow / bloom knobs (lower = dimmer).
const BLOOM_INTENSITY := 0.55
const GLOW_HALO := 1.4
const GLOW_WINDOW := 1.2
const GLOW_EYES := 1.1
const GLOW_SPARKLE := 1.5
const CAM_Z_TITLE := 6.6
const CAM_Z_MENU := 5.6

var state: State = State.TITLE
var camera_z: float = CAM_Z_TITLE  # tweened when the menu opens

var _time: float = 0.0
var _cat: Node3D
var _tail_segments: Array[Node3D] = []
var _tail_curve: Array[float] = [-0.45, -0.2, 0.05, 0.3, 0.4]
var _toon_shader: Shader
var _outline_shader: Shader
var _mice: Array[Node3D] = []
var _toast_tween: Tween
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

	_load_shaders()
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

	# Cat: tail wag + breathing.
	for i in _tail_segments.size():
		var wave := sin(_time * 2.6 - i * 0.6) * (0.10 + i * 0.04)
		_tail_segments[i].rotation.z = _tail_curve[i] + wave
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
		_show_toast("Options coming soon... the mice are still negotiating.")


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

	_play_button.pressed.connect(_on_play_pressed)
	_options_button.pressed.connect(_on_options_pressed)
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


# Small helpers so the scene-building code stays readable.
func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	return t


func _mat(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


func _add(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO,
		rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
		glow: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, glow)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _build_room() -> void:
	var room := Node3D.new()
	room.name = "Room"
	_world.add_child(room)

	var wood := Color(0.55, 0.33, 0.18)

	# Floor with plank seams.
	_add(room, _box(30, 0.2, 20), Color(0.72, 0.48, 0.28), Vector3(0, -0.1, 0))
	for z in range(-9, 10):
		_add(room, _box(30, 0.01, 0.04), Color(0.5, 0.3, 0.15), Vector3(0, 0.005, z))

	# Striped wallpaper.
	_add(room, _box(30, 7, 0.2), Color(1.0, 0.88, 0.78), Vector3(0, 3.5, -3.6))
	for i in range(-15, 15):
		if i % 2 == 0:
			_add(room, _box(1, 7, 0.02), Color(0.98, 0.78, 0.7), Vector3(i + 0.5, 3.5, -3.49))
	_add(room, _box(30, 0.35, 0.12), wood, Vector3(0, 0.175, -3.45))

	# Window with a suspiciously holy glow.
	_add(room, _box(2.6, 3.0, 0.12), wood, Vector3(-4.5, 3.4, -3.47))
	_add(room, _box(2.2, 2.6, 0.06), Color(1.0, 0.97, 0.8), Vector3(-4.5, 3.4, -3.4), Vector3.ZERO, Vector3.ONE, GLOW_WINDOW)
	_add(room, _box(2.2, 0.1, 0.08), wood, Vector3(-4.5, 3.4, -3.36))
	_add(room, _box(0.1, 2.6, 0.08), wood, Vector3(-4.5, 3.4, -3.36))
	_add(room, _box(3.0, 0.12, 0.4), wood, Vector3(-4.5, 2.0, -3.3))

	# Couch.
	var teal := Color(0.2, 0.55, 0.6)
	_add(room, _box(3.2, 0.7, 1.4), teal, Vector3(4.8, 0.35, -2.55))
	_add(room, _box(3.2, 1.0, 0.35), teal, Vector3(4.8, 1.2, -3.25))
	_add(room, _box(0.4, 1.0, 1.4), teal.darkened(0.15), Vector3(3.0, 0.5, -2.55))
	_add(room, _box(0.4, 1.0, 1.4), teal.darkened(0.15), Vector3(6.6, 0.5, -2.55))
	_add(room, _box(2.8, 0.25, 1.1), teal.lightened(0.2), Vector3(4.8, 0.82, -2.45))
	_add(room, _box(0.7, 0.7, 0.2), Color(1.0, 0.85, 0.3), Vector3(5.6, 1.3, -2.8), Vector3(0, 0, 20))

	# Framed picture of an angel mouse above the couch.
	_add(room, _box(1.2, 1.5, 0.08), Color(0.8, 0.6, 0.2), Vector3(4.8, 3.6, -3.45))
	_add(room, _box(1.0, 1.3, 0.03), Color(0.6, 0.8, 1.0), Vector3(4.8, 3.6, -3.4))
	_add(room, _sphere(0.25), Color(0.95, 0.95, 0.95), Vector3(4.8, 3.45, -3.38))
	_add(room, _torus(0.14, 0.2), HALO_GOLD, Vector3(4.8, 3.85, -3.38), Vector3(90, 0, 0), Vector3.ONE, GLOW_HALO)

	# Rug (cat's throne).
	_add(room, _cyl(2.8, 2.8, 0.03), Color(0.55, 0.2, 0.3), Vector3(0, 0.015, 0.3))
	_add(room, _cyl(2.2, 2.2, 0.035), Color(0.95, 0.78, 0.4), Vector3(0, 0.0175, 0.3))
	_add(room, _cyl(1.7, 1.7, 0.04), Color(0.55, 0.2, 0.3), Vector3(0, 0.02, 0.3))

	# Food bowl and yarn ball.
	_add(room, _cyl(0.28, 0.22, 0.14), Color(0.85, 0.15, 0.2), Vector3(-2.6, 0.07, 1.8))
	_add(room, _cyl(0.24, 0.24, 0.02), Color(0.45, 0.28, 0.15), Vector3(-2.6, 0.14, 1.8))
	_add(room, _sphere(0.3), Color(0.9, 0.25, 0.4), Vector3(2.8, 0.3, 1.9))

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


func _load_shaders() -> void:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	_toon_shader = load(dir.path_join("toon.gdshader"))
	_outline_shader = load(dir.path_join("outline.gdshader"))


## Builds a toon material (plus outline pass). Options (all optional):
## rim, rim_strength, glow, glow_strength, outline (bool), outline_color,
## outline_width, stripe {axis, freq, width, wobble, ymin, color}.
func _toon_mat(color: Color, o: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _toon_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("rim_color", o.get("rim", CAT_RIM))
	m.set_shader_parameter("rim_strength", o.get("rim_strength", 1.0))
	if o.has("glow"):
		m.set_shader_parameter("glow_color", o["glow"])
		m.set_shader_parameter("glow_strength", o.get("glow_strength", 1.5))

	var st: Dictionary = o.get("stripe", {})
	if not st.is_empty():
		m.set_shader_parameter("stripe_amount", 1.0)
		m.set_shader_parameter("stripe_color", st.get("color", DARK_ORANGE))
		m.set_shader_parameter("stripe_axis", st.get("axis", Vector3(0, 0, 1)))
		m.set_shader_parameter("stripe_freq", st.get("freq", 4.0))
		m.set_shader_parameter("stripe_width", st.get("width", 0.35))
		m.set_shader_parameter("stripe_wobble", st.get("wobble", 0.3))
		m.set_shader_parameter("stripe_y_min", st.get("ymin", -100.0))

	if o.get("outline", true):
		var ol := ShaderMaterial.new()
		ol.shader = _outline_shader
		ol.set_shader_parameter("outline_color", o.get("outline_color", OUTLINE_DARK))
		ol.set_shader_parameter("outline_width", o.get("outline_width", 3.0))
		m.next_pass = ol
	return m


func _add_toon(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO,
		rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
		o: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _toon_mat(color, o)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _build_cat() -> void:
	_cat = Node3D.new()
	_cat.name = "DemonCat"
	_cat.position = Vector3(0, CAT_Y, 0.3)
	_cat.rotation_degrees.y = -10.0
	_world.add_child(_cat)

	var black := Color(0.06, 0.03, 0.03)
	var pink := Color(1.0, 0.6, 0.65)
	var red := Color(0.85, 0.1, 0.1)

	# Option presets.
	var big := {"outline_width": 4.0}
	var mid := {"outline_width": 3.0}
	var small := {"outline_width": 2.0}
	var plain := {"outline": false, "rim_strength": 0.0}

	var body_stripes := {"axis": Vector3(0, 0, 1), "freq": 4.2, "width": 0.38, "wobble": 0.35, "ymin": -0.25}
	var haunch_stripes := {"axis": Vector3(0, 0, 1), "freq": 5.0, "width": 0.36, "wobble": 0.3}
	var leg_rings := {"axis": Vector3(0, 1, 0), "freq": 5.5, "width": 0.28, "wobble": 0.1}
	var head_stripes := {"axis": Vector3(1, 0, 0), "freq": 7.0, "width": 0.22, "wobble": 0.5, "ymin": 0.1}
	var tail_rings := {"axis": Vector3(0, 1, 0), "freq": 4.5, "width": 0.3, "wobble": 0.0}

	# --- Body, chest patch and chest fluff -----------------------------------
	_add_toon(_cat, _sphere(0.6), ORANGE, Vector3(0, 0.7, 0), Vector3.ZERO,
		Vector3(1.0, 1.15, 0.9), {"outline_width": 4.0, "stripe": body_stripes})
	_add_toon(_cat, _sphere(0.45), CREAM, Vector3(0, 0.65, 0.42), Vector3.ZERO,
		Vector3(0.8, 1.0, 0.45), small)
	for k in 3:
		_add_toon(_cat, _cyl(0.0, 0.09, 0.2), CREAM, Vector3((k - 1) * 0.12, 0.97 - (k % 2) * 0.05, 0.5),
			Vector3(180, 0, (k - 1) * 10), Vector3.ONE, small)

	# --- Legs, haunches, paws and toes -----------------------------------------
	for side in [-1, 1]:
		_add_toon(_cat, _sphere(0.35), ORANGE, Vector3(side * 0.5, 0.33, 0.0), Vector3.ZERO,
			Vector3(0.8, 1.0, 1.2), {"outline_width": 3.0, "stripe": haunch_stripes})
		_add_toon(_cat, _sphere(0.16), CREAM, Vector3(side * 0.5, 0.09, 0.38), Vector3.ZERO,
			Vector3(0.8, 0.6, 1.4), small)
		_add_toon(_cat, _capsule(0.13, 0.6), ORANGE, Vector3(side * 0.22, 0.3, 0.5), Vector3.ZERO,
			Vector3.ONE, {"outline_width": 3.0, "stripe": leg_rings})
		_add_toon(_cat, _sphere(0.16), CREAM, Vector3(side * 0.22, 0.1, 0.55), Vector3.ZERO,
			Vector3(1.0, 0.7, 1.2), mid)
		for t in 3:
			_add_toon(_cat, _sphere(0.045), CREAM.darkened(0.05),
				Vector3(side * 0.22 + (t - 1) * 0.075, 0.075, 0.71), Vector3.ZERO, Vector3.ONE,
				{"outline_width": 1.5})

	# --- Head ------------------------------------------------------------------
	_add_toon(_cat, _sphere(0.45), ORANGE, Vector3(0, 1.55, 0.15), Vector3.ZERO,
		Vector3(1.15, 1.0, 1.0), {"outline_width": 4.0, "stripe": head_stripes})

	# Muzzle puffs, chin, nose and a little grin.
	for side in [-1, 1]:
		_add_toon(_cat, _sphere(0.13), CREAM, Vector3(side * 0.09, 1.44, 0.5), Vector3.ZERO,
			Vector3(1.0, 0.85, 0.9), small)
	_add_toon(_cat, _sphere(0.1), CREAM, Vector3(0, 1.31, 0.5), Vector3.ZERO, Vector3.ONE, small)
	_add_toon(_cat, _sphere(0.05), pink, Vector3(0, 1.51, 0.61), Vector3.ZERO,
		Vector3(1.2, 0.8, 0.8), {"outline_width": 1.5})
	_add_toon(_cat, _box(0.02, 0.05, 0.02), black, Vector3(0, 1.47, 0.625), Vector3.ZERO, Vector3.ONE, plain)

	for side in [-1, 1]:
		# Ears: orange outer, pink inner, dark tip.
		_add_toon(_cat, _cyl(0.0, 0.17, 0.38), ORANGE, Vector3(side * 0.33, 2.05, 0.0),
			Vector3(0, 0, -side * 18), Vector3.ONE, mid)
		_add_toon(_cat, _cyl(0.0, 0.1, 0.28), pink, Vector3(side * 0.33, 2.03, 0.07),
			Vector3(0, 0, -side * 18), Vector3.ONE, plain)
		_add_toon(_cat, _cyl(0.0, 0.055, 0.1), DARK_ORANGE.darkened(0.3), Vector3(side * 0.385, 2.2, 0.0),
			Vector3(0, 0, -side * 18), Vector3.ONE, plain)

		# Horns.
		_add_toon(_cat, _cyl(0.0, 0.07, 0.36), red, Vector3(side * 0.14, 2.1, 0.22),
			Vector3(-8, 0, -side * 10), Vector3.ONE, small)

		# Cheek fluff.
		for k in 3:
			_add_toon(_cat, _cyl(0.0, 0.07, 0.16), CREAM,
				Vector3(side * 0.5, 1.5 - k * 0.07, 0.3 + k * 0.04), Vector3(0, 0, -side * (95 + k * 12)),
				Vector3.ONE, {"outline_width": 1.5})

		# Glowing slit-pupil eyes, angry lids, highlights.
		_add_toon(_cat, _sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(side * 0.19, 1.64, 0.56), Vector3.ZERO,
			Vector3(1.0, 1.1, 0.6),
			{"glow": Color(1.0, 0.85, 0.1), "glow_strength": GLOW_EYES, "rim_strength": 0.0, "outline_width": 2.0})
		_add_toon(_cat, _sphere(0.08), black, Vector3(side * 0.19, 1.64, 0.62), Vector3.ZERO,
			Vector3(0.25, 1.0, 0.3), plain)
		_add_toon(_cat, _sphere(0.03), Color.WHITE, Vector3(side * 0.19 - 0.035, 1.68, 0.64), Vector3.ZERO,
			Vector3.ONE, {"outline": false, "rim_strength": 0.0, "glow": Color.WHITE, "glow_strength": GLOW_SPARKLE})
		_add_toon(_cat, _sphere(0.11), ORANGE, Vector3(side * 0.19, 1.71, 0.565), Vector3(0, 0, side * 22),
			Vector3(1.15, 0.55, 0.7), small)

		# Fangs and whiskers.
		_add_toon(_cat, _cyl(0.03, 0.0, 0.11), Color.WHITE, Vector3(side * 0.07, 1.385, 0.62),
			Vector3.ZERO, Vector3.ONE, plain)
		_add_toon(_cat, _box(0.08, 0.02, 0.02), black, Vector3(side * 0.05, 1.435, 0.625),
			Vector3(0, 0, side * 25), Vector3.ONE, plain)
		for i in 3:
			_add_toon(_cat, _box(0.45, 0.012, 0.012), Color.WHITE,
				Vector3(side * 0.45, 1.45 + i * 0.05, 0.5), Vector3(0, 0, side * (i - 1) * 10),
				Vector3.ONE, plain)

	# --- Spiked collar with a gold tag ----------------------------------------
	var collar_c := Vector3(0, 1.22, 0.15)
	_add_toon(_cat, _torus(0.36, 0.44), red.darkened(0.2), collar_c, Vector3.ZERO, Vector3.ONE, small)
	for a in [-50, -25, 0, 25, 50]:
		var ang := deg_to_rad(a)
		var d := Vector3(sin(ang), 0.0, cos(ang))
		var spike := _add_toon(_cat, _cyl(0.0, 0.04, 0.14), GOLD, collar_c + d * 0.42,
			Vector3.ZERO, Vector3.ONE, {"outline_width": 1.5, "rim": MOUSE_RIM})
		spike.basis = Basis(Vector3(d.z, 0.0, -d.x), PI / 2.0)
	_add_toon(_cat, _cyl(0.09, 0.09, 0.025), GOLD, Vector3(0, 1.08, 0.6), Vector3(90, 0, 0),
		Vector3.ONE, {"outline_width": 1.5, "rim": MOUSE_RIM})

	# --- Tail: five chained segments so it wiggles like a wave -----------------
	var root := Node3D.new()
	root.position = Vector3(0.45, 0.25, -0.35)
	_cat.add_child(root)
	var seg_len := 0.3
	var parent_seg: Node3D = root
	for i in 5:
		var seg := Node3D.new()
		seg.position = Vector3(0, seg_len if i > 0 else 0.0, 0)
		parent_seg.add_child(seg)
		var r := 0.105 - i * 0.008
		_add_toon(seg, _capsule(r, seg_len + r * 1.6), ORANGE, Vector3(0, seg_len / 2.0, 0),
			Vector3.ZERO, Vector3.ONE, {"outline_width": 3.0, "stripe": tail_rings})
		_tail_segments.append(seg)
		parent_seg = seg
	# Devil-arrow tip on the last segment.
	_add_toon(parent_seg, _cyl(0.17, 0.17, 0.03), red, Vector3(0, 0.36, 0), Vector3.ZERO, Vector3.ONE, small)
	_add_toon(parent_seg, _cyl(0.0, 0.15, 0.3), red, Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, small)


## flying = big flapping wings; otherwise small folded wings and a walking pose.
func _make_mouse(flying: bool, robe: Color, stole: Color) -> Node3D:
	var m := Node3D.new()
	var fur := Color(1.0, 0.98, 0.95)
	var pink := Color(1.0, 0.65, 0.75)

	var o := {"rim": MOUSE_RIM, "outline_color": MOUSE_LINE, "outline_width": 2.5}
	var o_small := {"rim": MOUSE_RIM, "outline_color": MOUSE_LINE, "outline_width": 1.5}
	var plain := {"rim_strength": 0.0, "outline": false}
	var gold_o := {"rim": MOUSE_RIM, "outline_color": MOUSE_LINE, "outline_width": 1.5}

	# The mouse stands upright and faces -Z so look_at() points its face at things.
	# Its feet are at about y = -0.51 (see MOUSE_FOOT).

	# --- Robe: long tunic with pleats, gold hem, gold collar, rope belt -----------
	var folds := {"axis": Vector3(1, 0, 0), "freq": 6.0, "width": 0.18, "wobble": 0.15,
		"color": robe.darkened(0.1)}
	var robe_o := o.duplicate()
	robe_o["stripe"] = folds
	_add_toon(m, _cyl(0.15, 0.3, 0.55), robe, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3.ONE, robe_o)
	_add_toon(m, _sphere(0.2), robe, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1.1, 0.8, 0.85), o)
	_add_toon(m, _cyl(0.297, 0.31, 0.06), GOLD, Vector3(0, -0.365, 0), Vector3.ZERO, Vector3.ONE, gold_o)
	_add_toon(m, _torus(0.11, 0.17), GOLD, Vector3(0, 0.22, 0), Vector3.ZERO, Vector3.ONE, gold_o)
	_add_toon(m, _torus(0.176, 0.236), GOLD.darkened(0.15), Vector3(0, -0.05, 0), Vector3.ZERO, Vector3.ONE, gold_o)
	_add_toon(m, _capsule(0.018, 0.24), GOLD.darkened(0.15), Vector3(0.07, -0.2, -0.245),
		Vector3(12, 0, 0), Vector3.ONE, gold_o)

	# --- Stole draped over the shoulders (the colored sash) ------------------------
	for side in [-1, 1]:
		_add_toon(m, _box(0.08, 0.45, 0.025), stole, Vector3(side * 0.075, -0.02, -0.195),
			Vector3(15, 0, -side * 8), Vector3.ONE, o_small)

	# --- Head: face, ears, whiskers ---------------------------------------------------
	_add_toon(m, _sphere(0.19), fur, Vector3(0, 0.38, -0.02), Vector3.ZERO, Vector3.ONE, o)
	_add_toon(m, _sphere(0.05), pink, Vector3(0, 0.36, -0.21), Vector3.ZERO, Vector3.ONE, o_small)

	for side in [-1, 1]:
		_add_toon(m, _cyl(0.1, 0.1, 0.03), fur, Vector3(side * 0.14, 0.55, -0.01),
			Vector3(90, 0, 0), Vector3.ONE, o_small)
		_add_toon(m, _cyl(0.065, 0.065, 0.03), pink, Vector3(side * 0.14, 0.55, -0.025),
			Vector3(90, 0, 0), Vector3.ONE, plain)
		_add_toon(m, _sphere(0.03), Color(0.05, 0.05, 0.05), Vector3(side * 0.07, 0.42, -0.185),
			Vector3.ZERO, Vector3.ONE, plain)
		_add_toon(m, _sphere(0.011), Color.WHITE, Vector3(side * 0.07 - 0.01, 0.435, -0.208),
			Vector3.ZERO, Vector3.ONE,
			{"rim_strength": 0.0, "outline": false, "glow": Color.WHITE, "glow_strength": GLOW_SPARKLE})
		_add_toon(m, _sphere(0.03), Color(1.0, 0.7, 0.75), Vector3(side * 0.12, 0.33, -0.15),
			Vector3.ZERO, Vector3(1.0, 0.6, 0.5), plain)
		for j in 2:
			_add_toon(m, _box(0.2, 0.008, 0.008), Color(0.55, 0.45, 0.45),
				Vector3(side * 0.17, 0.34 + j * 0.03, -0.15), Vector3(0, 0, side * (j * 2 - 1) * 12),
				Vector3.ONE, plain)

		# Sleeves leading to paws held together in front, as if praying.
		var shoulder := Vector3(side * 0.19, 0.14, -0.02)
		var hand := Vector3(side * 0.045, 0.05, -0.25)
		var d := hand - shoulder
		var sleeve := _add_toon(m, _cyl(0.085, 0.05, d.length()), robe, shoulder + d * 0.5,
			Vector3.ZERO, Vector3.ONE, o_small)
		sleeve.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
		_add_toon(m, _sphere(0.05), pink, hand, Vector3.ZERO, Vector3.ONE, o_small)

		# Little pink feet peeking out from under the hem (animated when walking).
		var foot := _add_toon(m, _sphere(0.07), pink, Vector3(side * 0.1, -0.47, -0.08),
			Vector3.ZERO, Vector3(1.0, 0.6, 1.5), o_small)
		m.set_meta("foot_l" if side < 0 else "foot_r", foot)

		# Wings hang off a shoulder pivot so they can flap.
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.1, 0.2, 0.15)
		m.add_child(pivot)
		if flying:
			for f in 3:
				_add_toon(pivot, _sphere(0.24 - f * 0.035), Color.WHITE,
					Vector3(side * (0.18 + f * 0.15), f * 0.03, f * 0.06), Vector3.ZERO,
					Vector3(1.0, 0.25, 0.55), o_small)
			m.set_meta("wing_l" if side < 0 else "wing_r", pivot)
		else:
			# Small wings folded up against the back.
			for f in 2:
				_add_toon(pivot, _sphere(0.13 - f * 0.025), Color.WHITE,
					Vector3(side * (0.1 + f * 0.09), 0.0, f * 0.03), Vector3.ZERO,
					Vector3(1.0, 0.3, 0.6), o_small)
			pivot.rotation.z = side * 1.2

	# Curly tail poking out behind the robe.
	_add_toon(m, _capsule(0.02, 0.35), pink, Vector3(0, -0.36, 0.3), Vector3(70, 0, 0), Vector3.ONE, o_small)
	_add_toon(m, _sphere(0.035), pink, Vector3(0, -0.25, 0.45), Vector3.ZERO, Vector3.ONE, o_small)

	# Halo.
	_add_toon(m, _torus(0.11, 0.17), HALO_GOLD, Vector3(0, 0.76, -0.02), Vector3.ZERO, Vector3.ONE,
		{"rim_strength": 0.0, "outline": false, "glow": HALO_GOLD, "glow_strength": GLOW_HALO})
	return m


func _build_mice() -> void:
	var robes: Array[Color] = [Color(1.0, 0.98, 0.95), Color(0.97, 0.93, 0.82), Color(0.82, 0.9, 1.0)]
	var stoles: Array[Color] = [GOLD, Color(0.62, 0.42, 0.88), Color(0.35, 0.65, 0.95), Color(0.9, 0.3, 0.35)]

	# Flyers hover in the air and flap their wings.
	var flyers: Array[Vector3] = [Vector3(-2.7, 3.0, 0.6), Vector3(2.8, 3.1, -0.2)]
	# Walkers pace on the floor. Each Vector3 is (center x, z, half path length).
	var walkers: Array[Vector3] = [
		Vector3(-3.6, 0.9, 1.0), Vector3(3.7, 1.0, 1.0),
		Vector3(-5.0, -1.2, 1.2), Vector3(5.0, -1.0, 0.8),
	]

	var idx := 0
	for pos in flyers:
		var m := _make_mouse(true, robes[idx % robes.size()], stoles[idx % stoles.size()])
		_world.add_child(m)
		m.position = pos
		m.look_at(Vector3(0, 1.4, 0.3))
		m.scale = Vector3.ONE * MOUSE_SCALE
		m.set_meta("kind", "flyer")
		m.set_meta("home", pos)
		m.set_meta("phase", idx * 1.3)
		_mice.append(m)
		idx += 1

	for w in walkers:
		var m := _make_mouse(false, robes[idx % robes.size()], stoles[idx % stoles.size()])
		_world.add_child(m)
		var home := Vector3(w.x, MOUSE_FOOT * MOUSE_SCALE, w.y)
		m.position = home
		m.scale = Vector3.ONE * MOUSE_SCALE
		m.set_meta("kind", "walker")
		m.set_meta("home", home)
		m.set_meta("range", w.z)
		m.set_meta("speed", 0.35 + 0.06 * idx)
		m.set_meta("phase", idx * 1.7)
		_mice.append(m)
		idx += 1
