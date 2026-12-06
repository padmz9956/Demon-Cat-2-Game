class_name SlashEffect
extends Node3D
## Demon Cat 3D - a procedural melee slash, built entirely in code.
##
## Every layer is generated here and every shader is loaded from this folder,
## so there are no textures, meshes or materials to import: drop the folder into
## a project and it works. `play(at, direction)` orients it and runs the whole
## effect; `reset()` returns it to a clean state so a pooled copy can replay.
## `play(..., mirrored)` keeps the arc in front but paints it from the other
## tip, which is how Mittens' two paws cut opposite ways.
##
## Layers:
##   1. main arc      - crescent mesh, additive shader, sweeping dissolve
##   2. trail         - a wider, slower afterimage of the same crescent
##   3. sparks        - one-shot stretched sparks along the sweep
##   4. impact        - billboarded starburst + shockwave ring
##   5. distortion    - optional screen-space heat warp (use_distortion)
##   6. light         - short OmniLight3D pop in the slash colour
##
## The crescent is built in the local XY plane, bulging along +X, so the
## effect's local +X is the attack direction and `plane_tilt_deg` rolls the
## plane around it: 0 = vertical slash, 90 = horizontal, 45 = diagonal.
##
## Files: slash_effect.gd, SlashEffect.tscn, slash_arc.gdshader,
## slash_trail.gdshader, slash_flash.gdshader, slash_distortion.gdshader,
## slash_presets.gd, slash_preview.gd, SlashPreview.tscn.

## Emitted once the effect has played out (before the node frees itself).
signal finished

const ARC_SHADER := preload("res://vfx/slash/slash_arc.gdshader")
const TRAIL_SHADER := preload("res://vfx/slash/slash_trail.gdshader")
const FLASH_SHADER := preload("res://vfx/slash/slash_flash.gdshader")
const DISTORT_SHADER := preload("res://vfx/slash/slash_distortion.gdshader")

@export_group("Colours")
@export var core_color := Color(1.0, 1.0, 1.0)
@export var edge_color := Color(0.55, 0.85, 1.0)
@export var secondary_color := Color(0.3, 0.55, 1.0)
@export_range(0.0, 8.0, 0.05) var intensity := 2.4
@export_range(0.0, 4.0, 0.05) var trail_intensity := 0.55

@export_group("Shape")
@export_range(10.0, 350.0, 1.0) var arc_angle := 150.0
@export_range(0.2, 8.0, 0.05) var arc_radius := 1.8
@export_range(0.05, 3.0, 0.01) var arc_thickness := 0.55
@export_range(8, 128, 1) var segments := 64
## Roll of the slash plane around the attack direction: 0 vertical, 90 horizontal.
@export_range(-180.0, 180.0, 1.0) var plane_tilt_deg := 0.0

@export_group("Timing")
## Total lifetime in seconds, wind-up and fade included.
@export_range(0.1, 2.0, 0.01) var duration := 0.42
## The tiny flash before the blade moves.
@export_range(0.0, 0.2, 0.005) var windup := 0.03
## How long the sweep takes. Short and fast reads best.
@export_range(0.02, 0.6, 0.005) var sweep_time := 0.1

@export_group("Layers")
@export var use_trail := true
@export var use_sparks := true
@export var use_impact := true
@export var use_light := true
@export var use_distortion := false
@export_range(0.0, 0.08, 0.005) var distortion_strength := 0.02

@export_group("Look")
@export_range(1.0, 60.0, 1.0) var noise_scale := 16.0
@export_range(0.0, 1.0, 0.05) var streak_strength := 0.55
@export_range(0.0, 0.8, 0.05) var trailing_softness := 0.25

@export_group("Variation")
@export var random_variation := true
@export_range(0.0, 45.0, 1.0) var random_tilt := 8.0
@export_range(0.0, 0.4, 0.01) var random_scale := 0.1

@export_group("Lifecycle")
## Free the node when it finishes. Off when you pool it and call reset().
@export var free_on_finish := true

var _visual: Node3D
var _arc: MeshInstance3D
var _arc_mat: ShaderMaterial
var _trail: MeshInstance3D
var _trail_mat: ShaderMaterial
var _flash: MeshInstance3D
var _flash_mat: ShaderMaterial
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _distort: MeshInstance3D
var _distort_mat: ShaderMaterial
var _sparks: GPUParticles3D
var _spark_pm: ParticleProcessMaterial
var _spark_grad: Gradient
var _light: OmniLight3D
var _tween: Tween
var _rng := RandomNumberGenerator.new()
var _active := false


