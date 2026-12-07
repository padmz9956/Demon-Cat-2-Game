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
## swarm. Downing the last of the five runs a line across the screen, so the
## player is told the house is clear. The level's song plays across all three
## passes and loops for as long as the run lasts (level_music.gd).
##
## The house is drawn on one scale key (HOUSE_SCALE): every wall, door, fixture
## and piece of furniture is the real thing at twice its size. The walls are
## single meshes with their openings cut out of them, so the archway is part of
## the wall it stands in - its reveal as solid as the paint beside it - rather
## than a ring of blocks dropped into a square hole.
##
## The last heart costs a life: the house fades out and is played again with a
## full set of hearts and five fresh mice. The third life lost ends the run on
## game_over.gd, which offers a restart or the main menu.
##
## `phase`, `lives` and `hud_active` are statics so they survive the reloads the
## TV and a lost life cause; main_menu.gd sets them back for a new run.
##
## Files: game.gd, game.tscn, player.gd, player.tscn, tutorial.gd, hud.gd,
## game_over.gd, mittens.gd, mittens.tscn, enemy_mouse.gd, enemy_mouse.tscn,
## level_music.gd and the shared toon kit.

const ToonKit := preload("res://toon_kit.gd")

const HALL_X := 13.0   # half width: the side walls stand at x = +-HALL_X
const HALL_Z := 12.0   # half depth: the end walls stand at z = +-HALL_Z
const WALL_H := 7.0

## The scale key. Every fixture, door and piece of furniture in the house is the
## real thing at twice its size - a 0.9 m counter stands 1.8 m high, a 0.45 m
## seat 0.9 m, a 1.4 m door 2.8 m - and the rooms are measured on the same key,
## so the house reads as one size instead of furniture at one scale inside walls
## at another. Heights are from the floor; to retune the whole house, change this
## and the dimensions drawn from it, not the code.
const HOUSE_SCALE := 2.0
## Wall thickness, mesh and collision alike: a real 0.15 m wall, doubled. The
## doorways and the archway are cut through it, so their reveals are real jambs.
const WALL_T := 0.15 * HOUSE_SCALE

## The rest of the house, measured off the living room walls it opens through.
## The kitchen is beyond the left wall, through an open doorway; the entry hall
## and its front door are beyond the front wall, through an archway.
const KITCHEN_W := 10.0    # how far the kitchen reaches past x = -HALL_X
const KITCHEN_Z := 7.0     # the kitchen's half depth
const DOOR_W := 3.6        # the open doorway into the kitchen: width, height
const DOOR_H := 5.0        # a 1.8 x 2.5 m opening at house scale
const ENTRY_W := 9.0       # the entry hall's width
const ENTRY_D := 8.0       # how far it reaches past z = HALL_Z
const ARCH_W := 3.6        # the archway's width: a 1.8 m opening, doubled
const ARCH_SPRING := 2.9   # where its curve starts, so the crown sits at 4.7
const ARCH_RISE := ARCH_W / 2.0  # the radius of that semicircular head
const FRONT_DOOR_W := 2.8  # the front door in the entry hall
const FRONT_DOOR_H := 4.8  # the leaf; a 0.9 m transom sits over it
## How much taller than the leaf the door's opening runs: the transom bar and
## the glazing over it, so the transom is a real hole in the wall, not a pane
## painted onto it.
const TRANSOM_H := 0.9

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
	# The song belongs to the level, not to the room: the first pass starts it and
	# the later passes pick it up where it left off (level_music.gd, an autoload).
	LevelMusic.ensure_playing()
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
		mouse.defeated.connect(_on_mouse_defeated)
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
	LevelMusic.stop()  # the run is over; a restart brings the song back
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
	LevelMusic.stop()
	lives = START_LIVES
	hud_active = false
	phase = 1
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main_menu.tscn")


