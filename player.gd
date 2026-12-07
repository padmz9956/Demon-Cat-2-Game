class_name Player
extends CharacterBody3D
## Demon Cat 3D - the playable cat.
##
## Mittens walks on his hind legs: mittens.gd hands out the hip, shoulder and
## tail pivots, so this swings the legs for the walk cycle and swings an arm
## for the claw strike. The model is the very same mittens.tscn the main menu
## and the cutscene use.
##
## The claw strike is the unarmed default: it sweeps a box hitbox that reaches
## well past his arms and draws a slash across exactly that reach, so the
## arc you see is the volume that hit.
##
## Controls come from input_actions.gd, keyboard and Xbox-style pad:
##   Move     Left stick          W A S D
##   Camera   Right stick         Arrow keys
##   Jump     A                   Space    (again in the air = double jump)
##   Attack   X                   X
##   Interact Y                   E
##
## The jump, double jump and strike are sent as signals; the look and move
## lines read has_looked() and has_walked() back instead, because turning
## and walking are continuous.
##
## A hunting mouse's bite calls take_damage(): the cat emits `hurt` (game.gd
## spends the heart), is shoved away from the bite and blinks for a moment,
## and bites that land inside that blink cost nothing.
##
## Files: player.gd, player.tscn, mittens.gd, mittens.tscn, input_actions.gd,
## slash_sfx.gd (the synthesised swipe) and vfx/slash/ (the procedural claw arc
## and its presets).

signal jumped
signal double_jumped
signal attacked
## Something in the enemy group was inside the claw strike.
signal struck(target: Node3D)
## A bite got through: game.gd owes the player one heart.
signal hurt

const SPEED := 6.0
const GROUND_ACCEL := 40.0
const AIR_ACCEL := 12.0
const GRAVITY := 26.0
const JUMP_SPEED := 8.4
const DOUBLE_JUMP_SPEED := 7.8
const TURN_SPEED := 12.0

# A bite: how far it shoves him and how long he cannot be bitten again.
const HURT_INVULN := 1.4
const HURT_KNOCKBACK := 3.5

# The claw strike: a box in front of him, longer than his arms. The slash mesh
# is drawn to this length, so what you see is what can be hit.
const CLAW_REACH := 1.8   # metres from the cat's centre; his arms stop at ~0.7
const CLAW_WIDTH := 1.4
const CLAW_HEIGHT := 1.2
const CLAW_Y := 0.9       # the height the paw swings at, in the cat's own space
const ENEMY_GROUP := &"enemy"

# The strike draws the procedural slash from vfx/slash/ - one instance, reused.
const SLASH_SCENE := preload("res://vfx/slash/SlashEffect.tscn")
const SlashPresets := preload("res://vfx/slash/slash_presets.gd")
const SLASH_SFX := preload("res://slash_sfx.gd")

const CAM_DISTANCE := 6.2
const CAM_HEIGHT := 1.5
const CAM_SPEED := 110.0   # degrees a second at full stick
const CAM_PITCH_MIN := -25.0
const CAM_PITCH_MAX := 60.0
const CAM_MARGIN := 0.25   # how far off the wall the camera stops

const MODEL_Y := -1.1       # the capsule centre down to the cat's feet
const WALKED_FOR := 1.0     # metres before the tutorial hears "walked"
const LOOKED_FOR := 25.0    # degrees of camera turn before the tutorial signs off

var _yaw := 180.0
var _pitch := 16.0
var _time := 0.0
var _walk_phase := 0.0
var _air_jumps := 0
var _attacking := false
var _strike_side := 0
var _walked := 0.0
var _looked := 0.0  # degrees the player has turned the camera
var _hurt_time := 0.0  # seconds of bite invulnerability left
var _claw_shape: BoxShape3D
var _slash: SlashEffect
var _slash_sfx: AudioStreamPlayer