func _ready() -> void:
	_rng.randomize()
	_build()
	reset()


# ------------------------------------------------------------------- public --

## Orient the slash at `at` along `direction` and play it from the start.
## `mirrored` swaps which tip leads, so the sweep cuts the other way while the
## arc still points along `direction`.
func play(at: Vector3, direction: Vector3, mirrored: bool = false) -> void:
	if _arc == null:
		return  # not in the tree yet: _ready() builds the layers
	reset()
	_place(at, direction, mirrored)
	_apply_params()

	_active = true
	visible = true

	# reset() zeroed the arc and trail; paint them back in.
	_set_arc_fade(1.0)
	_set_trail_fade(1.0)
	_set_flash_fade(0.0)
	_set_ring_fade(0.0)
	_set_distort_fade(0.0)
	_visual.scale = Vector3.ONE * 0.88

	var sweep_end := windup + sweep_time
	# Fade windows are chosen so the last track ends exactly at `duration`:
	# the trail starts earlier than the arc and therefore fades for longer.
	var fade_t := maxf(duration - windup - sweep_time, 0.04)
	var trail_fade_t := maxf(duration - windup - sweep_time * 0.7, 0.04)
	_tween = create_tween().set_parallel(true)

	# --- main arc: pop, fast sweep, short hold, fade -------------------------
	_tween.tween_property(_visual, "scale", Vector3.ONE * 1.05, sweep_end)\
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_visual, "scale", Vector3.ONE, fade_t)\
		.set_delay(sweep_end).set_trans(Tween.TRANS_SINE)
	_tween.tween_method(_set_arc_progress, 0.0, 1.0, sweep_time)\
		.set_delay(windup).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_arc_fade, 1.0, 0.0, fade_t).set_delay(sweep_end)

	# --- trail: a beat behind, fades slower ----------------------------------
	_trail.visible = use_trail
	if use_trail:
		_tween.tween_method(_set_trail_progress, 0.0, 1.0, sweep_time * 1.35)\
			.set_delay(windup + 0.02).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_trail_fade, 1.0, 0.0, trail_fade_t)\
			.set_delay(windup + sweep_time * 0.7)

	# --- impact flash and shockwave at the middle of the arc ------------------
	_flash.visible = use_impact
	_ring.visible = use_impact
	if use_impact:
		var hit_at := windup + sweep_time * 0.55
		_flash.scale = Vector3.ONE * 0.35
		_ring.scale = Vector3.ONE * 0.3
		_tween.tween_property(_flash, "scale", Vector3.ONE * 1.35, 0.1)\
			.set_delay(hit_at).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_flash_fade, 1.0, 0.0, 0.1).set_delay(hit_at)
		_tween.tween_property(_ring, "scale", Vector3.ONE * 2.1, 0.22)\
			.set_delay(hit_at).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_ring_fade, 1.0, 0.0, 0.22).set_delay(hit_at)

	# --- sparks: one burst when the blade is halfway around ------------------
	if use_sparks:
		_tween.tween_callback(_burst_sparks).set_delay(windup + sweep_time * 0.4)

	# --- optional heat distortion --------------------------------------------
	_distort.visible = use_distortion
	if use_distortion:
		_set_distort_fade(0.0)
		_tween.tween_method(_set_distort_fade, 0.0, 1.0, sweep_time).set_delay(windup)
		_tween.tween_method(_set_distort_fade, 1.0, 0.0, fade_t)\
			.set_delay(sweep_end)

	# --- light pop ------------------------------------------------------------
	if use_light:
		_light.light_energy = intensity * 1.2
		_tween.tween_property(_light, "light_energy", 0.0, 0.16).set_delay(windup)
	else:
		_light.light_energy = 0.0

	_tween.chain().tween_callback(_on_finished)


## Back to a clean, invisible state. Safe to call at any time, on a pooled node.
func reset() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_active = false
	visible = false
	scale = Vector3.ONE
	if _visual != null:
		_visual.scale = Vector3.ONE
	if _sparks != null:
		_sparks.emitting = false
	if _light != null:
		_light.light_energy = 0.0
	for layer in [_flash, _ring, _distort]:
		if layer != null:
			layer.visible = false
	_set_arc_progress(0.0)
	_set_arc_fade(0.0)
	_set_trail_progress(0.0)
	_set_trail_fade(0.0)