## A mouse fell. In the house the last of the five is the news that the level
## is clear; in the practice room the pair going down ends the practice. A
## dying mouse leaves the enemy group before it says so, so the group itself is
## the count and an empty one is the last mouse.
func _on_mouse_defeated() -> void:
	if phase == 3:
		if get_tree().get_nodes_in_group(&"enemy").is_empty():
			_hud.notify("The house is clear - all five mice are down.")
		return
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
	# The inner faces of the four walls: everything is dressed against these.
	var back := -HALL_Z + WALL_T / 2.0     # -11.85
	var front := HALL_Z - WALL_T / 2.0     # 11.85
	var left := -HALL_X + WALL_T / 2.0     # -12.85
	var right := HALL_X - WALL_T / 2.0     # 12.85

	# Floor: the menu's wood, with plank seams.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.2, HALL_Z * 2.0), Color(0.7, 0.46, 0.27),
		Vector3(0, -0.1, 0))
	for z in range(-11, 12):
		_kit.add(room, _kit.box(HALL_X * 2.0, 0.01, 0.04), Color(0.5, 0.3, 0.15),
			Vector3(0, 0.005, z))

	# Striped wallpaper on the back wall; the walls the room opens through are
	# plain paint, so the ways out read first.
	_kit.add(room, _kit.box(HALL_X * 2.0, WALL_H, WALL_T), Color(1.0, 0.88, 0.78),
		Vector3(0, WALL_H / 2.0, -HALL_Z))
	for i in range(-13, 14):
		if i % 2 == 0:
			_kit.add(room, _kit.box(0.9, WALL_H, 0.03), Color(0.98, 0.78, 0.7),
				Vector3(i + 0.45, WALL_H / 2.0, back + 0.02))

	# The right wall, solid.
	_kit.add(room, _kit.box(WALL_T, WALL_H, HALL_Z * 2.0), paint,
		Vector3(HALL_X, WALL_H / 2.0, 0))

	# The left wall, with the doorway into the kitchen cut through it and cased
	# on both faces. The header over it is the wall's own mesh, not a box laid
	# over a hole.
	_opening_wall(room, Vector3(HALL_Z * 2.0, WALL_H, WALL_T),
		Rect2(0.0, 0.0, DOOR_W, DOOR_H), 0.0, paint,
		Vector3(-HALL_X, 0.0, 0.0), 90.0)
	_cased_opening(room, Vector3(-HALL_X, 0.0, 0.0), 90.0, DOOR_W, DOOR_H)

	# The front wall, arched in the middle: the way to the entry hall. Each face
	# of the wall gets a casing that follows the curve, so the arch is trimmed on
	# both sides of the opening.
	_opening_wall(room, Vector3(HALL_X * 2.0, WALL_H, WALL_T),
		Rect2(0.0, 0.0, ARCH_W, ARCH_SPRING), ARCH_RISE, paint,
		Vector3(0.0, 0.0, HALL_Z), 0.0)
	_arch_casing(room, ARCH_RISE, ARCH_SPRING, 0.18, 0.06, WOOD,
		Vector3(0.0, 0.0, front), 180.0)
	_arch_casing(room, ARCH_RISE, ARCH_SPRING, 0.18, 0.06, WOOD,
		Vector3(0.0, 0.0, HALL_Z + WALL_T / 2.0), 0.0)

	# The ceiling: the camera can look up, and there was nothing over the room.
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.3, HALL_Z * 2.0), CEILING,
		Vector3(0, WALL_H + 0.15, 0))

	# Baseboards, broken where the room opens through: a 2 cm board on the scale
	# key, thin enough that a casing stands proud of it where they meet, and
	# stopped clear of the openings so no end face lies in a jamb's plane.
	var front_len := HALL_X - ARCH_W / 2.0 - 0.02    # 2 cm short of the arch
	var front_mid := (ARCH_W / 2.0 + 0.02 + HALL_X) / 2.0
	# The side runs stop at the inner face of the front and back boards; laid
	# through them, the two tops would share a plane and flicker in the corners.
	var side_end := HALL_Z - WALL_T / 2.0 - 0.04     # 11.81, their inner face
	var side_len := side_end - DOOR_W / 2.0 - 0.02        # and 2 cm clear of the casing
	var side_mid := (DOOR_W / 2.0 + 0.02 + side_end) / 2.0
	_kit.add(room, _kit.box(HALL_X * 2.0, 0.4, 0.04), WOOD, Vector3(0, 0.2, back + 0.02))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(front_len, 0.4, 0.04), WOOD,
			Vector3(side * front_mid, 0.2, front - 0.02))
		_kit.add(room, _kit.box(0.04, 0.4, side_len), WOOD,
			Vector3(left + 0.02, 0.2, side * side_mid))
	_kit.add(room, _kit.box(0.04, 0.4, side_end * 2.0), WOOD,
		Vector3(right - 0.02, 0.2, 0))

	# Two soft ceiling lamps stand in for the lost sun. They cast no shadows of
	# their own: they are here to fill the room evenly, not to mark anything.
	for side in [-1.0, 1.0]:
		var fill := OmniLight3D.new()
		fill.position = Vector3(side * 6.0, 5.2, 0.0)
		fill.light_color = Color(1.0, 0.94, 0.86)
		fill.light_energy = 1.8
		fill.omni_range = 20.0
		room.add_child(fill)

	# The holy window from the menu, glowing on the back wall: a 1.5 m window on
	# the scale key, with an architrave round it and a projecting sill.
	# A hand off the stripe centres, so no edge of the window or its casing lands
	# in the same plane as the edge of a stripe behind it.
	var wx := -8.65
	var win_w := 3.0
	var win_h := 3.2
	var win_y := 3.4
	_kit.add(room, _kit.box(win_w, win_h, 0.14), WOOD, Vector3(wx, win_y, back - 0.03))
	# The pane laps the frame's face and the muntins lap the pane: nothing is
	# set flush against what it is fixed to, so nothing flickers.
	_kit.add(room, _kit.box(win_w - 0.4, win_h - 0.4, 0.06), Color(1.0, 0.97, 0.8),
		Vector3(wx, win_y, back + 0.02), Vector3.ZERO, Vector3.ONE, 1.1)
	_kit.add(room, _kit.box(win_w - 0.38, 0.14, 0.08), WOOD, Vector3(wx, win_y, back + 0.07))
	_kit.add(room, _kit.box(0.14, win_h - 0.38, 0.10), WOOD, Vector3(wx, win_y, back + 0.085))
	_kit.add(room, _kit.box(win_w + 0.34, 0.17, 0.07), WOOD,
		Vector3(wx, win_y + win_h / 2.0 + 0.085, back + 0.035))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.17, win_h, 0.07), WOOD,
			Vector3(wx + side * (win_w / 2.0 + 0.085), win_y, back + 0.035))
	_kit.add(room, _kit.box(win_w + 0.5, 0.14, 0.3), WOOD,
		Vector3(wx, win_y - win_h / 2.0 - 0.07, back + 0.15))

	var holy := OmniLight3D.new()
	holy.position = Vector3(wx, 3.2, back + 1.2)
	holy.light_color = Color(1.0, 0.9, 0.6)
	holy.light_energy = 1.5
	holy.omni_range = 10.0
	room.add_child(holy)

	# The TV on its sideboard against the back wall: a 1.75 m screen on a 1.2 m
	# unit, filling the wall between the window and the arch.
	var board_z := back + 0.5    # -11.35, its back against the wall
	_kit.add(room, _kit.box(3.6, 1.15, 1.0), WOOD, Vector3(0, 0.575, board_z))
	_kit.add(room, _kit.box(3.7, 0.07, 1.06), WOOD.darkened(0.2), Vector3(0, 1.185, board_z))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(1.5, 0.85, 0.04), WOOD.darkened(0.12),
			Vector3(side * 0.9, 0.6, board_z + 0.52))
		_kit.add(room, _kit.box(0.06, 0.06, 0.26), GOLD,
			Vector3(side * 0.35, 0.7, board_z + 0.56))
	_kit.add(room, _kit.box(3.35, 1.95, 0.14), Color(0.12, 0.1, 0.14),
		Vector3(0, 2.2, board_z + 0.1))
	_kit.add(room, _kit.box(3.05, 1.7, 0.05), Color(0.45, 0.7, 1.0),
		Vector3(0, 2.2, board_z + 0.19), Vector3.ZERO, Vector3.ONE, 1.4)
	# A cartoon angel mouse on the screen.
	_kit.add(room, _kit.sphere(0.3), Color(0.95, 0.95, 0.95), Vector3(0, 2.3, board_z + 0.24))
	_kit.add(room, _kit.torus(0.1, 0.16), GOLD, Vector3(0, 2.66, board_z + 0.24),
		Vector3(90, 0, 0), Vector3.ONE, 1.5)

	var tv_light := OmniLight3D.new()
	tv_light.position = Vector3(0, 2.0, board_z + 2.2)
	tv_light.light_color = Color(0.45, 0.7, 1.0)
	tv_light.light_energy = 1.4
	tv_light.omni_range = 9.0
	room.add_child(tv_light)

	# The couch, facing the TV: a 2.2 m three-seater on the scale key, 0.9 m to
	# the seat and 1.7 m to the top of the back.
	var couch_z := 1.0
	var couch_front := couch_z - 0.95   # 0.05, the edge nearest the TV
	_kit.add(room, _kit.box(4.4, 0.68, 1.9), TEAL, Vector3(0, 0.34, couch_z))
	for side in [-1.0, 1.0]:
		# The cushions stop short of the arms, and the arms stand on the base
		# instead of running down through it: two boxes sharing a face plane
		# flicker against each other, so no two of these meet flush.
		_kit.add(room, _kit.box(1.65, 0.22, 1.62), TEAL.lightened(0.15),
			Vector3(side * 0.9, 0.79, couch_z - 0.1))
		_kit.add(room, _kit.box(0.45, 0.6, 1.9), TEAL.darkened(0.12),
			Vector3(side * 1.975, 0.98, couch_z))
	_kit.add(room, _kit.box(4.3, 1.02, 0.55), TEAL, Vector3(0, 1.19, couch_z + 0.665))
	_kit.add(room, _kit.box(0.72, 0.7, 0.26), Color(1.0, 0.85, 0.3),
		Vector3(1.25, 1.03, couch_z + 0.3), Vector3(0, 18, 10))

	# The rug in front of the couch, and the coffee table on it: a 1.1 m table on
	# the scale key, one gap off the couch instead of stranded mid-floor.
	var table_z := couch_front - 1.5   # -1.45
	_kit.add(room, _kit.cyl(2.4, 2.4, 0.03), Color(0.55, 0.2, 0.3),
		Vector3(0, 0.015, table_z))
	_kit.add(room, _kit.cyl(2.0, 2.0, 0.035), Color(0.95, 0.78, 0.4),
		Vector3(0, 0.018, table_z))
	_kit.add(room, _kit.cyl(1.6, 1.6, 0.04), Color(0.55, 0.2, 0.3),
		Vector3(0, 0.02, table_z))
	_kit.add(room, _kit.box(2.2, 0.1, 1.2), WOOD, Vector3(0, 0.85, table_z))
	_kit.add(room, _kit.box(1.8, 0.08, 0.9), WOOD.darkened(0.2), Vector3(0, 0.26, table_z))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_kit.add(room, _kit.cyl(0.07, 0.07, 0.8), WOOD.darkened(0.15),
				Vector3(sx * 0.92, 0.42, table_z + sz * 0.45))
	# A mug and the remote on top.
	_kit.add(room, _kit.cyl(0.1, 0.09, 0.2), Color(0.9, 0.3, 0.3),
		Vector3(-0.6, 0.99, table_z + 0.2))
	_kit.add(room, _kit.box(0.14, 0.06, 0.32), Color(0.15, 0.15, 0.18),
		Vector3(0.6, 0.93, table_z - 0.15), Vector3(0, 20, 0))

	# A floor lamp beside the couch, so the corner reads warm.
	var lamp_pos := Vector3(-2.8, 0.0, 1.5)
	_kit.add(room, _kit.cyl(0.24, 0.28, 0.07), WOOD.darkened(0.3),
		lamp_pos + Vector3(0, 0.035, 0))
	_kit.add(room, _kit.cyl(0.035, 0.035, 3.0), Color(0.2, 0.18, 0.2),
		lamp_pos + Vector3(0, 1.55, 0))
	_kit.add(room, _kit.cyl(0.2, 0.6, 0.7), Color(1.0, 0.9, 0.7),
		lamp_pos + Vector3(0, 3.1, 0), Vector3.ZERO, Vector3.ONE, 1.5)

	var lamp_light := OmniLight3D.new()
	lamp_light.position = lamp_pos + Vector3(0, 3.0, 0)
	lamp_light.light_color = Color(1.0, 0.85, 0.6)
	lamp_light.light_energy = 2.0
	lamp_light.omni_range = 11.0
	room.add_child(lamp_light)

	# Solid floor, ceiling and the two solid walls; the walls with ways through
	# them bring their own collision, triangle for triangle.
	_solid(Vector3(HALL_X * 2.0, 0.4, HALL_Z * 2.0), Vector3(0, -0.2, 0))
	_solid(Vector3(HALL_X * 2.0, WALL_H, WALL_T), Vector3(0, WALL_H / 2.0, -HALL_Z))
	_solid(Vector3(WALL_T, WALL_H, HALL_Z * 2.0), Vector3(HALL_X, WALL_H / 2.0, 0))
	_solid(Vector3(HALL_X * 2.0, 0.3, HALL_Z * 2.0), Vector3(0, WALL_H + 0.15, 0))
	# The couch he can climb: seat, back and arms are separate bodies, so he can
	# land on the seat rather than on the back's height everywhere.
	_solid(Vector3(4.4, 0.9, 1.9), Vector3(0, 0.45, couch_z))
	_solid(Vector3(4.3, 1.02, 0.55), Vector3(0, 1.19, couch_z + 0.665))
	for side in [-1.0, 1.0]:
		_solid(Vector3(0.45, 0.62, 1.9), Vector3(side * 1.975, 0.99, couch_z))
	# The table, the sideboard and the screen he can stand on.
	_solid(Vector3(2.2, 0.9, 1.2), Vector3(0, 0.45, table_z))
	_solid(Vector3(3.6, 1.22, 1.0), Vector3(0, 0.61, board_z))
	_solid(Vector3(3.35, 1.95, 0.16), Vector3(0, 2.2, board_z + 0.1))
	_solid_cyl(0.3, 3.4, Vector3(lamp_pos.x, 1.7, lamp_pos.z))


