class_name EnemyMouse
extends CharacterBody3D
## Demon Cat 3D - a holy mouse who wanders the living room.
##
## He is one of the `enemy` group, so the cat's claw strike already finds him,
## and he carries a capsule so he can be hit. He walks on the floor with the
## small folded wings and walking pose HolyMouse builds when `flying` is false.
##
## He only ever wanders: no chasing, no attacking. The second pass through the
## living room just needs something alive to swing at.
##
## Files: enemy_mouse.gd, enemy_mouse.tscn, holy_mouse.gd, holy_mouse.tscn.

const HOLY_MOUSE := preload("res://holy_mouse.tscn")

## Where he may wander, in world x/z: clear of the walls and the TV sideboard.
const AREA := Rect2(-10.0, -9.0, 20.0, 13.0)
const SPEED := 1.3
const TURN := 6.0
const ARRIVE := 0.4

## Which robe and stole he wears; game.gd gives each mouse its own pair.
@export var robe_index := 0
@export var stole_index := 0

var _model: HolyMouse
var _target := Vector3.ZERO
var _wait := 0.0
var _walked := 0.0
var _bob := 0.0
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

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	add_child(shape)

	_pick_target()


func _physics_process(delta: float) -> void:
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
	velocity = dir * SPEED
	# HolyMouse faces -Z, so this yaw points his face where he is walking.
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * TURN, 0.0, 1.0))
	_walked += delta

	# A little walk bob, so he does not slide along the floor.
	_bob += delta * 9.0
	_model.body.position.y = absf(sin(_bob)) * 0.03

	move_and_slide()


func _pick_target() -> void:
	_walked = 0.0
	_target = Vector3(
		_rng.randf_range(AREA.position.x, AREA.end.x),
		global_position.y,
		_rng.randf_range(AREA.position.y, AREA.end.y))
