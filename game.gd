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
## The house is played in three passes. Phase 1 teaches the controls and then
## asks for the TV; using it (Y / E) fades to black and reloads this scene as
## phase 2, the same room with two holy mice wandering it. Phase 2 brings the
## tutorial back once the room has faded in, with two lines of its own
## (Tutorial.ATTACK_STEPS): the claw, and a mouse to land it on. Every landed hit
## goes to that mouse, who is knocked away from the cat and squashes before he
## scurries off. Two strikes drop a mouse.
##
## Once both training mice are down the practice is over: the room fades out and
## comes back as phase 3, Level 1. The living room is the same one, but it now
## opens onto the rest of the home - an open doorway into the kitchen, and an
## archway into the entry hall where the front door is. The HUD is up from the
## first step (hud.gd: the life counter and five hearts), and five mice are
## posted through the three rooms. They keep house until the cat comes close,
## then hunt him, so the house is explored room by room rather than met as one
## swarm.
##
## The last heart costs a life: the house fades out and is played again with a
## full set of hearts and five fresh mice. The third life lost ends the run on
## game_over.gd, which offers a restart or the main menu.
##
## `phase`, `lives` and `hud_active` are statics so they survive the reloads the
## TV and a lost life cause; main_menu.gd sets them back for a new run.
##
## Files: game.gd, game.tscn, player.gd, player.tscn, tutorial.gd, hud.gd,
## game_over.gd, mittens.gd, mittens.tscn, enemy_mouse.gd, enemy_mouse.tscn and
## the shared toon kit.

const ToonKit := preload("res://toon_kit.gd")

const HALL_X := 13.0   # half width: the side walls stand at x = +-HALL_X
const HALL_Z := 12.0   # half depth: the end walls stand at z = +-HALL_Z
const WALL_H := 7.0

## The rest of the house, measured off the living room walls it opens through.
## The kitchen is beyond the left wall, through an open doorway; the entry hall
## and its front door are beyond the front wall, through an archway.
const KITCHEN_W := 10.0    # how far the kitchen reaches past x = -HALL_X
const KITCHEN_Z := 7.0     # the kitchen's half depth
const DOOR_W := 3.6        # the open doorway into the kitchen: width, height
const DOOR_H := 5.0
const ENTRY_W := 9.0       # the entry hall's width
const ENTRY_D := 8.0       # how far it reaches past z = HALL_Z
const ARCH_W := 3.6        # the archway's width
const ARCH_SPRING := 2.9   # where its curve starts, so the crown sits at 4.7
const FRONT_DOOR_W := 2.8  # the front door in the entry hall
const FRONT_DOOR_H := 4.8

const WOOD := Color(0.55, 0.33, 0.18)
const TEAL := Color(0.2, 0.55, 0.6)
const GOLD := Color(1.0, 0.78, 0.2)
const TILE := Color(0.86, 0.82, 0.72)     # kitchen flagstones
const STONE := Color(0.74, 0.73, 0.7)     # the counter top
const STEEL := Color(0.62, 0.64, 0.68)    # the sink and its tap
const DOOR_RED := Color(0.42, 0.16, 0.14)  # the front door
## The ceiling both new rooms share with the living room's.
const CEILING := Color(0.94, 0.89, 0.82)

const TV_SPOT := Vector3(0.0, 0.0, -HALL_Z + 2.4)  # floor in front of the TV
const TV_REACH := 3.0                              # how close the cat must stand
const FADE_TIME := 0.6
## How long the second pass waits before its lines come up: past the fade-in.
const TEACH_DELAY := 0.9
## The practice is over: how long the last mouse takes to sink before the fade,
## and how long Level 1's line stays up.
const LEVEL_DELAY := 1.4
const INTRO_TIME := 6.0
## How close the cat must come before a house mouse turns on him.
const AGGRO_RANGE := 6.5
const MOUSE_SCENE := preload("res://enemy_mouse.tscn")
const HUD_SCRIPT := preload("res://hud.gd")
const GAME_OVER_SCRIPT := preload("res://game_over.gd")

## The run: how many lives it starts with, how many hearts a life is worth, and
## how long the HUD's arrival stays on screen.
const START_LIVES := 3
const MAX_HEARTS := 5
## What the game-over screen calls this level.
const LEVEL_NAME := "Level 1 - The House"

