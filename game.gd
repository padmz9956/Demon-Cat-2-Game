class_name Game
extends Node3D
## Demon Cat 3D - the first playable level.
##
## main_menu.gd loads this scene when Play is pressed. The living room is the
## one the menu shows: the same striped wallpaper, holy window and rug, and
## the same toon kit primitives (still no art assets). For play it is dressed
## with a TV, a couch and a coffee table, and Mittens walks around it.
##
## The player is player.tscn, tutorial.gd teaches the controls and
## pause_menu.gd holds Esc / Start.
##
## The room is played twice. Phase 1 teaches the controls and then asks for the
## TV; using it (Y / E) fades to black and reloads this scene as phase 2, the
## same room with two holy mice wandering it. `phase` is a static so it survives
## that reload, and main_menu.gd sets it back to 1 for a new run.
##
## Files: game.gd, game.tscn, player.gd, player.tscn, tutorial.gd, mittens.gd,
## mittens.tscn, enemy_mouse.gd, enemy_mouse.tscn and the shared toon kit.

const ToonKit := preload("res://toon_kit.gd")

const HALL_X := 13.0   # half width: the side walls stand at x = +-HALL_X
const HALL_Z := 12.0   # half depth: the end walls stand at z = +-HALL_Z
const WALL_H := 7.0

const WOOD := Color(0.55, 0.33, 0.18)
const TEAL := Color(0.2, 0.55, 0.6)
const GOLD := Color(1.0, 0.78, 0.2)

const TV_SPOT := Vector3(0.0, 0.0, -HALL_Z + 2.4)  # floor in front of the TV
const TV_REACH := 3.0                              # how close the cat must stand
const FADE_TIME := 0.6
const MOUSE_SCENE := preload("res://enemy_mouse.tscn")

## 1: controls tutorial and the TV. 2: the same room with the mice in it.
static var phase := 1

var _kit := ToonKit.new()
var _fade: ColorRect
var _fade_tween: Tween
var _tutorial: Tutorial
var _awaiting_tv := false
var _changing := false

@onready var _player: Player = $Player
@onready var _env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun


func _ready() -> void:
	MenuMusic.stop()  # the menu track would otherwise loop over the level
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_setup_environment()
	_build_room()
	_fade_in()

	# Added before the tutorial layer, so while the tutorial is still up Esc
	# dismisses that; Start always pauses. It draws on layer 2, above both.
	var pause := PauseMenu.new()
	pause.name = "PauseMenu"
	add_child(pause)

	var layer := CanvasLayer.new()
	layer.name = "Hud"
	add_child(layer)

	if phase <= 1:
		_tutorial = Tutorial.new()
		_tutorial.name = "Tutorial"
		layer.add_child(_tutorial)
		_tutorial.finished.connect(_ask_for_tv)
		_tutorial.start(_player)
	else:
		_spawn_mice()


# ------------------------------------------------------------- environment --

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.08, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.88, 0.8)
	env.ambient_light_energy = 1.0  # the ceiling now shuts the sun out of the room
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.45  # enough halo to read as light, not enough to eat edges
	_env.environment = env

	_sun.rotation_degrees = Vector3(-50, 25, 0)
	_sun.light_energy = 0.9
	_sun.light_color = Color(1.0, 0.95, 0.85)
	_sun.shadow_enabled = true


func _fade_in() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	add_child(layer)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.modulate.a = 1.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "modulate:a", 0.0, 0.7)


## Fade to black and wait for it, so the scene can be swapped behind it.
func _fade_out() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "modulate:a", 1.0, FADE_TIME)
	await _fade_tween.finished


# -------------------------------------------------------------- the two phases --

## The control lines are over (or were skipped): ask for the TV in the same style.
func _ask_for_tv() -> void:
	_awaiting_tv = true
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree() or _tutorial == null:
		return
	_tutorial.prompt("Interact with the TV to continue: Y button - or the E key")


func _process(_delta: float) -> void:
	if not _awaiting_tv or _changing or _player == null:
		return
	if Input.is_action_just_pressed(&"interact") and _can_use_tv():
		_enter_phase_two()


## Whether the cat is standing close enough to the TV to use it.
func _can_use_tv() -> bool:
	var off := Vector2(_player.global_position.x - TV_SPOT.x, _player.global_position.z - TV_SPOT.z)
	return off.length() <= TV_REACH


## Fade out, then reload the room with the mice in it: the new copy of this
## scene reads `phase` and builds the second pass instead of the tutorial.
func _enter_phase_two() -> void:
	_changing = true
	if _tutorial != null:
		_tutorial.clear_prompt()
	await _fade_out()
	phase = 2
	get_tree().reload_current_scene()


## The two holy mice that wander the room in phase two.
func _spawn_mice() -> void:
	var spots := [Vector3(4.5, 0.0, -3.0), Vector3(-4.5, 0.0, -1.0)]
	for i in spots.size():
		# Untyped on purpose: the level must open even on a checkout whose
		# global script-class cache does not know EnemyMouse yet.
		var mouse = MOUSE_SCENE.instantiate()
		mouse.name = "Mouse%d" % (i + 1)
		mouse.position = spots[i]
		mouse.robe_index = i
		mouse.stole_index = i + 1
		add_child(mouse)