## Rebuild the meshes after changing the shape exports at runtime.
func rebuild() -> void:
	if _arc == null:
		return
	_arc.mesh = _build_arc_mesh(arc_angle, arc_radius, arc_thickness)
	_trail.mesh = _build_arc_mesh(arc_angle * 1.05, arc_radius * 1.06, arc_thickness * 1.5)

	var hit := Vector3(arc_radius * 0.9, 0.0, 0.0)
	_flash.position = hit
	_ring.position = hit + Vector3(0.0, 0.0, 0.02)
	_distort.position = hit
	_sparks.position = hit
	_light.position = hit

	var face := maxf(arc_radius * 0.9, 0.6)
	(_flash.mesh as QuadMesh).size = Vector2(face, face)
	(_ring.mesh as QuadMesh).size = Vector2(face * 1.6, face * 1.6)
	(_distort.mesh as QuadMesh).size = Vector2(arc_radius * 2.0, arc_radius * 2.0)
	_light.omni_range = arc_radius * 2.4


## Whether the effect is currently playing (a finished or reset one is idle).
func is_playing() -> bool:
	return _active


# ------------------------------------------------------------------ set-up --

func _build() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_arc_mat = ShaderMaterial.new()
	_arc_mat.shader = ARC_SHADER
	_arc = _make_layer("Arc", _arc_mat)
	_visual.add_child(_arc)

	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = TRAIL_SHADER
	_trail = _make_layer("Trail", _trail_mat)
	_visual.add_child(_trail)

	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = FLASH_SHADER
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = FLASH_SHADER
	_ring_mat.set_shader_parameter("ring", 1.0)
	_flash = _make_quad("Impact", _flash_mat)
	_ring = _make_quad("Shockwave", _ring_mat)
	add_child(_flash)
	add_child(_ring)

	_distort_mat = ShaderMaterial.new()
	_distort_mat.shader = DISTORT_SHADER
	_distort = _make_quad("Distortion", _distort_mat)
	_distort.extra_cull_margin = 4.0  # a screen-wide quad is culled early
	add_child(_distort)

	_build_sparks()

	_light = OmniLight3D.new()
	_light.name = "Flash"
	_light.light_color = edge_color
	_light.shadow_enabled = false
	_light.light_energy = 0.0
	add_child(_light)

	rebuild()