## Where the training pair stands, and the patches of floor the five house mice
## are posted in: two in the living room, two in the kitchen, one in the entry.
const LIVING_AREA := Rect2(-11.0, -9.5, 22.0, 20.0)
const KITCHEN_AREA := Rect2(-21.5, -6.0, 7.0, 12.0)
const ENTRY_AREA := Rect2(-3.8, 12.6, 7.6, 6.8)
const TRAINING_SPOTS := [Vector3(4.5, 0.0, -3.0), Vector3(-4.5, 0.0, -1.0)]
const HOUSE_MICE := [
	[Vector3(7.5, 0.0, 6.0), LIVING_AREA],
	[Vector3(-7.5, 0.0, -7.0), LIVING_AREA],
	[Vector3(-16.5, 0.0, -3.0), KITCHEN_AREA],
	[Vector3(-19.5, 0.0, 3.5), KITCHEN_AREA],
	[Vector3(0.0, 0.0, 16.0), ENTRY_AREA],
]
## How long the black sits before the game-over screen fades in over it.
const GAME_OVER_DELAY := 0.35

## 1: controls tutorial and the TV. 2: the training mice. 3: Level 1, the house.
static var phase := 1
## What survives the reload a lost life causes: the lives left, and whether the
## HUD has been introduced yet.
static var lives := START_LIVES
static var hud_active := false

var _kit := ToonKit.new()
var _fade: ColorRect
var _fade_tween: Tween
var _pause: PauseMenu
var _tutorial: Tutorial
var _awaiting_tv := false
var _changing := false
var _dying := false
var _hud_layer: CanvasLayer
var _hud  # hud.gd instance, untyped: it is built once and only drawn into
var _hearts := MAX_HEARTS
var _mice_left := 0      # training mice still standing
var _tutorial_done := false
var _asleep: Array = []  # house mice who have not noticed the cat yet

@onready var _player: Player = $Player
@onready var _env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun


func _ready() -> void:
	MenuMusic.stop()  # the menu track would otherwise loop over the level
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_setup_environment()
	_build_house()
	_fade_in()
	# The mice are not spawned yet in phase 1, so these can listen from the start.
	_player.struck.connect(_on_claw_struck)
	_player.hurt.connect(_on_player_hurt)

	# Added before the tutorial layer, so while the tutorial is still up Esc
	# dismisses that; Start always pauses. It draws on layer 2, above both.
	_pause = PauseMenu.new()
	_pause.name = "PauseMenu"
	add_child(_pause)

	var layer := CanvasLayer.new()
	layer.name = "Hud"
	add_child(layer)
	_hud_layer = layer

	if phase <= 1:
		_tutorial = Tutorial.new()
		_tutorial.name = "Tutorial"
		layer.add_child(_tutorial)
		_tutorial.finished.connect(_ask_for_tv)
		_tutorial.start(_player)
	elif phase == 2:
		_spawn_training_mice()
		_teach_attack()
	else:
		_begin_level()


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
	layer.layer = 3  # over the HUD and the pause menu, so black means black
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
	_tick_tv()
	_tick_asleep_mice()


## Once the room asks for the TV: standing close enough, and pressing interact.
func _tick_tv() -> void:
	if not _awaiting_tv or _changing or _player == null:
		return
	if Input.is_action_just_pressed(&"interact") and _can_use_tv():
		_enter_phase_two()


## The house mice keep house until the cat comes close, and then hunt him for
## good. A mouse marching across the house to a cat he has never seen would make
## the level a siege instead of something to walk through.
func _tick_asleep_mice() -> void:
	if _asleep.is_empty() or _player == null:
		return
	var here := _player.global_position
	for i in range(_asleep.size() - 1, -1, -1):
		var mouse = _asleep[i]
		if not is_instance_valid(mouse):
			_asleep.remove_at(i)
		elif mouse.global_position.distance_to(here) <= AGGRO_RANGE:
			_asleep.remove_at(i)
			mouse.hunt(_player)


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


## One holy mouse, dressed in his own robe and stole and posted in `area`, the
## patch of house he may wander. Untyped on purpose: the level must open even on
## a checkout whose global script-class cache does not know EnemyMouse yet.
func _add_mouse(index: int, spot: Vector3, area: Rect2):
	var mouse = MOUSE_SCENE.instantiate()
	mouse.name = "Mouse%d" % (index + 1)
	mouse.position = spot
	mouse.robe_index = index
	mouse.stole_index = index + 1
	mouse.area = area  # before he joins the tree: _ready() picks his first target
	add_child(mouse)
	return mouse