## The kitchen, through the doorway in the living room's left wall: a tiled floor,
## a counter run with a sink under a window, a fridge, and a table to stand at.
func _build_kitchen(house: Node3D) -> void:
	var room := Node3D.new()
	room.name = "Kitchen"
	house.add_child(room)
	var paint := Color(0.98, 0.84, 0.74)
	var far_x := -HALL_X - KITCHEN_W           # -23, the kitchen's outer wall
	var mid_x := -HALL_X - KITCHEN_W / 2.0     # -18, the middle of the floor
	var far_in := far_x + WALL_T / 2.0         # -22.85, the inner face
	var side_in := KITCHEN_Z - WALL_T / 2.0    # 6.85, the inner face of the ends

	# A flagstone floor, and a ceiling of its own.
	_kit.add(room, _kit.box(KITCHEN_W, 0.2, KITCHEN_Z * 2.0), TILE, Vector3(mid_x, -0.1, 0))
	for i in range(1, int(KITCHEN_W)):
		_kit.add(room, _kit.box(0.04, 0.01, KITCHEN_Z * 2.0), TILE.darkened(0.2),
			Vector3(-HALL_X - i, 0.005, 0))
	# The cross lines stop a centimetre inside the floor's own edge: run flush to
	# it, their end faces would lie in the wall's plane at the doorway.
	# The cross lines sit two millimetres lower than the long ones: where they
	# cross, two tops in one plane would shimmer over every fourth flagstone.
	for i in range(-int(KITCHEN_Z) + 1, int(KITCHEN_Z)):
		_kit.add(room, _kit.box(KITCHEN_W - 0.02, 0.008, 0.04), TILE.darkened(0.2),
			Vector3(mid_x, 0.004, i))
	# It stops at the wall's centre line rather than reaching through it: a
	# ceiling that ran past x = -HALL_X would lie in the same two planes as the
	# living room's slab and shimmer against it from below.
	_kit.add(room, _kit.box(KITCHEN_W, 0.3, KITCHEN_Z * 2.0 + 0.3), CEILING,
		Vector3(mid_x, WALL_H + 0.15, 0))

	# Three walls of its own; the fourth is the living room wall with the doorway.
	_kit.add(room, _kit.box(WALL_T, WALL_H, KITCHEN_Z * 2.0), paint,
		Vector3(far_x, WALL_H / 2.0, 0))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(KITCHEN_W, WALL_H, WALL_T), paint,
			Vector3(mid_x, WALL_H / 2.0, side * KITCHEN_Z))
	# As in the living room: the far board stops short of the side boards so no
	# two tops meet in one plane.
	var k_side := side_in - 0.04                      # 6.81, the boards' inner face
	var k_near := -(HALL_X - WALL_T / 2.0)            # -12.85, the living wall's face
	_kit.add(room, _kit.box(0.04, 0.4, k_side * 2.0), WOOD, Vector3(far_in + 0.02, 0.2, 0))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(k_near - (far_in + 0.04), 0.4, 0.04), WOOD,
			Vector3((far_in + 0.04 + k_near) / 2.0, 0.2, side * k_side))

	# A window over the sink, so the kitchen has light of its own: the sill just
	# above the worktop, the head above the wall cupboard.
	var win_y := 3.3
	_kit.add(room, _kit.box(0.14, 2.4, 3.2), WOOD, Vector3(far_in - 0.03, win_y, 0.0))
	_kit.add(room, _kit.box(0.06, 2.1, 2.8), Color(1.0, 0.97, 0.8),
		Vector3(far_in + 0.02, win_y, 0.0), Vector3.ZERO, Vector3.ONE, 1.1)
	_kit.add(room, _kit.box(0.08, 0.14, 2.82), WOOD, Vector3(far_in + 0.07, win_y, 0.0))
	_kit.add(room, _kit.box(0.10, 2.12, 0.14), WOOD, Vector3(far_in + 0.085, win_y, 0.0))
	_kit.add(room, _kit.box(0.07, 0.17, 3.54), WOOD,
		Vector3(far_in + 0.035, win_y + 1.285, 0.0))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.07, 2.4, 0.17), WOOD,
			Vector3(far_in + 0.035, win_y, side * 1.685))
	_kit.add(room, _kit.box(0.22, 0.14, 3.5), WOOD, Vector3(far_in + 0.11, win_y - 1.27, 0.0))

	var window_light := OmniLight3D.new()
	window_light.position = Vector3(far_in + 1.2, 4.2, 0.0)
	window_light.light_color = Color(1.0, 0.95, 0.85)
	window_light.light_energy = 1.2
	window_light.omni_range = 9.0
	room.add_child(window_light)

	# The counter run along the outer wall: a 0.6 m deep worktop on the scale
	# key, so 1.2 m deep and 1.86 m to the top, with the sink under the window.
	var counter_x := far_in + 0.6      # -22.25, the carcase's centre
	_kit.add(room, _kit.box(1.2, 1.5, 8.0), Color(0.45, 0.32, 0.24),
		Vector3(counter_x, 1.05, -1.0))
	_kit.add(room, _kit.box(1.0, 0.3, 8.0), Color(0.3, 0.2, 0.15),
		Vector3(counter_x - 0.1, 0.15, -1.0))
	_kit.add(room, _kit.box(1.3, 0.06, 8.2), STONE, Vector3(counter_x, 1.83, -1.0))
	_kit.add(room, _kit.box(0.9, 0.04, 1.1), STEEL, Vector3(counter_x, 1.87, 0.8))
	_kit.add(room, _kit.cyl(0.05, 0.05, 0.9), STEEL, Vector3(far_in + 0.3, 2.31, 0.8))
	_kit.add(room, _kit.box(0.34, 0.07, 0.07), STEEL, Vector3(far_in + 0.42, 2.72, 0.8))
	# Doors under it, and a handle on each.
	for i in 4:
		var door_z := -3.9 + float(i) * 1.95
		_kit.add(room, _kit.box(0.05, 1.35, 1.9), Color(0.42, 0.29, 0.21),
			Vector3(far_in + 1.22, 1.05, door_z))
		_kit.add(room, _kit.box(0.06, 0.06, 0.3), GOLD,
			Vector3(far_in + 1.26, 1.55, door_z + 0.7))
	# A cupboard on the wall beyond the window, above the worktop.
	_kit.add(room, _kit.box(0.7, 1.4, 2.4), Color(0.45, 0.32, 0.24),
		Vector3(far_in + 0.35, 3.64, -4.0))
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.04, 1.2, 1.1), Color(0.42, 0.29, 0.21),
			Vector3(far_in + 0.72, 3.64, -4.0 + side * 0.55))
		# The handle stops short of the door's edge: an end face run out to it
		# would lie in the door's own face plane and shimmer along that edge.
		_kit.add(room, _kit.box(0.05, 0.05, 0.26), GOLD,
			Vector3(far_in + 0.76, 3.05, -4.0 + side * 0.92))

	# The fridge at the far end: a 0.9 m fridge on the scale key, 3.6 m tall.
	var fridge_x := far_in + 0.7
	_kit.add(room, _kit.box(1.4, 3.6, 1.8), Color(0.88, 0.9, 0.92),
		Vector3(fridge_x, 1.8, 5.4))
	_kit.add(room, _kit.box(1.44, 0.05, 1.84), Color(0.7, 0.72, 0.75),
		Vector3(fridge_x, 2.62, 5.4))
	_kit.add(room, _kit.box(0.09, 0.9, 0.1), Color(0.6, 0.62, 0.65),
		Vector3(far_in + 1.42, 2.98, 5.0))
	_kit.add(room, _kit.box(0.09, 0.9, 0.1), Color(0.6, 0.62, 0.65),
		Vector3(far_in + 1.42, 1.55, 5.0))

	# A small table with two stools, under a pendant: a 0.75 m table on the scale
	# key, with the shade one table's height above it.
	var table_pos := Vector3(far_x + 5.0, 0.0, 1.0)   # -18, 1
	_kit.add(room, _kit.cyl(0.8, 0.8, 0.08), WOOD, table_pos + Vector3(0, 1.46, 0))
	_kit.add(room, _kit.cyl(0.12, 0.2, 1.42), WOOD.darkened(0.2),
		table_pos + Vector3(0, 0.73, 0))
	_kit.add(room, _kit.cyl(0.42, 0.48, 0.06), WOOD.darkened(0.2),
		table_pos + Vector3(0, 0.03, 0))
	for side in [-1.0, 1.0]:
		var stool := table_pos + Vector3(side * 1.5, 0.0, 0.0)
		_kit.add(room, _kit.cyl(0.35, 0.35, 0.1), TEAL.darkened(0.2),
			stool + Vector3(0, 0.85, 0))
		_kit.add(room, _kit.cyl(0.07, 0.1, 0.8), WOOD.darkened(0.25),
			stool + Vector3(0, 0.4, 0))
	_kit.add(room, _kit.cyl(0.03, 0.03, 3.5), Color(0.2, 0.18, 0.2),
		table_pos + Vector3(0, 5.25, 0))
	_kit.add(room, _kit.cyl(0.16, 0.44, 0.6), Color(1.0, 0.9, 0.7),
		table_pos + Vector3(0, 3.3, 0), Vector3.ZERO, Vector3.ONE, 1.6)

	var pendant := OmniLight3D.new()
	pendant.position = table_pos + Vector3(0, 3.1, 0)
	pendant.light_color = Color(1.0, 0.88, 0.68)
	pendant.light_energy = 2.0
	pendant.omni_range = 12.0
	room.add_child(pendant)

	# A soft fill over the doorway end, so the half away from the table is not
	# left in shadow now that the pendant hangs at table height.
	var fill := OmniLight3D.new()
	fill.position = Vector3(-HALL_X - 2.6, 5.2, 0.0)
	fill.light_color = Color(1.0, 0.92, 0.8)
	fill.light_energy = 1.2
	fill.omni_range = 16.0
	room.add_child(fill)

	# Solid floor, ceiling, walls and furniture.
	_solid(Vector3(KITCHEN_W, 0.4, KITCHEN_Z * 2.0), Vector3(mid_x, -0.2, 0))
	_solid(Vector3(KITCHEN_W + 0.3, 0.3, KITCHEN_Z * 2.0 + 0.3),
		Vector3(mid_x, WALL_H + 0.15, 0))
	_solid(Vector3(WALL_T, WALL_H, KITCHEN_Z * 2.0), Vector3(far_x, WALL_H / 2.0, 0))
	for side in [-1.0, 1.0]:
		_solid(Vector3(KITCHEN_W, WALL_H, WALL_T), Vector3(mid_x, WALL_H / 2.0, side * KITCHEN_Z))
	_solid(Vector3(1.3, 1.86, 8.2), Vector3(counter_x, 0.93, -1.0))
	_solid(Vector3(1.44, 3.6, 1.84), Vector3(fridge_x, 1.8, 5.4))
	_solid_cyl(0.8, 1.5, Vector3(table_pos.x, 0.75, table_pos.z))
	for side in [-1.0, 1.0]:
		_solid_cyl(0.35, 0.9, Vector3(table_pos.x + side * 1.5, 0.45, table_pos.z))