func _make_layer(node_name: String, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	return mi


## A billboarded quad: rebuild() sizes it, the shader gives it its look.
func _make_quad(node_name: String, mat: ShaderMaterial) -> MeshInstance3D:
	var mi := _make_layer(node_name, mat)
	mi.mesh = QuadMesh.new()
	return mi


func _build_sparks() -> void:
	_sparks = GPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 48
	_sparks.lifetime = 0.3  # short enough to die before the effect frees
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.local_coords = false  # sparks keep flying after the effect ends
	_sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY

	_spark_pm = ParticleProcessMaterial.new()
	_spark_pm.direction = Vector3(1.0, 0.0, 0.0)  # along the sweep
	_spark_pm.spread = 30.0
	_spark_pm.initial_velocity_min = 5.0
	_spark_pm.initial_velocity_max = 11.0
	_spark_pm.gravity = Vector3(0.0, -9.0, 0.0)
	_spark_pm.damping_min = 2.0
	_spark_pm.damping_max = 4.0
	_spark_pm.scale_min = 0.6
	_spark_pm.scale_max = 1.4
	_spark_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_spark_pm.emission_sphere_radius = 0.35

	_spark_grad = Gradient.new()
	_spark_grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	_spark_grad.colors = PackedColorArray([core_color, edge_color, Color(edge_color, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = _spark_grad
	_spark_pm.color_ramp = ramp

	_sparks.process_material = _spark_pm

	var spark := QuadMesh.new()
	spark.size = Vector2(0.035, 0.16)  # thin and long: stretched by the align mode
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	spark.material = spark_mat
	_sparks.draw_pass_1 = spark

	add_child(_sparks)


## The crescent: `segments` quads along an arc of `angle` degrees, thickest in
## the middle, tapering to nothing at both tips. UV.x runs along the sweep and
## UV.y across the blade, which is exactly what the shaders expect.
func _build_arc_mesh(angle_deg: float, radius: float, thickness: float) -> ArrayMesh:
	var half := deg_to_rad(angle_deg) * 0.5
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.resize((segments + 1) * 2)
	normals.resize((segments + 1) * 2)
	uvs.resize((segments + 1) * 2)

	for i in segments + 1:
		var u := float(i) / float(segments)
		var angle := lerpf(-half, half, u)
		var dir := Vector3(cos(angle), sin(angle), 0.0)
		var tip := pow(sin(PI * u), 0.65)  # pinches the crescent at both ends
		var half_thick := thickness * 0.5 * tip
		var at := i * 2
		verts[at] = dir * (radius - half_thick)
		verts[at + 1] = dir * (radius + half_thick)
		normals[at] = Vector3.BACK
		normals[at + 1] = Vector3.BACK
		uvs[at] = Vector2(u, 0.0)
		uvs[at + 1] = Vector2(u, 1.0)

	indices.resize(segments * 6)
	for i in segments:
		var v := i * 2
		var k := i * 6
		indices[k] = v
		indices[k + 1] = v + 1
		indices[k + 2] = v + 2
		indices[k + 3] = v + 1
		indices[k + 4] = v + 3
		indices[k + 5] = v + 2

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Place and turn the effect: local +X is the attack direction, local +Y is up,
## then plane_tilt_deg rolls the crescent around that direction.
func _place(at: Vector3, direction: Vector3, mirrored: bool) -> void:
	var fwd := direction
	if fwd.is_zero_approx():
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()

	global_position = at
	var up := Vector3.UP
	if absf(fwd.dot(up)) > 0.98:
		up = Vector3.FORWARD
	var side := fwd.cross(up).normalized()
	var flat_up := side.cross(fwd).normalized()
	basis = Basis(fwd, flat_up, side)

	# Half a turn about the attack axis keeps the crescent in front - it is
	# symmetric about that axis - while swapping which tip leads, so `progress`
	# paints it from the other side.
	var tilt := plane_tilt_deg + (180.0 if mirrored else 0.0)
	rotate_object_local(Vector3.RIGHT, deg_to_rad(tilt))

	# reset() left him at scale one; variation only ever replaces that.
	if random_variation:
		rotate_object_local(Vector3.RIGHT, deg_to_rad(_rng.randf_range(-random_tilt, random_tilt)))
		scale = Vector3.ONE * _rng.randf_range(1.0 - random_scale, 1.0 + random_scale)


## Push the current exports into the materials. Called on every play, so a
## pooled effect can change palette between uses.
func _apply_params() -> void:
	_arc_mat.set_shader_parameter("core_color", core_color)
	_arc_mat.set_shader_parameter("edge_color", edge_color)
	_arc_mat.set_shader_parameter("intensity", intensity)
	_arc_mat.set_shader_parameter("noise_scale", noise_scale)
	_arc_mat.set_shader_parameter("streak_strength", streak_strength)
	_arc_mat.set_shader_parameter("trailing_softness", trailing_softness)

	_trail_mat.set_shader_parameter("color", secondary_color)
	_trail_mat.set_shader_parameter("intensity", trail_intensity)

	_flash_mat.set_shader_parameter("color", core_color)
	_flash_mat.set_shader_parameter("intensity", intensity)
	_ring_mat.set_shader_parameter("color", secondary_color)
	_ring_mat.set_shader_parameter("intensity", intensity * 0.8)
	_distort_mat.set_shader_parameter("strength", distortion_strength)

	_light.light_color = edge_color
	_light.light_energy = 0.0

	_spark_grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	_spark_grad.colors = PackedColorArray([
		core_color, edge_color,
		Color(edge_color.r, edge_color.g, edge_color.b, 0.0)])


# ------------------------------------------------------------------ layers --

func _set_arc_progress(value: float) -> void:
	_arc_mat.set_shader_parameter("progress", value)


func _set_arc_fade(value: float) -> void:
	_arc_mat.set_shader_parameter("fade", value)


func _set_trail_progress(value: float) -> void:
	_trail_mat.set_shader_parameter("progress", value)


func _set_trail_fade(value: float) -> void:
	_trail_mat.set_shader_parameter("fade", value)


func _set_flash_fade(value: float) -> void:
	_flash_mat.set_shader_parameter("fade", value)


func _set_ring_fade(value: float) -> void:
	_ring_mat.set_shader_parameter("fade", value)


func _set_distort_fade(value: float) -> void:
	_distort_mat.set_shader_parameter("fade", value)
	_distort_mat.set_shader_parameter("progress", value)


func _burst_sparks() -> void:
	# One-shot particles only emit once `emitting` is on again (reset() turns
	# it off), and restart() is what re-arms an already-finished burst.
	_sparks.emitting = true
	_sparks.restart()


func _on_finished() -> void:
	_active = false
	visible = false
	finished.emit()
	if free_on_finish:
		queue_free()