## The second pass's pair, in the living room, to learn the claw on.
func _spawn_training_mice() -> void:
	_mice_left = 0
	for i in TRAINING_SPOTS.size():
		var mouse = _add_mouse(i, TRAINING_SPOTS[i], LIVING_AREA)
		mouse.defeated.connect(_on_mouse_defeated)
		_mice_left += 1


## Phase two opens on the mice, so the claw lines come back once the room has
## faded in - and not at all if the level is left during the wait.
func _teach_attack() -> void:
	await get_tree().create_timer(TEACH_DELAY).timeout
	if not is_inside_tree() or hud_active:
		return
	_tutorial = Tutorial.new()
	_tutorial.name = "AttackTutorial"
	_hud_layer.add_child(_tutorial)
	_tutorial.finished.connect(_on_attack_tutorial_done)
	_tutorial.start_steps(Tutorial.ATTACK_STEPS, _player)


## The claw reached a mouse: he takes the hit from where the cat is standing.
func _on_claw_struck(target: Node3D) -> void:
	if target.has_method(&"take_hit"):
		target.take_hit(_player.global_position)


# ----------------------------------------------------------- lives and hearts --

## Level 1 proper, and every life spent in it: the HUD up, the hearts full, and
## five mice posted through the house. Only the first arrival explains it.
func _begin_level() -> void:
	var first := not hud_active
	hud_active = true
	_hearts = MAX_HEARTS
	_build_hud()
	_spawn_house_mice()
	if first:
		_introduce_level()


## Five mice, each in his own room (HOUSE_MICE). They keep house until the cat
## comes close, so the house is explored rather than met as one swarm.
func _spawn_house_mice() -> void:
	_asleep.clear()
	for i in HOUSE_MICE.size():
		var spot: Vector3 = HOUSE_MICE[i][0]
		var mouse = _add_mouse(i, spot, HOUSE_MICE[i][1])
		_asleep.append(mouse)


## What is at stake in the house, in the same line the tutorial used.
func _introduce_level() -> void:
	_tutorial = Tutorial.new()
	_tutorial.name = "LevelTutorial"
	_hud_layer.add_child(_tutorial)
	_tutorial.prompt("Five mice are loose in the house. %d lives, %d hearts - a bite costs a heart."
		% [lives, MAX_HEARTS])
	await get_tree().create_timer(INTRO_TIME).timeout
	if is_inside_tree() and _tutorial != null:
		_tutorial.clear_prompt()


func _build_hud() -> void:
	if _hud != null:
		return
	_hud = HUD_SCRIPT.new()
	_hud.name = "Stats"
	_hud_layer.add_child(_hud)
	_hud.set_lives(lives)
	_hud.set_hearts(_hearts)


## A bite got through: one heart greys out, and the last one costs a life.
func _on_player_hurt() -> void:
	if _dying or _changing or not hud_active or _hearts <= 0:
		return
	_hearts -= 1
	if _hud != null:
		_hud.set_hearts(_hearts)
	if _hearts <= 0:
		_lose_life()


## Out of hearts: a life goes, the room fades and is played again from the top
## with a full set. The last life ends the run on the game-over screen.
func _lose_life() -> void:
	if _dying:
		return
	_dying = true
	lives -= 1
	if _hud != null:
		_hud.set_lives(lives)
	await _fade_out()
	if lives <= 0:
		await get_tree().create_timer(GAME_OVER_DELAY).timeout
		if is_inside_tree():
			_show_game_over()
		return
	get_tree().reload_current_scene()


## No lives left: the screen names the level and offers the two ways out, over
## the black. The tree pauses, so the room behind it holds still.
func _show_game_over() -> void:
	var over = GAME_OVER_SCRIPT.new()
	over.name = "GameOver"
	over.level_name = LEVEL_NAME
	over.restart_pressed.connect(_restart_level)
	over.menu_pressed.connect(_to_main_menu)
	add_child(over)
	_pause.set_process_unhandled_input(false)  # Start must not open it over this
	get_tree().paused = true


## Restart: Level 1 is played again from the top, with a full set of lives.
func _restart_level() -> void:
	lives = START_LIVES
	hud_active = false
	phase = 3
	get_tree().paused = false
	get_tree().reload_current_scene()


## Main Menu: the title screen, with the run reset behind it.
func _to_main_menu() -> void:
	lives = START_LIVES
	hud_active = false
	phase = 1
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main_menu.tscn")