## The entry hall beyond the archway: a runner down the middle, coat hooks on one
## wall, and the front door with its transom on the other.
func _build_entry(house: Node3D) -> void:
	var room := Node3D.new()
	room.name = "Entry"
	house.add_child(room)
	var paint := Color(0.98, 0.84, 0.74)
	var half := ENTRY_W / 2.0            # 4.5, each side wall
	var far := HALL_Z + ENTRY_D          # 20, the front wall
	var mid := HALL_Z + ENTRY_D / 2.0    # 16, the middle of the hall
	var far_in := far - WALL_T / 2.0     # 19.85
	var side_in := half - WALL_T / 2.0   # 4.35

	# Wood floor and ceiling, matching the living room.
	_kit.add(room, _kit.box(ENTRY_W, 0.2, ENTRY_D), Color(0.7, 0.46, 0.27),
		Vector3(0, -0.1, mid))
	for z in range(int(HALL_Z) + 1, int(far)):
		_kit.add(room, _kit.box(ENTRY_W, 0.01, 0.04), Color(0.5, 0.3, 0.15),
			Vector3(0, 0.005, z))
	# Its far edge stops at z = HALL_Z, the front wall's centre line, for the
	# same reason the kitchen's stops at the side wall's.
	_kit.add(room, _kit.box(ENTRY_W + 0.3, 0.3, ENTRY_D), CEILING,
		Vector3(0, WALL_H + 0.15, mid))
	# A runner down the middle.
	_kit.add(room, _kit.box(2.4, 0.03, 5.4), Color(0.55, 0.2, 0.3), Vector3(0, 0.02, 15.4))
	_kit.add(room, _kit.box(1.9, 0.035, 4.9), Color(0.95, 0.78, 0.4), Vector3(0, 0.025, 15.4))

	# Side walls, and the front wall with the door and transom cut through it.
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(WALL_T, WALL_H, ENTRY_D), paint,
			Vector3(side * half, WALL_H / 2.0, mid))
	var door_opening := FRONT_DOOR_H + TRANSOM_H   # 5.7, the leaf plus its transom
	_opening_wall(room, Vector3(ENTRY_W, WALL_H, WALL_T),
		Rect2(0.0, 0.0, FRONT_DOOR_W, door_opening), 0.0, paint,
		Vector3(0.0, 0.0, far), 0.0)
	_cased_opening(room, Vector3(0.0, 0.0, far), 180.0, FRONT_DOOR_W, door_opening)
	var front_len := half - FRONT_DOOR_W / 2.0 - 0.02    # 2 cm short of the casing
	var front_mid := (FRONT_DOOR_W / 2.0 + 0.02 + half) / 2.0
	# The side boards stop at the inner face of the front boards, as in the living
	# room, so no two tops lie in one plane.
	var side_stop := far_in - 0.04
	var side_from := mid - ENTRY_D / 2.0
	for side in [-1.0, 1.0]:
		_kit.add(room, _kit.box(0.04, 0.4, side_stop - side_from), WOOD,
			Vector3(side * (side_in - 0.02), 0.2, (side_from + side_stop) / 2.0))
		_kit.add(room, _kit.box(front_len, 0.4, 0.04), WOOD,
			Vector3(side * front_mid, 0.2, far_in - 0.02))

	# The front door: panelled, with a brass knob and knocker, hung in the
	# opening cut for it, and a transom bar with glazing over the leaf.
	var door_z := far - 0.1        # 19.9, centred in the reveal
	_kit.add(room, _kit.box(2.76, FRONT_DOOR_H - 0.02, 0.16), DOOR_RED,
		Vector3(0, (FRONT_DOOR_H - 0.02) / 2.0, door_z))
	for side in [-1.0, 1.0]:
		for row in 2:
			_kit.add(room, _kit.box(0.9, 1.2, 0.05), DOOR_RED.darkened(0.18),
				Vector3(side * 0.6, 1.05 + row * 1.75, door_z - 0.09))
	_kit.add(room, _kit.sphere(0.11), GOLD, Vector3(1.1, 1.95, door_z - 0.14))
	_kit.add(room, _kit.torus(0.06, 0.13), GOLD, Vector3(-0.7, 3.0, door_z - 0.14),
		Vector3(90, 0, 0))
	_kit.add(room, _kit.box(2.78, 0.22, WALL_T), WOOD,
		Vector3(0.0, FRONT_DOOR_H + 0.09, far))
	_kit.add(room, _kit.box(2.76, 0.68, 0.05), Color(1.0, 0.97, 0.8),
		Vector3(0.0, FRONT_DOOR_H + 0.55, far), Vector3.ZERO, Vector3.ONE, 1.0)
	for x in [-0.9, 0.0, 0.9]:
		_kit.add(room, _kit.box(0.06, 0.70, 0.08), WOOD,
			Vector3(x, FRONT_DOOR_H + 0.55, far))
	# A mat inside the door.
	_kit.add(room, _kit.box(2.4, 0.03, 1.2), Color(0.35, 0.22, 0.18),
		Vector3(0, 0.02, far - 1.28))

	var street := OmniLight3D.new()
	street.position = Vector3(0, 5.0, far - 1.1)
	street.light_color = Color(0.75, 0.82, 1.0)
	street.light_energy = 0.9
	street.omni_range = 6.0
	room.add_child(street)

	# A little table by the door, with a lamp and a bowl for keys.
	var table_x := -3.4
	var table_z := 14.4
	_kit.add(room, _kit.box(1.0, 0.08, 0.6), WOOD, Vector3(table_x, 1.46, table_z))
	for side in [-1.0, 1.0]:
		for row in [-1.0, 1.0]:
			_kit.add(room, _kit.box(0.08, 1.42, 0.08), WOOD.darkened(0.2),
				Vector3(table_x + side * 0.4, 0.71, table_z + row * 0.2))
	_kit.add(room, _kit.cyl(0.16, 0.2, 0.1), GOLD, Vector3(table_x + 0.25, 1.55, table_z - 0.1))
	_kit.add(room, _kit.cyl(0.03, 0.03, 0.5), STEEL, Vector3(table_x - 0.2, 1.79, table_z + 0.1))
	_kit.add(room, _kit.cyl(0.18, 0.3, 0.5), Color(1.0, 0.9, 0.7),
		Vector3(table_x - 0.2, 2.15, table_z + 0.1), Vector3.ZERO, Vector3.ONE, 1.4)

	# Coat hooks on the other wall, with a coat on one.
	_kit.add(room, _kit.box(0.14, 0.16, 2.0), WOOD, Vector3(side_in - 0.07, 3.2, 16.0))
	for i in 4:
		_kit.add(room, _kit.cyl(0.03, 0.03, 0.2), GOLD,
			Vector3(side_in - 0.2, 3.18, 15.2 + i * 0.55), Vector3(0, 0, 90))
	_kit.add(room, _kit.box(0.16, 1.2, 0.65), Color(0.3, 0.36, 0.55),
		Vector3(side_in - 0.3, 2.4, 16.2))

	# A ceiling light, so the hall is warm under the cool of the transom.
	_kit.add(room, _kit.cyl(0.45, 0.5, 0.22), Color(1.0, 0.95, 0.85),
		Vector3(0, 6.7, 16.0), Vector3.ZERO, Vector3.ONE, 1.2)
	var entry_light := OmniLight3D.new()
	entry_light.position = Vector3(0, 6.3, 16.0)
	entry_light.light_color = Color(1.0, 0.9, 0.75)
	entry_light.light_energy = 1.8
	entry_light.omni_range = 14.0
	room.add_child(entry_light)

	# Solid floor, ceiling and side walls; the front wall is the mesh with the
	# door's opening in it, and the shut door, its bar and the glazing fill that
	# opening, so nothing walks out through it.
	_solid(Vector3(ENTRY_W, 0.4, ENTRY_D), Vector3(0, -0.2, mid))
	_solid(Vector3(ENTRY_W + 0.3, 0.3, ENTRY_D + 0.3), Vector3(0, WALL_H + 0.15, mid))
	for side in [-1.0, 1.0]:
		_solid(Vector3(WALL_T, WALL_H, ENTRY_D), Vector3(side * half, WALL_H / 2.0, mid))
	_solid(Vector3(2.7, FRONT_DOOR_H + 0.2, WALL_T), Vector3(0, (FRONT_DOOR_H + 0.2) / 2.0, far))
	_solid(Vector3(2.7, TRANSOM_H, WALL_T),
		Vector3(0, FRONT_DOOR_H + TRANSOM_H / 2.0, far))
	_solid(Vector3(1.0, 1.5, 0.6), Vector3(table_x, 0.75, table_z))


