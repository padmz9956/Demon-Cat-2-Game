class_name EnemyMouse
extends CharacterBody3D
## Demon Cat 3D - a holy mouse who wanders whichever room he is posted in.
##
## He is one of the `enemy` group, so the cat's claw strike already finds him,
## and he carries a capsule so he can be hit. He walks on the floor with the
## small folded wings and walking pose HolyMouse builds when `flying` is false.
##
## He takes two strikes. The first knocks him away from the cat, rattles him for
## a moment and squashes the model; the second drops him: he topples over, lies
## there a beat, shrinks into the floor and frees himself, so nothing is left in
## the room or in the tree. hit_taken and defeated tell game.gd what happened.
##
## game.gd either calls hunt() on him or leaves him keeping house until the cat
## comes close. A hunter's attack is a read with a rhythm: he stops and rears back for WINDUP_TIME with his wings
## thrown open and a gold light building - the tell - then snaps forward with a
## gold bite arc, and only bites what is still inside BITE_REACH at that instant;
## then he is left open for RECOVER_TIME and takes a REST_TIME before coming
## again. Backing out of the teeth during the tell is how the cat avoids a
## heart, and hitting him during it cancels the bite outright.
##
## Files: enemy_mouse.gd, enemy_mouse.tscn, holy_mouse.gd, holy_mouse.tscn,
## vfx/slash/ (the bite arc and its presets).

signal hit_taken
signal defeated

const HOLY_MOUSE := preload("res://holy_mouse.tscn")
const BITE_SCENE := preload("res://vfx/slash/SlashEffect.tscn")
const BitePresets := preload("res://vfx/slash/slash_presets.gd")

## Where he wanders unless game.gd posts him somewhere else, in world x/z: the
## living room, clear of the walls and the TV sideboard.
const AREA := Rect2(-10.0, -9.0, 20.0, 13.0)
const SPEED := 1.3
const TURN := 6.0
const ARRIVE := 0.4

## How many claw strikes he survives.
const HITS := 2

## The hit: how hard he leaves, how quickly that slide dies, how long he is too
## rattled to walk, and the scurry he breaks into afterwards.
const HIT_KNOCKBACK := 7.5
const HIT_FRICTION := 26.0
const HIT_STUN := 0.55
const HIT_PANIC := 2.5
const PANIC_SPEED := 2.2

## Hunting: how fast he closes, how close he plants for the bite, how far the
## teeth actually reach, and the tell and the opening either side of it.
const HUNT_SPEED := 2.7
const ATTACK_RANGE := 1.45
const BITE_REACH := 1.8
const WINDUP_TIME := 0.45
const RECOVER_TIME := 0.75
const REST_TIME := 0.5
## The folded wing angle HolyMouse builds them at, in radians.
const WINGS_REST := 1.2

## What he is doing instead of walking: nothing, rearing back, or recovering.
enum Attack { NONE, WINDUP, RECOVER }

## Which robe and stole he wears; game.gd gives each mouse its own pair.
@export var robe_index := 0
@export var stole_index := 0

## Which patch of the house he may wander, in world x/z. game.gd gives each
## mouse the room he is posted in; the living room is only the default.
var area := AREA

var _model: HolyMouse
var _wing_l: Node3D
var _wing_r: Node3D
var _prey: Node3D
var _bite: SlashEffect
var _tell_light: OmniLight3D
var _target := Vector3.ZERO
var _wait := 0.0
var _walked := 0.0
var _bob := 0.0
var _stun := 0.0
var _panic := 0.0
var _hits := 0
var _attack := Attack.NONE
var _attack_time := 0.0
var _defeated := false
var _hit_tween: Tween
var _pose_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"enemy")
	_rng.randomize()

	_model = HOLY_MOUSE.instantiate() as HolyMouse
	_model.flying = false
	_model.robe = HolyMouse.ROBES[robe_index % HolyMouse.ROBES.size()]
	_model.stole = HolyMouse.STOLES[stole_index % HolyMouse.STOLES.size()]
	_model.scale = Vector3.ONE * HolyMouse.SCALE
	# His feet are FOOT below his own origin, so lift him until they touch the floor.
	_model.position.y = HolyMouse.FOOT * HolyMouse.SCALE
	add_child(_model)
	# Kept to hand: every pose moves the wings, and the metas are lookups.
	_wing_l = _model.get_meta("wing_l") as Node3D
	_wing_r = _model.get_meta("wing_r") as Node3D

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	add_child(shape)

	# The gold the tell builds into, and the arc the bite throws.
	_tell_light = OmniLight3D.new()
	_tell_light.name = "TellLight"
	_tell_light.position = Vector3(0.0, 0.95, 0.0)
	_tell_light.light_color = Color(1.0, 0.85, 0.35)
	_tell_light.light_energy = 0.0
	_tell_light.omni_range = 4.0
	_tell_light.shadow_enabled = false
	add_child(_tell_light)
	_build_bite()

	_pick_target()