## A training mouse fell: once the pair is down and the claw has been taught,
## the practice is over.
func _on_mouse_defeated() -> void:
	_mice_left = maxi(_mice_left - 1, 0)
	_maybe_start_level_one()


func _on_attack_tutorial_done() -> void:
	_tutorial_done = true
	_maybe_start_level_one()


## The attack tutorial is complete - its lines answered and both mice beaten -
## so the room fades out and Level 1 fades in on the rest of the house.
func _maybe_start_level_one() -> void:
	if _changing or _dying or phase != 2 or not _tutorial_done or _mice_left > 0:
		return
	_changing = true
	if _tutorial != null:
		_tutorial.clear_prompt()
	# A beat for the last mouse to finish falling before the black.
	await get_tree().create_timer(LEVEL_DELAY).timeout
	if not is_inside_tree():
		return
	await _fade_out()
	phase = 3
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ the house --

## The living room from the menu, the kitchen it now opens onto, and the entry
## hall with the front door beyond the archway. One function per room, each with
## its own walls, furniture and collision, so a room can change on its own.
func _build_house() -> void:
	var house := Node3D.new()
	house.name = "House"
	add_child(house)
	_build_living_room(house)
	_build_kitchen(house)
	_build_entry(house)


func _build_living_room(house: Node3D) -> void:
	var room := Node3D.new()
	room.name = "LivingRoom"
	house.add_child(room)
	var paint := Color(0.98, 0.84, 0.74)

	# Floor: the menu's wood, with plank seams.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.2, HALL_Z * 2.0), Color(0.7, 0.46, 0.27),
		Vector3(0, -0.1, 0))
	for z in range(-11, 12):
		_kit.add(room, _kit.box(HALL_X * 2.0, 0.01, 0.04), Color(0.5, 0.3, 0.15),
			Vector3(0, 0.005, z))

	# Striped wallpaper at the back; the walls it opens through are plain paint.
	_kit.add(room, _kit.box(HALL_X * 2.0, WALL_H, 0.2), Color(1.0, 0.88, 0.78),
		Vector3(0, WALL_H / 2.0, -HALL_Z))
	for i in range(-13, 14):
		if i % 2 == 0:
			_kit.add(room, _kit.box(0.9, WALL_H, 0.03), Color(0.98, 0.78, 0.7),
				Vector3(i + 0.45, WALL_H / 2.0, -HALL_Z + 0.11))

	# The left wall, open in the middle: the doorway into the kitchen. What is
	# left of it stands either side of the gap, with a header over the top.
	var side_len := HALL_Z - DOOR_W / 2.0           # 10.2, each side of the gap
	var side_mid := (HALL_Z + DOOR_W / 2.0) / 2.0   # and where each one centres
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.2, WALL_H, side_len), paint,
			Vector3(-HALL_X, WALL_H / 2.0, side * side_mid))
	_kit.add(room, _kit.box(0.2, WALL_H - DOOR_H, DOOR_W), paint,
		Vector3(-HALL_X, (WALL_H + DOOR_H) / 2.0, 0))
	# A wood casing round the opening, on the living room side.
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.16, DOOR_H, 0.22), WOOD,
			Vector3(-HALL_X + 0.14, DOOR_H / 2.0, side * (DOOR_W / 2.0 + 0.08)))
	_kit.add(room, _kit.box(0.16, 0.22, DOOR_W + 0.32), WOOD,
		Vector3(-HALL_X + 0.14, DOOR_H + 0.05, 0))

	# The right wall, solid.
	_kit.add(room, _kit.box(0.2, WALL_H, HALL_Z * 2.0), paint,
		Vector3(HALL_X, WALL_H / 2.0, 0))

	# The front wall, arched in the middle: the way to the entry hall. It stands
	# either side of the opening, with a header over the crown of the arch.
	var front_len := HALL_X - ARCH_W / 2.0          # 11.2, each side of the arch
	var front_mid := (HALL_X + ARCH_W / 2.0) / 2.0  # and where each one centres
	var crown := ARCH_SPRING + ARCH_W / 2.0         # 4.7
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(front_len, WALL_H, 0.2), Color(0.95, 0.8, 0.7),
			Vector3(side * front_mid, WALL_H / 2.0, HALL_Z))
	_kit.add(room, _kit.box(ARCH_W, WALL_H - crown + 0.2, 0.2), Color(0.95, 0.8, 0.7),
		Vector3(0, (WALL_H + crown - 0.2) / 2.0, HALL_Z))
	# The arch itself: nine wood blocks standing on the curve, springing from
	# the wall either side of the opening.
	for i in 9:
		var a := PI * (1.0 - float(i) / 8.0)
		_kit.add(room, _kit.box(0.36, 0.72, 0.44), WOOD,
			Vector3(cos(a) * ARCH_W / 2.0, ARCH_SPRING + sin(a) * ARCH_W / 2.0, HALL_Z),
			Vector3(0, 0, rad_to_deg(a)))

	# The ceiling: the camera can look up, and there was nothing over the room.
	# It casts shadows, so the room is properly closed and the sun only lights
	# the outside; the ceiling lamps below make up what the sun used to bring in.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.3, HALL_Z * 2.0), CEILING,
		Vector3(0, WALL_H + 0.15, 0))

	# Baseboards, broken where the room opens through.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.4, 0.1), WOOD, Vector3(0, 0.2, -HALL_Z + 0.15))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(front_len, 0.4, 0.1), WOOD,
			Vector3(side * front_mid, 0.2, HALL_Z - 0.15))
		_kit.add(room, _kit.box(0.1, 0.4, side_len), WOOD,
			Vector3(-HALL_X + 0.15, 0.2, side * side_mid))
	_kit.add(room, _kit.box(0.1, 0.4, HALL_Z * 2.0), WOOD, Vector3(HALL_X - 0.15, 0.2, 0))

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

	# Solid floor and walls, with the doorway and the archway left open...
	_solid(Vector3(HALL_X * 2.0, 0.4, HALL_Z * 2.0), Vector3(0, -0.2, 0))
	_solid(Vector3(HALL_X * 2.0, WALL_H, 0.4), Vector3(0, WALL_H / 2.0, -HALL_Z))
	_solid(Vector3(0.4, WALL_H, HALL_Z * 2.0), Vector3(HALL_X, WALL_H / 2.0, 0))
	for side in [-1.0, 1.0]:
		_solid(Vector3(0.4, WALL_H, side_len), Vector3(-HALL_X, WALL_H / 2.0, side * side_mid))
		_solid(Vector3(front_len, WALL_H, 0.4), Vector3(side * front_mid, WALL_H / 2.0, HALL_Z))
	# ...and the furniture he can bump into.
	_solid(Vector3(3.8, 1.4, 2.0), Vector3(0, 0.7, 1.0))
	_solid(Vector3(2.8, 0.6, 1.6), Vector3(0, 0.3, table_z))
	_solid(Vector3(4.6, 0.95, 1.0), Vector3(0, 0.47, -HALL_Z + 1.05))


