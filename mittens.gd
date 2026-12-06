extends Node3D
## Mittens, the demon cat: a devilish orange tabby built from primitive meshes.
##
## He lives in his own scene so the main menu and the cutscenes show the exact
## same cat. The main menu adds him at (0, CAT_Y, 0.3) turned -10 degrees and
## wags tail_segments; the cutscene sets his own transform and sits him up.
## Both breathe by scaling him on y.
##
## Files: mittens.gd, mittens.tscn, toon.gdshader, outline.gdshader.

const ORANGE := Color(1.0, 0.58, 0.12)
const DARK_ORANGE := Color(0.78, 0.33, 0.05)
const CREAM := Color(1.0, 0.92, 0.78)
const GOLD := Color(1.0, 0.78, 0.2)
const CAT_RIM := Color(1.0, 0.25, 0.15)      # demonic red rim light
const MOUSE_RIM := Color(1.0, 0.92, 0.55)    # holy golden rim light
const OUTLINE_DARK := Color(0.16, 0.04, 0.02)
const GLOW_EYES := 1.1
const GLOW_SPARKLE := 1.5

## The five chained tail segments, so a scene can wag them like a wave.
var tail_segments: Array[Node3D] = []

var _toon_shader: Shader
var _outline_shader: Shader


func _ready() -> void:
	_load_shaders()
	_build()