@onready var _mittens: Mittens = $Mittens
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	# The camera is its own node in world space: it never inherits the body's
	# rotation, so turning the cat never spins the view.
	_camera.top_level = true
	_mittens.rotation.y = deg_to_rad(180.0)
	# The only scene that shows the arms, so the menu and cutscene look as before.
	_mittens.arm_l.visible = true
	_mittens.arm_r.visible = true
	_claw_shape = BoxShape3D.new()
	_claw_shape.size = Vector3(CLAW_WIDTH, CLAW_HEIGHT, CLAW_REACH)
	_build_slash()
	_slash_sfx = SLASH_SFX.make_player()
	add_child(_slash_sfx)
	_place_camera(false)  # no physics query before the first frame


func _physics_process(delta: float) -> void:
	_time += delta
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	_turn_camera(delta)
	_move(delta)
	_animate(delta)
	_place_camera()


# ------------------------------------------------------------------- camera --

func _turn_camera(delta: float) -> void:
	var look := Vector2(
		Input.get_axis("look_left", "look_right"),
		Input.get_axis("look_up", "look_down"))
	var yaw_step := look.x * CAM_SPEED * delta
	var pitch_step := look.y * CAM_SPEED * delta
	_yaw -= yaw_step
	_pitch = clampf(_pitch - pitch_step, CAM_PITCH_MIN, CAM_PITCH_MAX)
	_looked += absf(yaw_step) + absf(pitch_step)


## Puts the camera behind the cat. With `collide` (the default), a wall
## between the two pulls it in, so a corner shows the room rather than the
## far side of the wall.
func _place_camera(collide: bool = true) -> void:
	var focus := global_position + Vector3(0, CAM_HEIGHT, 0)
	var offset := Vector3(0, 0, -CAM_DISTANCE)
	offset = offset.rotated(Vector3.RIGHT, deg_to_rad(_pitch))
	offset = offset.rotated(Vector3.UP, deg_to_rad(_yaw))
	var target := focus + offset
	if target.y < 0.5:
		target.y = 0.5  # keep the camera out of the floor before the cast

	if collide:
		var query := PhysicsRayQueryParameters3D.create(focus, target)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var wall: Vector3 = hit["position"]
			target = wall + (focus - wall).normalized() * minf(CAM_MARGIN, focus.distance_to(wall))

	_camera.global_position = target
	_camera.look_at(focus)


# ---------------------------------------------------------------- movement --

func _move(delta: float) -> void:
	# Move relative to where the camera looks, so W always walks into the room.
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw := deg_to_rad(_yaw)
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := forward.cross(Vector3.UP)
	var dir := right * input.x - forward * input.y
	var target := dir * SPEED
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	if Input.is_action_just_pressed("jump"):
		_jump()

	if Input.is_action_just_pressed("attack") and not _attacking:
		_attack()

	move_and_slide()

	if is_on_floor():
		_air_jumps = 0
		if input != Vector2.ZERO:
			_walked += Vector2(velocity.x, velocity.z).length() * delta


## Whether he has walked far enough for the tutorial's move line.
func has_walked() -> bool:
	return _walked > WALKED_FOR


## Whether he has turned the camera far enough for the tutorial's look line.
func has_looked() -> bool:
	return _looked > LOOKED_FOR


## A mouse got its teeth in: shove the cat away from it, blink, and let game.gd
## take the heart. Ignores everything that lands during the blink.
func take_damage(from: Vector3) -> void:
	if _hurt_time > 0.0:
		return
	_hurt_time = HURT_INVULN
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		velocity += away.normalized() * HURT_KNOCKBACK
	hurt.emit()


func _jump() -> void:
	if is_on_floor():
		velocity.y = JUMP_SPEED
		jumped.emit()
	elif _air_jumps < 1:
		# One extra jump in the air: tap A (or Space) again.
		velocity.y = DOUBLE_JUMP_SPEED
		_air_jumps = 1
		jumped.emit()
		double_jumped.emit()


func _attack() -> void:
	_attacking = true
	_strike_side = 1 - _strike_side  # alternate the paws
	var arm: Node3D = _mittens.arm_r if _strike_side == 0 else _mittens.arm_l
	var tw := create_tween()
	tw.tween_property(arm, "rotation_degrees:x", -115.0, 0.12)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_strike)  # the hit lands as the paw reaches full swing
	tw.tween_property(arm, "rotation_degrees:x", 25.0, 0.1)
	tw.tween_property(arm, "rotation_degrees:x", 0.0, 0.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(_on_strike_finished)
	attacked.emit()


func _on_strike_finished() -> void:
	_attacking = false


# --------------------------------------------------------------- claw strike --

## The moment the paw is out: draw the slash, sweep the claw box, and let the
## swipe be heard.
func _strike() -> void:
	# In front of him, along the same +Z the claw box sweeps; the left paw
	# mirrors the sweep so the two swings cut opposite ways.
	_slash.play(_mittens.to_global(Vector3(0.0, CLAW_Y, 0.35)),
		_mittens.global_basis.z.normalized(), _strike_side != 0)
	SLASH_SFX.play(_slash_sfx)
	for target in _claw_targets():
		struck.emit(target)


## Everything of the enemy group inside the strike box, out to CLAW_REACH.
func _claw_targets() -> Array[Node3D]:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _claw_shape
	query.transform = Transform3D(_mittens.global_basis.orthonormalized(),
		_mittens.to_global(Vector3(0, CLAW_Y, CLAW_REACH * 0.5)))
	query.collide_with_areas = true
	query.exclude = [get_rid()]

	var found: Array[Node3D] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := hit.get("collider") as Node3D
		if body != null and body.is_in_group(ENEMY_GROUP) and not found.has(body):
			found.append(body)
	return found


# -------------------------------------------------------------------- slash --

## One arc, built once and replayed: a swing allocates nothing and no node is
## freed in the middle of a combo.
func _build_slash() -> void:
	_slash = SLASH_SCENE.instantiate()
	_slash.name = "ClawSlash"
	_slash.free_on_finish = false  # reused on every strike, never freed
	SlashPresets.apply(_slash, SlashPresets.claw())
	add_child(_slash)
	# Its own world space: the arc stays where it was swung, even if the cat
	# keeps sliding forward underneath it.
	_slash.top_level = true


# --------------------------------------------------------------- animation --

func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var gait := clampf(speed / SPEED, 0.0, 1.0)
	var airborne := not is_on_floor()
	var walking := not airborne and speed > 0.4
	var blend := clampf(delta * 18.0, 0.0, 1.0)

	if walking:
		_walk_phase += delta * (4.0 + speed * 1.1)

	# Hind legs swing from the hips, opposite each other; in the air they tuck.
	var swing := sin(_walk_phase) * 0.62 * gait
	var leg_l := -0.55 if airborne else swing
	var leg_r := 0.35 if airborne else -swing
	_mittens.leg_l.rotation.x = lerpf(_mittens.leg_l.rotation.x, leg_l, blend)
	_mittens.leg_r.rotation.x = lerpf(_mittens.leg_r.rotation.x, leg_r, blend)

	# The arms swing with the walk; a claw strike takes them over.
	if not _attacking:
		var arm_l := -0.45 if airborne else -swing * 0.55
		var arm_r := -0.45 if airborne else swing * 0.55
		_mittens.arm_l.rotation.x = lerpf(_mittens.arm_l.rotation.x, arm_l, blend)
		_mittens.arm_r.rotation.x = lerpf(_mittens.arm_r.rotation.x, arm_r, blend)

	# Turn to face the way he walks.
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	if planar.length() > 0.3:
		var want := atan2(planar.x, planar.z)
		_mittens.rotation.y = lerp_angle(_mittens.rotation.y, want,
			clampf(delta * TURN_SPEED, 0.0, 1.0))

	# A little bob with each step, plus breathing.
	var bob := absf(sin(_walk_phase)) * 0.07 * gait if walking else 0.0
	_mittens.position.y = MODEL_Y + bob
	_mittens.scale.y = 1.0 + sin(_time * 1.6) * 0.01
	_mittens.rotation.z = sin(_walk_phase) * 0.05 if walking else 0.0

	# The tail sways behind him.
	for i in _mittens.tail_segments.size():
		_mittens.tail_segments[i].rotation.z = sin(_time * 3.0 + i * 0.55) * (0.15 + i * 0.02)

	# Blink while the bite is fresh: the invulnerability is visible, not hidden.
	_mittens.visible = _hurt_time <= 0.0 or int(_hurt_time * 14.0) % 2 == 0