## The kitchen, through the doorway in the living room's left wall: a tiled floor,
## a counter run with a sink under a window, a fridge, and a table to stand at.
func _build_kitchen(house: Node3D) -> void:
	var room := Node3D.new()
	room.name = "Kitchen"
	house.add_child(room)
	var paint := Color(0.98, 0.84, 0.74)
	var far_x := -HALL_X - KITCHEN_W           # -23, the kitchen's outer wall
	var mid_x := -HALL_X - KITCHEN_W / 2.0     # -18, the middle of the floor

	# A flagstone floor, and a ceiling of its own.
	_kit.add(room, _kit.box(KITCHEN_W, 0.2, KITCHEN_Z * 2.0), TILE, Vector3(mid_x, -0.1, 0))
	for i in range(1, int(KITCHEN_W)):
		_kit.add(room, _kit.box(0.04, 0.01, KITCHEN_Z * 2.0), TILE.darkened(0.2),
			Vector3(-HALL_X - i, 0.005, 0))
	for i in range(-int(KITCHEN_Z) + 1, int(KITCHEN_Z)):
		_kit.add(room, _kit.box(KITCHEN_W, 0.01, 0.04), TILE.darkened(0.2),
			Vector3(mid_x, 0.005, i))
	_kit.add(room, _kit.box(KITCHEN_W + 0.2, 0.3, KITCHEN_Z * 2.0 + 0.2), CEILING,
		Vector3(mid_x, WALL_H + 0.15, 0))

	# Three walls of its own; the fourth is the living room wall with the doorway.
	_kit.add(room, _kit.box(0.2, WALL_H, KITCHEN_Z * 2.0), paint, Vector3(far_x, WALL_H / 2.0, 0))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(KITCHEN_W, WALL_H, 0.2), paint,
			Vector3(mid_x, WALL_H / 2.0, side * KITCHEN_Z))
	_kit.add(room, _kit.box(0.1, 0.4, KITCHEN_Z * 2.0), WOOD, Vector3(far_x + 0.15, 0.2, 0))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(KITCHEN_W, 0.4, 0.1), WOOD,
			Vector3(mid_x, 0.2, side * (KITCHEN_Z - 0.15)))

	# A window over the sink, so the kitchen has light of its own.
	_kit.add(room, _kit.box(0.14, 3.0, 3.4), WOOD, Vector3(far_x + 0.1, 3.9, 0.0))
	_kit.add(room, _kit.box(0.06, 2.6, 3.0), Color(1.0, 0.97, 0.8),
		Vector3(far_x + 0.16, 3.9, 0.0), Vector3.ZERO, Vector3.ONE, 1.1)
	_kit.add(room, _kit.box(0.08, 0.09, 3.0), WOOD, Vector3(far_x + 0.2, 3.9, 0.0))
	_kit.add(room, _kit.box(0.08, 2.6, 0.09), WOOD, Vector3(far_x + 0.2, 3.9, 0.0))
	_kit.add(room, _kit.box(0.34, 0.14, 3.5), WOOD, Vector3(far_x + 0.24, 2.35, 0.0))

	var window_light := OmniLight3D.new()
	window_light.position = Vector3(far_x + 1.2, 4.0, 0.0)
	window_light.light_color = Color(1.0, 0.95, 0.85)
	window_light.light_energy = 1.2
	window_light.omni_range = 9.0
	room.add_child(window_light)

	# The counter run along the outer wall, with the sink and its tap.
	var counter_x := far_x + 0.55
	_kit.add(room, _kit.box(1.1, 0.9, 8.0), Color(0.45, 0.32, 0.24),
		Vector3(counter_x, 0.45, -1.0))
	_kit.add(room, _kit.box(1.22, 0.08, 8.2), STONE, Vector3(counter_x, 0.94, -1.0))
	_kit.add(room, _kit.box(0.9, 0.04, 1.1), STEEL, Vector3(counter_x, 0.98, 1.0))
	_kit.add(room, _kit.cyl(0.05, 0.05, 0.9), STEEL, Vector3(far_x + 0.28, 1.42, 1.0))
	_kit.add(room, _kit.box(0.3, 0.07, 0.07), STEEL, Vector3(far_x + 0.42, 1.87, 1.0))
	# Cupboard doors under it, and a couple of handles.
	for i in 3:
		_kit.add(room, _kit.box(0.06, 0.06, 0.3), GOLD,
			Vector3(counter_x + 0.58, 0.62, -3.0 + i * 2.0))
	# A cupboard on the wall beyond the window.
	_kit.add(room, _kit.box(0.7, 1.0, 2.4), Color(0.45, 0.32, 0.24),
		Vector3(far_x + 0.4, 3.5, -4.0))

	# The fridge at the far end.
	_kit.add(room, _kit.box(1.2, 2.4, 1.1), Color(0.88, 0.9, 0.92),
		Vector3(far_x + 0.7, 1.2, 5.4))
	_kit.add(room, _kit.box(1.24, 0.05, 1.14), Color(0.7, 0.72, 0.75),
		Vector3(far_x + 0.7, 1.65, 5.4))
	_kit.add(room, _kit.box(0.1, 0.7, 0.1), Color(0.6, 0.62, 0.65),
		Vector3(far_x + 1.28, 1.15, 5.0))

	# A small table with two stools, under a pendant.
	var table_pos := Vector3(far_x + 5.0, 0.0, 1.0)
	_kit.add(room, _kit.cyl(1.1, 1.1, 0.08), WOOD, table_pos + Vector3(0, 0.8, 0))
	_kit.add(room, _kit.cyl(0.14, 0.22, 0.78), WOOD.darkened(0.2),
		table_pos + Vector3(0, 0.39, 0))
	_kit.add(room, _kit.cyl(0.44, 0.5, 0.06), WOOD.darkened(0.2),
		table_pos + Vector3(0, 0.03, 0))
	for side in [-1.0, 1.0]:
		var stool := table_pos + Vector3(side * 1.7, 0.0, 0.0)
		_kit.add(room, _kit.cyl(0.32, 0.32, 0.1), TEAL.darkened(0.2), stool + Vector3(0, 0.5, 0))
		_kit.add(room, _kit.cyl(0.07, 0.09, 0.5), WOOD.darkened(0.25), stool + Vector3(0, 0.25, 0))
	_kit.add(room, _kit.cyl(0.04, 0.04, 2.2), Color(0.2, 0.18, 0.2),
		table_pos + Vector3(0, 5.9, 0))
	_kit.add(room, _kit.cyl(0.16, 0.46, 0.42), Color(1.0, 0.9, 0.7),
		table_pos + Vector3(0, 4.7, 0), Vector3.ZERO, Vector3.ONE, 1.6)

	var pendant := OmniLight3D.new()
	pendant.position = table_pos + Vector3(0, 4.3, 0)
	pendant.light_color = Color(1.0, 0.88, 0.68)
	pendant.light_energy = 2.0
	pendant.omni_range = 12.0
	room.add_child(pendant)

	# Solid floor, walls and furniture.
	_solid(Vector3(KITCHEN_W, 0.4, KITCHEN_Z * 2.0), Vector3(mid_x, -0.2, 0))
	_solid(Vector3(0.4, WALL_H, KITCHEN_Z * 2.0), Vector3(far_x, WALL_H / 2.0, 0))
	for side in [-1.0, 1.0]:
		_solid(Vector3(KITCHEN_W, WALL_H, 0.4), Vector3(mid_x, WALL_H / 2.0, side * KITCHEN_Z))
	_solid(Vector3(1.2, 0.95, 8.2), Vector3(counter_x, 0.47, -1.0))
	_solid(Vector3(1.3, 2.4, 1.2), Vector3(far_x + 0.7, 1.2, 5.4))
	_solid(Vector3(2.2, 0.8, 2.2), Vector3(table_pos.x, 0.4, table_pos.z))


