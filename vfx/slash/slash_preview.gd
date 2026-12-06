extends Node3D
## Demon Cat 3D - slash effect preview stage.
##
## This is the tuning scene for the slash the game actually uses: player.gd
## keeps one SlashEffect and replays it on every claw strike. Open
## SlashPreview.tscn and press F6 (or it autoplays on its own). It builds a small
## lit arena, a stand-in for the cat and a target, then fires the effect every
## second or so, cycling Claw / Fire / Ice / Shadow and the three slash planes:
## horizontal (tilt 90), vertical (tilt 0) and diagonal (tilt 45).
##
## Controls: Space or left click = slash, 1-4 = preset, Tab = auto on/off,
## T = cycle the slash plane.

const PRESETS := preload("res://vfx/slash/slash_presets.gd")

const TILTS: Array[float] = [90.0, 0.0, 45.0]  # horizontal, vertical, diagonal
const AUTO_INTERVAL := 1.2

var _preset := 0
var _tilt := 0
var _auto := true
var _clock := 0.4
var _player: Node3D
var _label: Label


func _ready() -> void:
	_build_stage()
	_build_player()
	_build_hud()


func _process(delta: float) -> void:
	if not _auto:
		return
	_clock -= delta
	if _clock <= 0.0:
		_clock = AUTO_INTERVAL
		_tilt = (_tilt + 1) % TILTS.size()
		_fire()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_select(0)
			KEY_2:
				_select(1)
			KEY_3:
				_select(2)
			KEY_4:
				_select(3)
			KEY_TAB:
				_auto = not _auto
				_clock = AUTO_INTERVAL
				_update_label()
			KEY_T:
				_tilt = (_tilt + 1) % TILTS.size()
				_update_label()
			KEY_SPACE:
				_fire()
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_fire()


func _select(index: int) -> void:
	_preset = index
	_update_label()


## One slash from the stand-in cat, in front of him.
func _fire() -> void:
	var preset := PRESETS.by_name(PRESETS.NAMES[_preset])
	preset["plane_tilt_deg"] = TILTS[_tilt]
	var at: Vector3 = _player.global_position + Vector3(0.0, 1.15, 0.0)
	var direction := Vector3(0.25, 0.0, -1.0).normalized()
	PRESETS.spawn(self, at, direction, preset)


# -------------------------------------------------------------------- stage --

func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.035, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.9)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true  # additive slashes want a little bloom
	env.glow_intensity = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var camera := Camera3D.new()
	camera.position = Vector3(4.4, 2.8, 5.4)
	camera.fov = 45.0
	camera.current = true
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.0, -0.4))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 38.0, 0.0)
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	add_child(sun)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-3.0, 2.4, -1.0)
	rim.light_color = Color(0.5, 0.7, 1.0)
	rim.light_energy = 3.0
	rim.omni_range = 12.0
	add_child(rim)

	# Floor and a couple of blocks, so the arc has depth to read against.
	_add_box(Vector3(0, -0.1, 0), Vector3(26, 0.2, 26), Color(0.13, 0.13, 0.16))
	_add_box(Vector3(0, 0.6, -4.2), Vector3(3.2, 1.2, 0.6), Color(0.2, 0.19, 0.24))
	_add_box(Vector3(-3.4, 1.1, -2.6), Vector3(1.1, 2.2, 1.1), Color(0.24, 0.22, 0.28))
	_add_box(Vector3(3.6, 0.8, -1.4), Vector3(1.1, 1.6, 1.1), Color(0.22, 0.2, 0.3))

	# The target the slash swings at, just inside the default reach.
	var target := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.45
	capsule.height = 1.6
	target.mesh = capsule
	var target_mat := StandardMaterial3D.new()
	target_mat.albedo_color = Color(0.55, 0.2, 0.18)
	target_mat.roughness = 0.85
	target.material_override = target_mat
	target.position = Vector3(0.35, 0.8, -1.9)
	add_child(target)


func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _build_player() -> void:
	_player = Node3D.new()
	_player.position = Vector3.ZERO
	add_child(_player)

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.5
	body.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.55, 0.2)
	mat.roughness = 0.7
	body.material_override = mat
	body.position = Vector3(0.0, 0.95, 0.0)
	_player.add_child(body)

	# A nose, so the facing is obvious: he attacks toward -Z.
	var nose := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.34
	nose.mesh = cone
	nose.material_override = mat
	nose.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	nose.position = Vector3(0.0, 1.2, -0.5)
	_player.add_child(nose)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	add_child(layer)
	_label = Label.new()
	_label.name = "Hint"
	_label.position = Vector2(24, 20)
	_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_label)
	_update_label()


func _update_label() -> void:
	var auto_text := "on" if _auto else "off"
	_label.text = "%s slash   plane: %s   auto: %s\nSpace/Click slash   1-4 preset   Tab auto   T plane" % [
		PRESETS.NAMES[_preset], _plane_name(), auto_text]


func _plane_name() -> String:
	match _tilt:
		0:
			return "vertical"
		1:
			return "horizontal"
		_:
			return "diagonal"
