extends RefCounted
## Demon Cat 3D - the shared toon kit.
##
## The main menu, the opening cutscene and Mittens himself all build their
## primitives and materials the same way, so those helpers live here instead of
## being copied into every scene: one copy to change.
##
##   const ToonKit := preload("res://toon_kit.gd")
##   var _kit := ToonKit.new()
##
##   _kit.add(room, _kit.box(30, 0.2, 20), wood, Vector3(0, -0.1, 0))
##   _kit.add_toon(self, _kit.sphere(0.6), ORANGE, Vector3(0, 0.7, 0))
##
## add() is the flat StandardMaterial3D used for room set pieces; add_toon()
## is the toon shader with an outline pass, used for the characters.
##
## Files: toon_kit.gd, toon.gdshader, outline.gdshader.

const DARK_ORANGE := Color(0.78, 0.33, 0.05)  # default tabby stripe
const CAT_RIM := Color(1.0, 0.25, 0.15)       # demonic red rim light
const MOUSE_RIM := Color(1.0, 0.92, 0.55)     # holy golden rim light
const OUTLINE_DARK := Color(0.16, 0.04, 0.02)

var _toon_shader: Shader
var _outline_shader: Shader


func _init() -> void:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	_toon_shader = load(dir.path_join("toon.gdshader"))
	_outline_shader = load(dir.path_join("outline.gdshader"))


# ------------------------------------------------------------------- meshes --

func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c


func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	return t


# ---------------------------------------------------------------- materials --

func mat(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


func add(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO,
		rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
		glow: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, glow)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Toon material, plus an outline pass by default. Options, all optional:
## rim, rim_strength, glow, glow_strength, outline (bool), outline_color,
## outline_width, stripe {axis, freq, width, wobble, ymin, color}.
func toon_mat(color: Color, o: Dictionary = {}) -> ShaderMaterial:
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


func add_toon(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO,
		rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
		o: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = toon_mat(color, o)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi
