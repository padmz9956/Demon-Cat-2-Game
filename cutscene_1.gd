extends Node3D
## Demon Cat 3D - opening cutscene.
##
## A cutscene in Godot is just a normal scene where a script drives the camera
## and the actors, so this needs nothing new: it builds a dark living room from
## primitives (same toon + outline shaders as the main menu), drifts a camera
## through four shots, floats the holy mice down to pray, brings the lights up
## on Mittens, slams in the title, then hands over to next_scene_path.
##
## The project's main scene points here, so this plays once when the game
## starts and then hands over to next_scene_path (the main menu).
##
## Files: cutscene_1.gd, cutscene_1.tscn, mittens.gd, mittens.tscn,
## holy_mouse.gd, holy_mouse.tscn and the shared toon kit (toon_kit.gd,
## toon.gdshader, outline.gdshader).
##
## Writing another cutscene
## ------------------------
## Beats live in _run(), read top to bottom:
##   await _say("Line", 2.0)                      subtitle, then a pause
##   _cam_to(pos, look_at, 2.0) + await _wait(2)   camera move
##   create_tween().tween_property(node, ...)     any node animation
## _wait() returns early when the player skips, and every beat starts with
## "if _skip: return", so skipping never hangs the coroutine.

@export_file("*.tscn") var next_scene_path: String = "res://main_menu.tscn"
@export var skip_grace: float = 0.7  ## seconds before a press may skip

const ToonKit := preload("res://toon_kit.gd")
const MITTENS_SCENE := preload("res://mittens.tscn")
const HOLY_MOUSE_SCENE := preload("res://holy_mouse.tscn")

# Camera shots: where the camera is and what it looks at.
const SHOT_A_POS := Vector3(-4.4, 1.5, 3.6)
const SHOT_A_LOOK := Vector3(-4.6, 3.2, -3.9)   # the holy window
const SHOT_B_POS := Vector3(-3.2, 1.15, 2.9)
const SHOT_B_LOOK := Vector3(-1.2, 1.45, -0.7)  # the praying mice
const SHOT_C_POS := Vector3(-0.9, 1.5, 2.3)
const SHOT_C_LOOK := Vector3(1.35, 1.85, 0.6)   # the cat's face
const SHOT_D_POS := Vector3(0.2, 2.1, 5.4)
const SHOT_D_LOOK := Vector3(0.7, 1.3, -0.8)

const START_POS := Vector3(-6.0, 2.0, 5.4)  # a little further back than shot A
const START_LOOK := SHOT_A_LOOK

const CAT_POS := Vector3(1.4, 0.0, 0.6)
const CAT_TURN := -10.0  # the slight turn the main menu gives the cat
const CAT_SUNK := 0.14  # how far the sleeping cat sits into the rug

const MOUSE_START := Vector3(-5.15, 3.55, -3.3)  # at the window pane
const MOUSE_START_STEP := Vector3(0.7, 0.18, 0.0)  # one pane further in per mouse
const MOUSE_SPOTS := [
	Vector3(-2.0, 1.35, -0.9),
	Vector3(-1.25, 1.6, -0.45),
	Vector3(-0.5, 1.3, 0.05),
]

var _time: float = 0.0
var _skip: bool = false
var _look: Vector3 = START_LOOK
var _cat: Mittens
var _mice: Array[HolyMouse] = []
var _key: OmniLight3D
var _hell: OmniLight3D
var _kit := ToonKit.new()

@onready var _camera: Camera3D = $Camera3D
@onready var _subtitles: Label = %Subtitles
@onready var _title: Label = %Title
@onready var _hint: Label = %Hint
@onready var _fade: ColorRect = %Fade


func _ready() -> void:
	# The intro runs before the menu, so go fullscreen here as well.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	# Start on black, with the title and subtitles hidden.
	_fade.modulate.a = 1.0
	_subtitles.modulate.a = 0.0
	_title.modulate.a = 0.0
	_title.scale = Vector2(2.4, 2.4)
	_hint.modulate.a = 0.0

	_setup_environment()
	_build_set()
	_build_cat()
	_build_mice()

	_camera.global_position = START_POS
	_look = START_LOOK

	_run_then_finish()


func _run_then_finish() -> void:
	await _run()
	await _finish()


# ------------------------------------------------------------------ timeline --

func _run() -> void:
	# Beat 1: black screen, one line of scene setting.
	await _wait(0.6)
	if _skip: return
	await _say("Somewhere under the stairs, the house is asleep.", 2.4)
	if _skip: return

	# Beat 2: fade in and drift from the holy window out into the room.
	await _fade_to(0.0, 1.2)
	_show_skip_hint()
	_cam_to(SHOT_A_POS, SHOT_A_LOOK, 3.4)
	await _say("Every night the holy mice come down to pray.", 3.4)
	if _skip: return

	# Beat 3: all three float down at once, each in his own lane, turning
	# to face him on the way.
	_cam_to(SHOT_B_POS, SHOT_B_LOOK, 2.2)
	await _wait(0.4)
	for i in _mice.size():
		var mouse := _mice[i]
		var tw := create_tween().set_parallel(true)
		tw.tween_property(mouse, "position", MOUSE_SPOTS[i], 2.4)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mouse, "rotation:y", _yaw_to_cat(MOUSE_SPOTS[i]), 2.4)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _say("They pray the demon under the rug stays asleep.", 3.0)
	if _skip: return

	# Beat 4: the demon wakes. The lights come up and Mittens sits up.
	_cam_to(SHOT_C_POS, SHOT_C_LOOK, 2.0)
	await _wait(1.2)
	if _skip: return
	# The lights come up while Mittens sits up out of the rug.
	var wake := create_tween().set_parallel(true)
	wake.tween_property(_hell, "light_energy", 2.6, 1.5)
	wake.tween_property(_key, "light_energy", 1.2, 1.5)
	wake.tween_property(_cat, "position:y", CAT_POS.y, 1.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _say("It never does.", 2.2)
	if _skip: return

	# Beat 5: pull back, slam the title in, one last line.
	_cam_to(SHOT_D_POS, SHOT_D_LOOK, 2.2)
	await _slam_title(0.55)
	if _skip: return
	await _say("Waking up is the easy part.", 2.4)
	if _skip: return
	await _wait(0.5)


func _finish() -> void:
	_hint.hide()
	await _fade_to(1.0, 0.15 if _skip else 0.7)
	if ResourceLoader.exists(next_scene_path):
		get_tree().change_scene_to_file(next_scene_path)
	else:
		await _say("Next scene not found: %s" % next_scene_path, 4.0)


# -------------------------------------------------------------------- input --

func _unhandled_input(event: InputEvent) -> void:
	if _skip or _time < skip_grace:
		return

	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.keycode == KEY_F11:
			return  # leave F11 alone mid-cinematic
	elif event is InputEventJoypadButton:
		if not (event as InputEventJoypadButton).pressed:
			return
	elif event is InputEventMouseButton:
		if not (event as InputEventMouseButton).pressed:
			return
	else:
		return

	_skip = true
	get_viewport().set_input_as_handled()


# --------------------------------------------------------------- per-frame --

func _process(delta: float) -> void:
	_time += delta

	if _camera.global_position.distance_to(_look) > 0.05:
		_camera.look_at(_look)

	# The title scales around its own centre.
	_title.pivot_offset = _title.size * 0.5

	# The mice hover and sway while they pray.
	for m in _mice:
		var phase: float = m.get_meta("phase", 0.0)
		m.body.position.y = sin(_time * 1.6 + phase) * 0.07
		m.body.rotation.y = sin(_time * 1.1 + phase) * 0.22

	# The demon breathes.
	if _cat:
		_cat.scale.y = 1.0 + sin(_time * 1.5) * 0.012


# ------------------------------------------------------------------- helpers --

## Waits seconds while staying cancellable: skipping cuts the wait short.
func _wait(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds and not _skip:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


## Shows a subtitle line, holds it, then fades it out.
func _say(text: String, seconds: float) -> void:
	_subtitles.text = text
	var tw := create_tween()
	tw.tween_property(_subtitles, "modulate:a", 1.0, 0.25)
	await _wait(seconds)
	var out := create_tween()
	out.tween_property(_subtitles, "modulate:a", 0.0, 0.4)
	await out.finished


func _fade_to(alpha: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", alpha, seconds)
	await tw.finished


## Starts a camera move; pair it with await _wait() for the same duration.
func _cam_to(pos: Vector3, look: Vector3, seconds: float) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_camera, "position", pos, seconds).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "_look", look, seconds).set_trans(Tween.TRANS_SINE)


## The yaw that turns a mouse (he models facing -Z) toward Mittens.
func _yaw_to_cat(from: Vector3) -> float:
	var d := CAT_POS - from
	return atan2(-d.x, -d.z)


func _slam_title(seconds: float) -> void:
	_title.modulate.a = 1.0
	_title.scale = Vector2(2.4, 2.4)
	var tw := create_tween()
	tw.tween_property(_title, "scale", Vector2.ONE, seconds)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


func _show_skip_hint() -> void:
	var tw := create_tween()
	tw.tween_property(_hint, "modulate:a", 0.75, 0.6)


# -------------------------------------------------------------------- 3D set --

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.012, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.85)
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	$WorldEnvironment.environment = env

	_camera.fov = 46.0
	var moon: DirectionalLight3D = $Moon
	moon.rotation_degrees = Vector3(-55, -30, 0)
	moon.light_color = Color(0.6, 0.7, 1.0)
	moon.light_energy = 0.3
	moon.shadow_enabled = true