# ------------------------------------------------------------- wall building --

## A wall with a way through it, built as one mesh: both faces, the wall's own
## edges, and the jamb, head and reveal of the opening. `opening` packs (centre
## x, sill, width, head) in the wall's own space - the wall standing on y = 0 and
## running along x - and `arch` is the radius of a semicircular head sprung from
## `head` (0 for a square-topped opening).
##
## Cutting the arch out of the wall is what makes the archway part of the wall:
## there is no square hole for a ring of blocks to be dropped into, so there is
## no gap at either corner of the one and no ring standing proud of the plaster.
## The collision is the same triangles, so the reveal and the curve are solid
## exactly where they are drawn.
func _opening_wall(room: Node3D, size: Vector3, opening: Rect2, arch: float,
		color: Color, pos: Vector3, yaw: float = 0.0) -> void:
	var hw := size.x * 0.5
	var h := size.y
	var ht := size.z * 0.5
	var cx := opening.position.x
	var sill := opening.position.y
	var ow := opening.size.x
	var head := opening.size.y
	var r := clampf(arch, 0.0, ow * 0.5)
	var xl := cx - ow * 0.5
	var xr := cx + ow * 0.5

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Both faces: the strips either side of the opening, the field under the sill
	# if there is one, and the field over the head - which follows the arc column
	# by column, so the curve is the wall's own edge.
	for z in [-ht, ht]:
		var face := Vector3(0.0, 0.0, signf(z))
		_quad(st, Vector3(-hw, 0.0, z), Vector3(xl, 0.0, z),
			Vector3(xl, h, z), Vector3(-hw, h, z), face)
		_quad(st, Vector3(xr, 0.0, z), Vector3(hw, 0.0, z),
			Vector3(hw, h, z), Vector3(xr, h, z), face)
		if sill > 0.0:
			_quad(st, Vector3(xl, 0.0, z), Vector3(xr, 0.0, z),
				Vector3(xr, sill, z), Vector3(xl, sill, z), face)
		if r > 0.0:
			var steps := 16
			for i in steps:
				var x0 := xl + ow * float(i) / float(steps)
				var x1 := xl + ow * float(i + 1) / float(steps)
				var y0 := head + sqrt(maxf(r * r - pow(x0 - cx, 2.0), 0.0))
				var y1 := head + sqrt(maxf(r * r - pow(x1 - cx, 2.0), 0.0))
				_quad(st, Vector3(x0, y0, z), Vector3(x1, y1, z),
					Vector3(x1, h, z), Vector3(x0, h, z), face)
		else:
			_quad(st, Vector3(xl, head, z), Vector3(xr, head, z),
				Vector3(xr, h, z), Vector3(xl, h, z), face)

	# The reveal, so the opening has the wall's thickness instead of a paper
	# edge: two jambs, the head, and the sill if there is one.
	_quad(st, Vector3(xl, 0.0, -ht), Vector3(xl, 0.0, ht),
		Vector3(xl, head, ht), Vector3(xl, head, -ht), Vector3.RIGHT)
	_quad(st, Vector3(xr, 0.0, ht), Vector3(xr, 0.0, -ht),
		Vector3(xr, head, -ht), Vector3(xr, head, ht), Vector3.LEFT)
	if r > 0.0:
		var segs := 16
		for i in segs:
			var a0 := PI * (1.0 - float(i) / float(segs))
			var a1 := PI * (1.0 - float(i + 1) / float(segs))
			var p0 := Vector3(cx + cos(a0) * r, head + sin(a0) * r, -ht)
			var p1 := Vector3(cx + cos(a1) * r, head + sin(a1) * r, -ht)
			var mid := (a0 + a1) * 0.5
			_quad(st, p0, p1, p1 + Vector3(0.0, 0.0, ht * 2.0),
				p0 + Vector3(0.0, 0.0, ht * 2.0),
				Vector3(-cos(mid), -sin(mid), 0.0))
	else:
		_quad(st, Vector3(xl, head, -ht), Vector3(xr, head, -ht),
			Vector3(xr, head, ht), Vector3(xl, head, ht), Vector3.DOWN)
	if sill > 0.0:
		_quad(st, Vector3(xl, sill, ht), Vector3(xr, sill, ht),
			Vector3(xr, sill, -ht), Vector3(xl, sill, -ht), Vector3.UP)

	# The wall's two ends are closed, so nothing sees the back of a face at the
	# corner. Its top and bottom are left open: they would lie exactly in the
	# ceiling and floor planes and shimmer against them, and neither can be
	# seen from inside a room.
	_quad(st, Vector3(-hw, 0.0, -ht), Vector3(-hw, 0.0, ht),
		Vector3(-hw, h, ht), Vector3(-hw, h, -ht), Vector3.LEFT)
	_quad(st, Vector3(hw, 0.0, ht), Vector3(hw, 0.0, -ht),
		Vector3(hw, h, -ht), Vector3(hw, h, ht), Vector3.RIGHT)

	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := _kit.mat(color)
	# One panel is seen from both rooms, so both of its faces draw; the normals
	# are set per quad, so each side lights as it should.
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees.y = yaw
	room.add_child(mi)

	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tris := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	# A concave shape only collides with its front faces unless told otherwise.
	# A wall is solid from both rooms it divides, so both sides collide.
	tris.backface_collision = true
	shape.shape = tris
	body.add_child(shape)
	body.position = pos
	body.rotation_degrees.y = yaw
	add_child(body)