# ------------------------------------------------------------------ the room --

func _build_room() -> void:
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)

	# Floor: the menu's wood, with plank seams.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.2, HALL_Z * 2.0), Color(0.7, 0.46, 0.27),
		Vector3(0, -0.1, 0))
	for z in range(-11, 12):
		_kit.add(room, _kit.box(HALL_X * 2.0, 0.01, 0.04), Color(0.5, 0.3, 0.15),
			Vector3(0, 0.005, z))

	# Striped wallpaper at the back, plain paint on the other walls.
	_kit.add(room, _kit.box(HALL_X * 2.0, WALL_H, 0.2), Color(1.0, 0.88, 0.78),
		Vector3(0, WALL_H / 2.0, -HALL_Z))
	for i in range(-13, 14):
		if i % 2 == 0:
			_kit.add(room, _kit.box(0.9, WALL_H, 0.03), Color(0.98, 0.78, 0.7),
				Vector3(i + 0.45, WALL_H / 2.0, -HALL_Z + 0.11))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.2, WALL_H, HALL_Z * 2.0), Color(0.98, 0.84, 0.74),
			Vector3(side * HALL_X, WALL_H / 2.0, 0))
	_kit.add(room, _kit.box(HALL_X * 2.0, WALL_H, 0.2), Color(0.95, 0.8, 0.7),
		Vector3(0, WALL_H / 2.0, HALL_Z))
	for z in [-HALL_Z + 0.15, HALL_Z - 0.15]:
		_kit.add(room, _kit.box(HALL_X * 2.0, 0.4, 0.1), WOOD, Vector3(0, 0.2, z))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.1, 0.4, HALL_Z * 2.0), WOOD,
			Vector3(side * (HALL_X - 0.15), 0.2, 0))

	# The ceiling: the camera can look up, and there was nothing over the room.
	# It casts shadows, so the room is properly closed and the sun only lights
	# the outside; the ceiling lamps below make up what the sun used to bring in.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.3, HALL_Z * 2.0),
		Color(0.94, 0.89, 0.82), Vector3(0, WALL_H + 0.15, 0))

	# Two soft ceiling lamps stand in for the lost sun. They cast no shadows of
	# their own: they are here to fill the room evenly, not to mark anything.
	for side in [-1.0, 1.0]:
		var fill := OmniLight3D.new()
		fill.position = Vector3(side * 6.0, 5.2, 0.0)
		fill.light_color = Color(1.0, 0.94, 0.86)
		fill.light_energy = 1.8
		fill.omni_range = 20.0
		room.add_child(fill)

	# The holy window from the menu, glowing on the back wall.
	var wx := -8.6
	_kit.add(room, _kit.box(3.0, 3.4, 0.14), WOOD, Vector3(wx, 3.6, -HALL_Z + 0.12))
	# A mild glow: the pane lights the wall without blooming over the frame
	# and muntins in front of it.
	_kit.add(room, _kit.box(2.6, 3.0, 0.06), Color(1.0, 0.97, 0.8),
		Vector3(wx, 3.6, -HALL_Z + 0.2), Vector3.ZERO, Vector3.ONE, 1.1)
	_kit.add(room, _kit.box(2.6, 0.09, 0.08), WOOD, Vector3(wx, 3.6, -HALL_Z + 0.25))
	_kit.add(room, _kit.box(0.09, 3.0, 0.08), WOOD, Vector3(wx, 3.6, -HALL_Z + 0.25))
	_kit.add(room, _kit.box(3.2, 0.16, 0.4), WOOD, Vector3(wx, 1.86, -HALL_Z + 0.28))

	var holy := OmniLight3D.new()
	holy.position = Vector3(wx, 3.2, -HALL_Z + 1.2)
	holy.light_color = Color(1.0, 0.9, 0.6)
	holy.light_energy = 1.5
	holy.omni_range = 10.0
	room.add_child(holy)

	# The TV, on a sideboard against the back wall.
	_kit.add(room, _kit.box(4.6, 0.9, 0.95), WOOD, Vector3(0, 0.45, -HALL_Z + 1.05))
	_kit.add(room, _kit.box(4.2, 0.06, 0.85), WOOD.darkened(0.25), Vector3(0, 0.92, -HALL_Z + 1.05))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.08, 0.9, 0.08), GOLD, Vector3(side * 2.2, 0.45, -HALL_Z + 0.65))
	_kit.add(room, _kit.box(3.5, 2.05, 0.16), Color(0.12, 0.1, 0.14), Vector3(0, 2.0, -HALL_Z + 1.15))
	_kit.add(room, _kit.box(3.15, 1.75, 0.05), Color(0.45, 0.7, 1.0),
		Vector3(0, 2.0, -HALL_Z + 1.24), Vector3.ZERO, Vector3.ONE, 1.4)
	# A cartoon angel mouse on the screen.
	_kit.add(room, _kit.sphere(0.28), Color(0.95, 0.95, 0.95), Vector3(0, 2.1, -HALL_Z + 1.3))
	_kit.add(room, _kit.torus(0.1, 0.15), GOLD, Vector3(0, 2.42, -HALL_Z + 1.3),
		Vector3(90, 0, 0), Vector3.ONE, 1.5)

	var tv_light := OmniLight3D.new()
	tv_light.position = Vector3(0, 1.8, -HALL_Z + 2.4)
	tv_light.light_color = Color(0.45, 0.7, 1.0)
	tv_light.light_energy = 1.4
	tv_light.omni_range = 9.0
	room.add_child(tv_light)

	# The couch, facing the TV.
	_kit.add(room, _kit.box(3.8, 0.7, 1.5), TEAL, Vector3(0, 0.35, 0.9))
	_kit.add(room, _kit.box(3.8, 1.1, 0.4), TEAL, Vector3(0, 1.05, 1.65))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.4, 1.05, 1.5), TEAL.darkened(0.15), Vector3(side * 1.9, 0.52, 0.9))
		_kit.add(room, _kit.box(1.55, 0.24, 1.1), TEAL.lightened(0.2), Vector3(side * 0.82, 0.8, 0.85))
	_kit.add(room, _kit.box(0.62, 0.5, 0.22), Color(1.0, 0.85, 0.3), Vector3(1.15, 1.0, 1.35),
		Vector3(0, 25, 12))

	# The rug, and the coffee table on it.
	_kit.add(room, _kit.cyl(4.2, 4.2, 0.03), Color(0.55, 0.2, 0.3), Vector3(0, 0.015, -4.6))
	_kit.add(room, _kit.cyl(3.5, 3.5, 0.035), Color(0.95, 0.78, 0.4), Vector3(0, 0.018, -4.6))
	_kit.add(room, _kit.cyl(2.7, 2.7, 0.04), Color(0.55, 0.2, 0.3), Vector3(0, 0.02, -4.6))

	var table_z := -5.6
	_kit.add(room, _kit.box(2.8, 0.12, 1.6), WOOD, Vector3(0, 0.54, table_z))
	_kit.add(room, _kit.box(2.3, 0.08, 1.2), WOOD.darkened(0.2), Vector3(0, 0.24, table_z))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_kit.add(room, _kit.cyl(0.06, 0.06, 0.5), WOOD.darkened(0.15),
				Vector3(sx * 1.2, 0.27, table_z + sz * 0.62))
	# A mug and the remote on top.
	_kit.add(room, _kit.cyl(0.09, 0.08, 0.16), Color(0.9, 0.3, 0.3), Vector3(-0.7, 0.68, table_z + 0.25))
	_kit.add(room, _kit.box(0.12, 0.05, 0.28), Color(0.15, 0.15, 0.18), Vector3(0.7, 0.62, table_z - 0.2),
		Vector3(0, 20, 0))

	# A floor lamp by the couch, so the room reads warm.
	var lamp_x := -8.4
	var lamp_z := 1.2
	_kit.add(room, _kit.cyl(0.35, 0.4, 0.08), WOOD.darkened(0.3), Vector3(lamp_x, 0.04, lamp_z))
	_kit.add(room, _kit.cyl(0.05, 0.05, 3.0), Color(0.2, 0.18, 0.2), Vector3(lamp_x, 1.5, lamp_z))
	_kit.add(room, _kit.cyl(0.18, 0.55, 0.6), Color(1.0, 0.9, 0.7), Vector3(lamp_x, 3.0, lamp_z),
		Vector3.ZERO, Vector3.ONE, 1.6)

	var lamp_light := OmniLight3D.new()
	lamp_light.position = Vector3(lamp_x, 2.9, lamp_z)
	lamp_light.light_color = Color(1.0, 0.85, 0.6)
	lamp_light.light_energy = 2.0
	lamp_light.omni_range = 11.0
	room.add_child(lamp_light)

	# Solid floor and walls, so the cat stays in the room...
	_solid(Vector3(HALL_X * 2.0, 0.4, HALL_Z * 2.0), Vector3(0, -0.2, 0))
	_solid(Vector3(HALL_X * 2.0, WALL_H, 0.4), Vector3(0, WALL_H / 2.0, -HALL_Z))
	_solid(Vector3(HALL_X * 2.0, WALL_H, 0.4), Vector3(0, WALL_H / 2.0, HALL_Z))
	_solid(Vector3(0.4, WALL_H, HALL_Z * 2.0), Vector3(-HALL_X, WALL_H / 2.0, 0))
	_solid(Vector3(0.4, WALL_H, HALL_Z * 2.0), Vector3(HALL_X, WALL_H / 2.0, 0))
	# ...and the furniture he can bump into.
	_solid(Vector3(3.8, 1.4, 2.0), Vector3(0, 0.7, 1.0))
	_solid(Vector3(2.8, 0.6, 1.6), Vector3(0, 0.3, table_z))
	_solid(Vector3(4.6, 0.95, 1.0), Vector3(0, 0.47, -HALL_Z + 1.05))


func _solid(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	add_child(body)