func _build_set() -> void:
	var room := Node3D.new()
	room.name = "Set"
	add_child(room)

	# Dark floor and the rug the demon sleeps under.
	_kit.add(room, _kit.box(24, 0.2, 18), Color(0.14, 0.09, 0.06), Vector3(0, -0.1, 0))
	_kit.add(room, _kit.cyl(3.0, 3.0, 0.04), Color(0.26, 0.07, 0.1), Vector3(1.4, 0.02, 0.6))
	_kit.add(room, _kit.cyl(2.4, 2.4, 0.045), Color(0.5, 0.28, 0.1), Vector3(1.4, 0.025, 0.6))

	# Back wall.
	_kit.add(room, _kit.box(24, 8, 0.2), Color(0.08, 0.05, 0.09), Vector3(0, 4, -4))

	# Window: frame, glowing pane, muntins, sill.
	_kit.add(room, _kit.box(3.0, 3.4, 0.14), Color(0.16, 0.1, 0.08), Vector3(-4.6, 3.6, -3.86))
	_kit.add(room, _kit.box(2.5, 2.9, 0.06), Color(0.75, 0.85, 1.0), Vector3(-4.6, 3.6, -3.78), Vector3.ZERO,
		Vector3.ONE, 2.4)
	_kit.add(room, _kit.box(2.5, 0.09, 0.08), Color(0.16, 0.1, 0.08), Vector3(-4.6, 3.6, -3.74))
	_kit.add(room, _kit.box(0.09, 2.9, 0.08), Color(0.16, 0.1, 0.08), Vector3(-4.6, 3.6, -3.74))
	_kit.add(room, _kit.box(3.2, 0.16, 0.4), Color(0.16, 0.1, 0.08), Vector3(-4.6, 1.86, -3.7))

	# Cold light through the window...
	var window_light := OmniLight3D.new()
	window_light.position = Vector3(-4.6, 3.4, -3.0)
	window_light.light_color = Color(0.7, 0.8, 1.0)
	window_light.light_energy = 3.2
	window_light.omni_range = 10.0
	room.add_child(window_light)

	# ...and the hellish backlight behind the cat, dark until it wakes.
	_hell = OmniLight3D.new()
	_hell.position = Vector3(1.4, 1.1, -1.5)
	_hell.light_color = Color(1.0, 0.15, 0.1)
	_hell.light_energy = 0.0
	_hell.omni_range = 7.0
	room.add_child(_hell)

	# A dim warm key from the camera side so the real Mittens reads in the
	# dark; it comes up with the red light when he wakes.
	_key = OmniLight3D.new()
	_key.position = Vector3(0.6, 2.4, 3.4)
	_key.light_color = Color(1.0, 0.86, 0.72)
	_key.light_energy = 0.35
	_key.omni_range = 12.0
	room.add_child(_key)


func _build_cat() -> void:
	# The very same Mittens the player meets in the main menu, sitting on the
	# rug; he starts sunk into it and sits up when the lights come on.
	_cat = MITTENS_SCENE.instantiate()
	_cat.position = CAT_POS - Vector3(0, CAT_SUNK, 0)
	var to_cam := SHOT_C_POS - CAT_POS
	_cat.rotation_degrees.y = rad_to_deg(atan2(to_cam.x, to_cam.z)) + CAT_TURN
	add_child(_cat)


func _build_mice() -> void:
	# The very same praying mice the main menu fills its room with. They wait
	# at the window apart from one another, never stacked, then drift down to
	# their own places and turn to face Mittens on the way.
	for i in MOUSE_SPOTS.size():
		var mouse := HOLY_MOUSE_SCENE.instantiate() as HolyMouse
		mouse.name = "HolyMouse%d" % i
		mouse.robe = HolyMouse.ROBES[i % HolyMouse.ROBES.size()]
		mouse.stole = HolyMouse.STOLES[i % HolyMouse.STOLES.size()]
		mouse.position = MOUSE_START + MOUSE_START_STEP * i
		mouse.set_meta("phase", i * 1.9)
		add_child(mouse)
		_mice.append(mouse)