## The joinery round a square opening: a wood lining through the reveal, and a
## flat casing on both faces. It is built in the opening's own frame - centred on
## the floor, +z out through the face - so the same call dresses a doorway from
## either side.
func _cased_opening(room: Node3D, at: Vector3, yaw: float, width: float,
		height: float) -> void:
	var frame := Node3D.new()
	frame.position = at
	frame.rotation_degrees.y = yaw
	room.add_child(frame)
	var hw := width * 0.5
	var ht := WALL_T * 0.5
	var casing := 0.18      # the face trim: a 0.09 m board on the scale key
	var lining := 0.04      # the wood inside the reveal
	# The lining is set a centimetre into the wall, so its outer face is buried in
	# the plaster instead of lying in the same plane as the wall's own jamb.
	# The jambs run a centimetre into the floor: the lining's foot and the
	# casing's foot would otherwise share the floor's plane, and the two of them
	# face the same way, so they would shimmer where they overlap.
	for side in [-1.0, 1.0]:
		_kit.add(frame, _kit.box(lining, height, WALL_T + 0.01), WOOD,
			Vector3(side * (hw - lining * 0.5 + 0.01), height * 0.5 - 0.01, 0.0))
	# The head lining butts between the jamb linings rather than over them: laid
	# across them, their faces would share both planes and flicker.
	_kit.add(frame, _kit.box(width - lining * 2.0 + 0.02, lining, WALL_T + 0.01), WOOD,
		Vector3(0.0, height - lining * 0.5 + 0.01, 0.0))
	# The casing bites a centimetre into the opening, as the arch's does: run out
	# to the reveal, its inner face would lie in the reveal's own plane and the
	# two would shimmer along the jambs and the head.
	for side in [-1.0, 1.0]:
		var face: float = side * (ht + 0.02)
		# The jamb butts under the head rather than running up past it: crossed,
		# their two front faces would share a plane where they overlap.
		for s in [-1.0, 1.0]:
			_kit.add(frame, _kit.box(casing, height - 0.01, 0.06), WOOD,
				Vector3(s * (hw - 0.01 + casing * 0.5), (height - 0.01) * 0.5, face))
		_kit.add(frame, _kit.box(width + casing * 2.0, casing, 0.06), WOOD,
			Vector3(0.0, height - 0.01 + casing * 0.5, face))