## The entry hall beyond the archway: a runner down the middle, coat hooks on one
## wall, and the front door with a transom over it on the other.
func _build_entry(house: Node3D) -> void:
	var room := Node3D.new()
	room.name = "Entry"
	house.add_child(room)
	var paint := Color(0.98, 0.84, 0.74)
	var half := ENTRY_W / 2.0          # 4.5, each side wall
	var far := HALL_Z + ENTRY_D        # 20, the front wall
	var mid := HALL_Z + ENTRY_D / 2.0  # 16, the middle of the hall

	# Wood floor and ceiling, matching the living room.
	_kit.add(room, _kit.box(ENTRY_W, 0.2, ENTRY_D), Color(0.7, 0.46, 0.27),
		Vector3(0, -0.1, mid))
	for z in range(int(HALL_Z) + 1, int(far)):
		_kit.add(room, _kit.box(ENTRY_W, 0.01, 0.04), Color(0.5, 0.3, 0.15),
			Vector3(0, 0.005, z))
	_kit.add(room, _kit.box(ENTRY_W + 0.2, 0.3, ENTRY_D + 0.2), CEILING,
		Vector3(0, WALL_H + 0.15, mid))
	# A runner down the middle.
	_kit.add(room, _kit.box(2.4, 0.03, 5.4), Color(0.55, 0.2, 0.3), Vector3(0, 0.02, 15.4))
	_kit.add(room, _kit.box(1.9, 0.035, 4.9), Color(0.95, 0.78, 0.4), Vector3(0, 0.025, 15.4))

	# Side walls, and the front wall with the door standing in it.
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.2, WALL_H, ENTRY_D), paint,
			Vector3(side * half, WALL_H / 2.0, mid))
	var front_len := half - FRONT_DOOR_W / 2.0           # 3.1, each side of the door
	var front_mid := (half + FRONT_DOOR_W / 2.0) / 2.0   # and where each one centres
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(front_len, WALL_H, 0.2), paint,
			Vector3(side * front_mid, WALL_H / 2.0, far))
	_kit.add(room, _kit.box(FRONT_DOOR_W, WALL_H - FRONT_DOOR_H, 0.2), paint,
		Vector3(0, (WALL_H + FRONT_DOOR_H) / 2.0, far))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.1, 0.4, ENTRY_D), WOOD, Vector3(side * (half - 0.15), 0.2, mid))
		_kit.add(room, _kit.box(front_len, 0.4, 0.1), WOOD,
			Vector3(side * front_mid, 0.2, far - 0.15))

	# The front door: panelled, with a brass knob and knocker, and a transom
	# over it letting the street light in.
	var door_z := far - 0.12
	_kit.add(room, _kit.box(FRONT_DOOR_W, FRONT_DOOR_H, 0.16), DOOR_RED,
		Vector3(0, FRONT_DOOR_H / 2.0, door_z))
	for side in [-1.0, 1.0]:
		for row in 2:
			_kit.add(room, _kit.box(0.9, 1.2, 0.06), DOOR_RED.darkened(0.18),
				Vector3(side * 0.62, 1.1 + row * 1.9, door_z - 0.1))
	_kit.add(room, _kit.sphere(0.1), GOLD, Vector3(1.05, 2.4, door_z - 0.16))
	_kit.add(room, _kit.torus(0.06, 0.12), GOLD, Vector3(-0.75, 3.0, door_z - 0.16),
		Vector3(90, 0, 0))
	_kit.add(room, _kit.box(2.2, 0.7, 0.06), Color(1.0, 0.97, 0.8),
		Vector3(0, 5.4, far - 0.06), Vector3.ZERO, Vector3.ONE, 1.0)
	_kit.add(room, _kit.box(2.4, 0.1, 0.12), WOOD, Vector3(0, 5.02, far - 0.12))
	_kit.add(room, _kit.box(0.08, 0.7, 0.1), WOOD, Vector3(0, 5.4, far - 0.12))
	_kit.add(room, _kit.box(2.2, 0.03, 1.2), Color(0.35, 0.22, 0.18), Vector3(0, 0.02, far - 1.3))

	var street := OmniLight3D.new()
	street.position = Vector3(0, 4.6, far - 0.9)
	street.light_color = Color(0.75, 0.82, 1.0)
	street.light_energy = 0.9
	street.omni_range = 6.0
	room.add_child(street)

	# A little table by the door, with a lamp and a bowl for keys.
	var table_x := -3.4
	var table_z := 14.4
	_kit.add(room, _kit.box(1.0, 0.08, 0.6), WOOD, Vector3(table_x, 0.85, table_z))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.08, 0.8, 0.08), WOOD.darkened(0.2),
			Vector3(table_x + side * 0.4, 0.42, table_z))
	_kit.add(room, _kit.cyl(0.16, 0.2, 0.1), GOLD, Vector3(table_x + 0.25, 0.94, table_z - 0.1))
	_kit.add(room, _kit.cyl(0.03, 0.03, 0.34), STEEL, Vector3(table_x - 0.2, 1.06, table_z + 0.1))
	_kit.add(room, _kit.cyl(0.1, 0.26, 0.36), Color(1.0, 0.9, 0.7),
		Vector3(table_x - 0.2, 1.32, table_z + 0.1), Vector3.ZERO, Vector3.ONE, 1.4)

	# Coat hooks on the other wall, with a coat on one.
	_kit.add(room, _kit.box(0.12, 0.14, 1.8), WOOD, Vector3(half - 0.16, 3.0, 16.0))
	for i in 3:
		_kit.add(room, _kit.cyl(0.03, 0.03, 0.18), GOLD,
			Vector3(half - 0.26, 2.98, 15.4 + i * 0.6), Vector3(0, 0, 90))
	_kit.add(room, _kit.box(0.14, 1.1, 0.6), Color(0.3, 0.36, 0.55),
		Vector3(half - 0.34, 2.32, 16.0))

	# A ceiling light, so the hall is warm under the cool of the transom.
	_kit.add(room, _kit.cyl(0.5, 0.55, 0.18), Color(1.0, 0.95, 0.85),
		Vector3(0, 6.55, 16.0), Vector3.ZERO, Vector3.ONE, 1.2)
	var entry_light := OmniLight3D.new()
	entry_light.position = Vector3(0, 6.2, 16.0)
	entry_light.light_color = Color(1.0, 0.9, 0.75)
	entry_light.light_energy = 1.8
	entry_light.omni_range = 14.0
	room.add_child(entry_light)

	# Solid floor and walls; the front door is shut, so it is solid too.
	_solid(Vector3(ENTRY_W, 0.4, ENTRY_D), Vector3(0, -0.2, mid))
	for side in [-1.0, 1.0]:
		_solid(Vector3(0.4, WALL_H, ENTRY_D), Vector3(side * half, WALL_H / 2.0, mid))
		_solid(Vector3(front_len, WALL_H, 0.4), Vector3(side * front_mid, WALL_H / 2.0, far))
	_solid(Vector3(FRONT_DOOR_W, FRONT_DOOR_H, 0.4), Vector3(0, FRONT_DOOR_H / 2.0, far))
	_solid(Vector3(1.0, 0.9, 0.6), Vector3(table_x, 0.45, table_z))


func _solid(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	add_child(body)