## One arc, built once and replayed on every bite - the same pooling the cat's
## claw uses, so a fight allocates nothing.
func _build_bite() -> void:
	_bite = BITE_SCENE.instantiate()
	_bite.name = "BiteSlash"
	_bite.free_on_finish = false
	BitePresets.apply(_bite, BitePresets.bite())
	add_child(_bite)
	_bite.top_level = true  # the arc stays where it was thrown


## Turns him into a hunter: from now on he chases `prey` and bites what he
## catches, instead of wandering.
func hunt(prey: Node3D) -> void:
	_prey = prey
	_panic = 0.0
	_attack = Attack.NONE
	_pick_target()


## The claw landed: `from` is the cat. He is thrown away from it, squashes, and
## comes round heading somewhere else - or falls, if that was the last strike.
func take_hit(from: Vector3) -> void:
	if _defeated:
		return
	_hits += 1

	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3.BACK  # caught dead centre: pick a side
	away = away.normalized()

	velocity = away * HIT_KNOCKBACK
	_stun = HIT_STUN
	_panic = HIT_PANIC
	_wait = 0.0
	_walked = 0.0
	# Somewhere else to run when he gets his feet back, not back into the paw.
	_target = Vector3(
		clampf(global_position.x + away.x * 5.0, area.position.x, area.end.x),
		global_position.y,
		clampf(global_position.z + away.z * 5.0, area.position.y, area.end.y))

	# A strike in the ribs takes the bite out of him: no windup survives a hit.
	_attack = Attack.NONE
	_attack_time = 0.0
	_squash()
	hit_taken.emit()
	if _hits >= HITS:
		_die()


func _physics_process(delta: float) -> void:
	_panic = maxf(_panic - delta, 0.0)

	if _stun > 0.0:
		# Thrown: he slides to a stop and chooses nothing until he is steady.
		_stun -= delta
		velocity.x = move_toward(velocity.x, 0.0, HIT_FRICTION * delta)
		velocity.z = move_toward(velocity.z, 0.0, HIT_FRICTION * delta)
		if _stun <= 0.0:
			_wait = 0.25  # a beat to shake it off before he runs
		move_and_slide()
		return

	if _prey != null and is_instance_valid(_prey):
		_hunt(delta)
		return

	if _wait > 0.0:
		_wait -= delta
		velocity = Vector3.ZERO
		return

	var to := _target - global_position
	to.y = 0.0
	if to.length() < ARRIVE or _walked > 6.0:
		# Arrived, or wedged against the furniture for long enough to give up.
		velocity = Vector3.ZERO
		_wait = _rng.randf_range(0.8, 2.4)
		_pick_target()
		return

	var dir := to.normalized()
	var speed := PANIC_SPEED if _panic > 0.0 else SPEED
	velocity = dir * speed
	# HolyMouse faces -Z, so this yaw points his face where he is walking.
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * TURN, 0.0, 1.0))
	_walked += delta

	# A little walk bob, so he does not slide along the floor.
	_bob += delta * (13.0 if _panic > 0.0 else 9.0)
	_model.body.position.y = absf(sin(_bob)) * 0.03

	move_and_slide()


# ------------------------------------------------------------------ hunting --

## Close in, then stop and rear back. No turning once the tell has started, so
## sidestepping is as good a way out as backing away.
func _hunt(delta: float) -> void:
	if _attack != Attack.NONE:
		_tick_attack(delta)
		return
	if _wait > 0.0:
		# The beat between bites: he catches his breath, so the fight has a
		# rhythm rather than one endless windup.
		_wait -= delta
		velocity = Vector3.ZERO
		return

	var to: Vector3 = _prey.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 0.01:
		var dir := to.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * TURN, 0.0, 1.0))
		# He stops at the edge of his own reach rather than shoving into the cat.
		velocity = dir * (HUNT_SPEED if dist > ATTACK_RANGE else 0.0)
	else:
		velocity = Vector3.ZERO

	_bob += delta * 14.0
	_model.body.position.y = absf(sin(_bob)) * 0.03
	move_and_slide()

	if dist <= ATTACK_RANGE:
		_begin_windup()


## The tell and the recovery: he holds still for both, so both are readable.
func _tick_attack(delta: float) -> void:
	_attack_time -= delta
	velocity = Vector3.ZERO
	if _attack_time > 0.0:
		return
	if _attack == Attack.WINDUP:
		_strike()
		_attack = Attack.RECOVER
		_attack_time = RECOVER_TIME
	else:
		_attack = Attack.NONE
		_wait = REST_TIME
		# Back to neutral, wings folded, light out.
		_pose(0.0, Vector3.ONE, WINGS_REST, 0.0, 0.25,
			Tween.TRANS_SINE, Tween.EASE_IN_OUT)


## Rears back on his heels and throws his wings open, while the gold light on
## him builds: a beat and a half to read, and to get out of the teeth.
func _begin_windup() -> void:
	_attack = Attack.WINDUP
	_attack_time = WINDUP_TIME
	velocity = Vector3.ZERO
	_pose(-0.5, Vector3(1.12, 1.06, 0.84), 2.1, 1.8, 0.2)


## The teeth: the gold arc, the snap forward, and the bite if the cat is still
## inside reach. The arc is thrown even on a miss, so the swing always reads.
func _strike() -> void:
	var forward := -_model.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	if _bite != null:
		_bite.play(_model.to_global(Vector3(0.0, 0.38, 0.0)) + forward * 0.55, forward)

	# The body snaps forward in a tenth of a second; the light and the wings
	# let go more slowly, which is what makes the swing follow through.
	_pose(0.45, Vector3(0.9, 0.94, 1.22), WINGS_REST, 0.0, 0.1,
		Tween.TRANS_QUAD, Tween.EASE_IN, 0.3)

	var to := _prey.global_position - global_position
	to.y = 0.0
	if to.length() > BITE_REACH:
		return  # the cat stepped out of the teeth during the tell
	if _prey.has_method(&"take_damage"):
		_prey.take_damage(global_position)  # the cat's own blink eats a repeat bite


## The one pose tween: how far he leans (`rot_x`), how he stretches (a
## multiplier on his own size), how far his wings open and how bright the tell
## light burns, all over `time`. `fade` lets the wings and light lag the body -
## the bite lands in 0.1 s while its light takes 0.3 s to die. Every pose is one
## call, so the windup, the strike and the settle cannot drift apart.
func _pose(rot_x: float, stretch: Vector3, wings: float, light: float,
		time: float, trans := Tween.TRANS_SINE, easing := Tween.EASE_OUT,
		fade := 0.0) -> void:
	_kill_pose()
	if fade <= 0.0:
		fade = time  # the wings and light follow the body unless told otherwise
	var base := Vector3.ONE * HolyMouse.SCALE
	_pose_tween = create_tween()
	_pose_tween.tween_property(_model, "rotation:x", rot_x, time)\
		.set_trans(trans).set_ease(easing)
	_pose_tween.parallel().tween_property(_model, "scale",
		Vector3(base.x * stretch.x, base.y * stretch.y, base.z * stretch.z), time)
	_pose_tween.parallel().tween_property(_tell_light, "light_energy", light, fade)
	_pose_tween.parallel().tween_property(_wing_l, "rotation:z", -wings, fade)
	_pose_tween.parallel().tween_property(_wing_r, "rotation:z", wings, fade)


func _kill_pose() -> void:
	if _pose_tween != null and _pose_tween.is_valid():
		_pose_tween.kill()
	_model.rotation.x = 0.0


# -------------------------------------------------------------------- death --

## The last strike: out of the enemy group at once, so the claw cannot hit a
## body that is already falling, then down and gone.
func _die() -> void:
	_defeated = true
	remove_from_group(&"enemy")
	collision_layer = 0
	set_physics_process(false)
	velocity = Vector3.ZERO
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	_kill_pose()
	_tell_light.light_energy = 0.0
	defeated.emit()
	_fall()


## Topples onto his side, lies there a moment, then shrinks into the floor and
## frees himself. Nothing is left behind to draw or to keep.
func _fall() -> void:
	var base := Vector3.ONE * HolyMouse.SCALE
	var tw := create_tween()
	tw.tween_property(_model, "rotation:z", deg_to_rad(88.0), 0.32)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_model, "position:y",
		HolyMouse.FOOT * HolyMouse.SCALE * 0.3, 0.32)
	tw.tween_interval(0.55)
	tw.tween_property(_model, "scale", Vector3(base.x * 0.9, base.y * 0.15, base.z * 0.9), 0.35)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


## A squash and a lean, no new meshes and no materials swiped off the shared
## model: it reads as a hit from across the room.
func _squash() -> void:
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	_kill_pose()
	var base := Vector3.ONE * HolyMouse.SCALE
	_model.scale = base
	_model.rotation.z = 0.0
	_tell_light.light_energy = 0.0
	_hit_tween = create_tween()
	_hit_tween.tween_property(_model, "scale",
		Vector3(base.x * 1.3, base.y * 0.62, base.z * 1.3), 0.09)
	_hit_tween.parallel().tween_property(_model, "rotation:z", deg_to_rad(16.0), 0.09)
	_hit_tween.tween_property(_model, "scale", base, 0.3)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_hit_tween.parallel().tween_property(_model, "rotation:z", 0.0, 0.3)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Wings back down, in case the claw landed mid-tell.
	_hit_tween.parallel().tween_property(_wing_l, "rotation:z", -WINGS_REST, 0.2)
	_hit_tween.parallel().tween_property(_wing_r, "rotation:z", WINGS_REST, 0.2)


func _pick_target() -> void:
	_walked = 0.0
	_target = Vector3(
		_rng.randf_range(area.position.x, area.end.x),
		global_position.y,
		_rng.randf_range(area.position.y, area.end.y))