## The arch's casing on one face of the wall: a band that follows the curve, a
## leg down each jamb and a keystone at the crown. It is built in the arch's own
## frame (centred on the floor, +z out through the face), so the band is a true
## offset of the curve instead of a row of blocks stood on top of it.
func _arch_casing(room: Node3D, radius: float, spring: float, width: float,
		proud: float, color: Color, at: Vector3, yaw: float) -> void:
	var frame := Node3D.new()
	frame.position = at
	frame.rotation_degrees.y = yaw
	room.add_child(frame)

	# The casing bites a centimetre into the opening. Its inner face must not lie
	# on the reveal's own surface, or the two would flicker all along the arch.
	var inner := radius - 0.01
	var outer := radius + width
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	for i in segs:
		var a0 := PI * (1.0 - float(i) / float(segs))
		var a1 := PI * (1.0 - float(i + 1) / float(segs))
		var in0 := Vector3(cos(a0) * inner, spring + sin(a0) * inner, 0.0)
		var in1 := Vector3(cos(a1) * inner, spring + sin(a1) * inner, 0.0)
		var out0 := Vector3(cos(a0) * outer, spring + sin(a0) * outer, 0.0)
		var out1 := Vector3(cos(a1) * outer, spring + sin(a1) * outer, 0.0)
		var mid := (a0 + a1) * 0.5
		var radial := Vector3(cos(mid), sin(mid), 0.0)
		var face := Vector3(0.0, 0.0, proud)
		_quad(st, in0 + face, out0 + face, out1 + face, in1 + face, Vector3.BACK)
		_quad(st, in0, in1, in1 + face, in0 + face, -radial)
		_quad(st, out1, out0, out0 + face, out1 + face, radial)
	var band := MeshInstance3D.new()
	band.mesh = st.commit()
	var m := _kit.mat(color)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	band.material_override = m
	frame.add_child(band)

	# The legs and the keystone are the same wood at the band's two ends; the
	# legs run from the band's inner radius out to its outer one.
	for side in [-1.0, 1.0]:
		_kit.add(frame, _kit.box(outer - inner, spring, proud), WOOD,
			Vector3(side * (inner + (outer - inner) * 0.5), spring * 0.5, proud * 0.5))
	_kit.add(frame, _kit.box(width * 1.6, width * 2.0, proud * 1.6), WOOD,
		Vector3(0.0, spring + radius + width * 0.5, proud * 0.8))


## One quad of a panel, with its own normal: the panels are flat-shaded, so every
## corner stays crisp and no face borrows a neighbour's lighting.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		n: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)


func _solid(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	add_child(body)


## A round body for round furniture, so a table or a stool stops him at its edge
## instead of at the corners of a box round it.
func _solid_cyl(radius: float, height: float, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	body.position = pos
	body.add_child(shape)
	add_child(body)