func _build() -> void:
	var black := Color(0.06, 0.03, 0.03)
	var pink := Color(1.0, 0.6, 0.65)
	var red := Color(0.85, 0.1, 0.1)

	# Option presets.
	var mid := {"outline_width": 3.0}
	var small := {"outline_width": 2.0}
	var plain := {"outline": false, "rim_strength": 0.0}

	var body_stripes := {"axis": Vector3(0, 0, 1), "freq": 4.2, "width": 0.38, "wobble": 0.35, "ymin": -0.25}
	var haunch_stripes := {"axis": Vector3(0, 0, 1), "freq": 5.0, "width": 0.36, "wobble": 0.3}
	var leg_rings := {"axis": Vector3(0, 1, 0), "freq": 5.5, "width": 0.28, "wobble": 0.1}
	var head_stripes := {"axis": Vector3(1, 0, 0), "freq": 7.0, "width": 0.22, "wobble": 0.5, "ymin": 0.1}
	var tail_rings := {"axis": Vector3(0, 1, 0), "freq": 4.5, "width": 0.3, "wobble": 0.0}

	# --- Body, chest patch and chest fluff -----------------------------------
	_add_toon(self, _sphere(0.6), ORANGE, Vector3(0, 0.7, 0), Vector3.ZERO,
		Vector3(1.0, 1.15, 0.9), {"outline_width": 4.0, "stripe": body_stripes})
	_add_toon(self, _sphere(0.45), CREAM, Vector3(0, 0.65, 0.42), Vector3.ZERO,
		Vector3(0.8, 1.0, 0.45), small)
	for k in 3:
		_add_toon(self, _cyl(0.0, 0.09, 0.2), CREAM, Vector3((k - 1) * 0.12, 0.97 - (k % 2) * 0.05, 0.5),
			Vector3(180, 0, (k - 1) * 10), Vector3.ONE, small)

	# --- Legs, haunches, paws and toes -----------------------------------------
	for side in [-1, 1]:
		_add_toon(self, _sphere(0.35), ORANGE, Vector3(side * 0.5, 0.33, 0.0), Vector3.ZERO,
			Vector3(0.8, 1.0, 1.2), {"outline_width": 3.0, "stripe": haunch_stripes})
		_add_toon(self, _sphere(0.16), CREAM, Vector3(side * 0.5, 0.09, 0.38), Vector3.ZERO,
			Vector3(0.8, 0.6, 1.4), small)
		_add_toon(self, _capsule(0.13, 0.6), ORANGE, Vector3(side * 0.22, 0.3, 0.5), Vector3.ZERO,
			Vector3.ONE, {"outline_width": 3.0, "stripe": leg_rings})
		_add_toon(self, _sphere(0.16), CREAM, Vector3(side * 0.22, 0.1, 0.55), Vector3.ZERO,
			Vector3(1.0, 0.7, 1.2), mid)
		for t in 3:
			_add_toon(self, _sphere(0.045), CREAM.darkened(0.05),
				Vector3(side * 0.22 + (t - 1) * 0.075, 0.075, 0.71), Vector3.ZERO, Vector3.ONE,
				{"outline_width": 1.5})

	# --- Head ------------------------------------------------------------------
	_add_toon(self, _sphere(0.45), ORANGE, Vector3(0, 1.55, 0.15), Vector3.ZERO,
		Vector3(1.15, 1.0, 1.0), {"outline_width": 4.0, "stripe": head_stripes})

	# Muzzle puffs, chin, nose and a little grin.
	for side in [-1, 1]:
		_add_toon(self, _sphere(0.13), CREAM, Vector3(side * 0.09, 1.44, 0.5), Vector3.ZERO,
			Vector3(1.0, 0.85, 0.9), small)
	_add_toon(self, _sphere(0.1), CREAM, Vector3(0, 1.31, 0.5), Vector3.ZERO, Vector3.ONE, small)
	_add_toon(self, _sphere(0.05), pink, Vector3(0, 1.51, 0.61), Vector3.ZERO,
		Vector3(1.2, 0.8, 0.8), {"outline_width": 1.5})
	_add_toon(self, _box(0.02, 0.05, 0.02), black, Vector3(0, 1.47, 0.625), Vector3.ZERO, Vector3.ONE, plain)

	for side in [-1, 1]:
		# Ears: orange outer, pink inner, dark tip.
		_add_toon(self, _cyl(0.0, 0.17, 0.38), ORANGE, Vector3(side * 0.33, 2.05, 0.0),
			Vector3(0, 0, -side * 18), Vector3.ONE, mid)
		_add_toon(self, _cyl(0.0, 0.1, 0.28), pink, Vector3(side * 0.33, 2.03, 0.07),
			Vector3(0, 0, -side * 18), Vector3.ONE, plain)
		_add_toon(self, _cyl(0.0, 0.055, 0.1), DARK_ORANGE.darkened(0.3), Vector3(side * 0.385, 2.2, 0.0),
			Vector3(0, 0, -side * 18), Vector3.ONE, plain)

		# Horns.
		_add_toon(self, _cyl(0.0, 0.07, 0.36), red, Vector3(side * 0.14, 2.1, 0.22),
			Vector3(-8, 0, -side * 10), Vector3.ONE, small)

		# Cheek fluff.
		for k in 3:
			_add_toon(self, _cyl(0.0, 0.07, 0.16), CREAM,
				Vector3(side * 0.5, 1.5 - k * 0.07, 0.3 + k * 0.04), Vector3(0, 0, -side * (95 + k * 12)),
				Vector3.ONE, {"outline_width": 1.5})

		# Glowing slit-pupil eyes, angry lids, highlights.
		_add_toon(self, _sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(side * 0.19, 1.64, 0.56), Vector3.ZERO,
			Vector3(1.0, 1.1, 0.6),
			{"glow": Color(1.0, 0.85, 0.1), "glow_strength": GLOW_EYES, "rim_strength": 0.0, "outline_width": 2.0})
		_add_toon(self, _sphere(0.08), black, Vector3(side * 0.19, 1.64, 0.62), Vector3.ZERO,
			Vector3(0.25, 1.0, 0.3), plain)
		_add_toon(self, _sphere(0.03), Color.WHITE, Vector3(side * 0.19 - 0.035, 1.68, 0.64), Vector3.ZERO,
			Vector3.ONE, {"outline": false, "rim_strength": 0.0, "glow": Color.WHITE, "glow_strength": GLOW_SPARKLE})
		_add_toon(self, _sphere(0.11), ORANGE, Vector3(side * 0.19, 1.71, 0.565), Vector3(0, 0, side * 22),
			Vector3(1.15, 0.55, 0.7), small)

		# Fangs and whiskers.
		_add_toon(self, _cyl(0.03, 0.0, 0.11), Color.WHITE, Vector3(side * 0.07, 1.385, 0.62),
			Vector3.ZERO, Vector3.ONE, plain)
		_add_toon(self, _box(0.08, 0.02, 0.02), black, Vector3(side * 0.05, 1.435, 0.625),
			Vector3(0, 0, side * 25), Vector3.ONE, plain)
		for i in 3:
			_add_toon(self, _box(0.45, 0.012, 0.012), Color.WHITE,
				Vector3(side * 0.45, 1.45 + i * 0.05, 0.5), Vector3(0, 0, side * (i - 1) * 10),
				Vector3.ONE, plain)

	# --- Spiked collar with a gold tag ----------------------------------------
	var collar_c := Vector3(0, 1.22, 0.15)
	_add_toon(self, _torus(0.36, 0.44), red.darkened(0.2), collar_c, Vector3.ZERO, Vector3.ONE, small)
	for a in [-50, -25, 0, 25, 50]:
		var ang := deg_to_rad(a)
		var d := Vector3(sin(ang), 0.0, cos(ang))
		var spike := _add_toon(self, _cyl(0.0, 0.04, 0.14), GOLD, collar_c + d * 0.42,
			Vector3.ZERO, Vector3.ONE, {"outline_width": 1.5, "rim": MOUSE_RIM})
		spike.basis = Basis(Vector3(d.z, 0.0, -d.x), PI / 2.0)
	_add_toon(self, _cyl(0.09, 0.09, 0.025), GOLD, Vector3(0, 1.08, 0.6), Vector3(90, 0, 0),
		Vector3.ONE, {"outline_width": 1.5, "rim": MOUSE_RIM})

	# --- Tail: five chained segments so it wiggles like a wave -----------------
	var root := Node3D.new()
	root.position = Vector3(0.45, 0.25, -0.35)
	add_child(root)
	var seg_len := 0.3
	var parent_seg: Node3D = root
	for i in 5:
		var seg := Node3D.new()
		seg.position = Vector3(0, seg_len if i > 0 else 0.0, 0)
		parent_seg.add_child(seg)
		var r := 0.105 - i * 0.008
		_add_toon(seg, _capsule(r, seg_len + r * 1.6), ORANGE, Vector3(0, seg_len / 2.0, 0),
			Vector3.ZERO, Vector3.ONE, {"outline_width": 3.0, "stripe": tail_rings})
		tail_segments.append(seg)
		parent_seg = seg
	# Devil-arrow tip on the last segment.
	_add_toon(parent_seg, _cyl(0.17, 0.17, 0.03), red, Vector3(0, 0.36, 0), Vector3.ZERO, Vector3.ONE, small)
	_add_toon(parent_seg, _cyl(0.0, 0.15, 0.3), red, Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, small)


# -------------------------------------------------------------- mesh builders --

func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	return t


func _load_shaders() -> void:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	_toon_shader = load(dir.path_join("toon.gdshader"))
	_outline_shader = load(dir.path_join("outline.gdshader"))


func _toon_mat(color: Color, o: Dictionary = {}) -> ShaderMaterial:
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


func _add_toon(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3,
		rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
		o: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _toon_mat(color, o)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi
