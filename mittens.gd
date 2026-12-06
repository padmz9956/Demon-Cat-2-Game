class_name Mittens
extends Node3D
## Mittens, the demon cat: a devilish orange tabby built from primitive meshes.
##
## He lives in his own scene so the main menu and the cutscenes show the exact
## same cat. Scenes type him as `Mittens` and read `tail_segments` directly:
## the main menu adds him at (0, CAT_Y, 0.3) turned -10 degrees and wags the
## segments; the cutscene sets his own transform and sits him up.
## Both breathe by scaling him on y. A level can also swing `leg_l`, `leg_r`,
## `arm_l` and `arm_r`: the legs walk him on his hind legs, and an arm swings
## a paw with three claws for his attack. The arms start hidden, so the menu
## and the cutscene look exactly as they did before; player.gd shows them.
##
## Those hip legs are the only legs a level shows: player.tscn sets `upright`,
## which leaves out the stationary pair the menu and the cutscene stand him on.
##
## Files: mittens.gd, mittens.tscn, toon_kit.gd, toon.gdshader, outline.gdshader.

const ORANGE := Color(1.0, 0.58, 0.12)
const DARK_ORANGE := Color(0.78, 0.33, 0.05)
const CREAM := Color(1.0, 0.92, 0.78)
const GOLD := Color(1.0, 0.78, 0.2)
const MOUSE_RIM := Color(1.0, 0.92, 0.55)    # holy golden rim light
const GLOW_EYES := 1.1
const GLOW_SPARKLE := 1.5

const ToonKit := preload("res://toon_kit.gd")

## Walk on the two hip legs only. A level turns this on, so the cat that walks
## has no second, stationary pair of legs; the menu and the cutscene leave it
## off and keep the legs he was built with.
@export var upright := false

## The five chained tail segments, so a scene can wag them like a wave.
var tail_segments: Array[Node3D] = []

## Hip and shoulder pivots, so a level can swing the legs to walk him upright
## and swing an arm for a claw strike.
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D

var _kit := ToonKit.new()


func _ready() -> void:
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
	_kit.add_toon(self, _kit.sphere(0.6), ORANGE, Vector3(0, 0.7, 0), Vector3.ZERO,
		Vector3(1.0, 1.15, 0.9), {"outline_width": 4.0, "stripe": body_stripes})
	_kit.add_toon(self, _kit.sphere(0.45), CREAM, Vector3(0, 0.65, 0.42), Vector3.ZERO,
		Vector3(0.8, 1.0, 0.45), small)
	for k in 3:
		_kit.add_toon(self, _kit.cyl(0.0, 0.09, 0.2), CREAM, Vector3((k - 1) * 0.12, 0.97 - (k % 2) * 0.05, 0.5),
			Vector3(180, 0, (k - 1) * 10), Vector3.ONE, small)

	# --- Legs, haunches, paws and toes -----------------------------------------
	for side in [-1, 1]:
		# The pair he stands on in the menu and the cutscene. A walking level
		# has the hip legs below instead, so upright leaves these out.
		if not upright:
			_kit.add_toon(self, _kit.sphere(0.35), ORANGE, Vector3(side * 0.5, 0.33, 0.0), Vector3.ZERO,
				Vector3(0.8, 1.0, 1.2), {"outline_width": 3.0, "stripe": haunch_stripes})
			_kit.add_toon(self, _kit.sphere(0.16), CREAM, Vector3(side * 0.5, 0.09, 0.38), Vector3.ZERO,
				Vector3(0.8, 0.6, 1.4), small)
		# The whole leg hangs off a hip pivot, so rotating it swings the leg
		# as one piece while the meshes stay where they always were.
		var hip := Node3D.new()
		hip.name = "LegL" if side < 0 else "LegR"
		hip.position = Vector3(side * 0.22, 0.6, 0.5)
		add_child(hip)
		_kit.add_toon(hip, _kit.capsule(0.13, 0.6), ORANGE, Vector3(0, -0.3, 0), Vector3.ZERO,
			Vector3.ONE, {"outline_width": 3.0, "stripe": leg_rings})
		_kit.add_toon(hip, _kit.sphere(0.16), CREAM, Vector3(0, -0.5, 0.05), Vector3.ZERO,
			Vector3(1.0, 0.7, 1.2), mid)
		for t in 3:
			_kit.add_toon(hip, _kit.sphere(0.045), CREAM.darkened(0.05),
				Vector3((t - 1) * 0.075, -0.525, 0.21), Vector3.ZERO, Vector3.ONE,
				{"outline_width": 1.5})
		if side < 0:
			leg_l = hip
		else:
			leg_r = hip

		# An arm hanging at his side: a paw with three claws for the strike.
		var shoulder := Node3D.new()
		shoulder.name = "ArmL" if side < 0 else "ArmR"
		shoulder.position = Vector3(side * 0.62, 1.0, 0.1)
		shoulder.visible = false  # only a level shows the arms
		add_child(shoulder)
		_kit.add_toon(shoulder, _kit.capsule(0.09, 0.4), ORANGE, Vector3(0, -0.18, 0),
			Vector3.ZERO, Vector3.ONE, {"outline_width": 3.0, "stripe": leg_rings})
		_kit.add_toon(shoulder, _kit.sphere(0.13), CREAM, Vector3(0, -0.44, 0.05), Vector3.ZERO,
			Vector3(1.0, 0.85, 1.15), mid)
		for c in 3:
			_kit.add_toon(shoulder, _kit.cyl(0.0, 0.018, 0.1), Color(0.97, 0.95, 0.9),
				Vector3((c - 1) * 0.055, -0.52, 0.13), Vector3(-35, 0, 0), Vector3.ONE,
				{"outline_width": 1.5})
		if side < 0:
			arm_l = shoulder
		else:
			arm_r = shoulder

	# --- Head ------------------------------------------------------------------
	# Its centre, radii and shape are reused below to plant the ears exactly on
	# the skull instead of hovering near it.
	var head_at := Vector3(0, 1.55, 0.15)
	var head_scale := Vector3(1.15, 1.0, 1.0)
	_kit.add_toon(self, _kit.sphere(0.45), ORANGE, head_at, Vector3.ZERO, head_scale,
		{"outline_width": 4.0, "stripe": head_stripes})

	# Muzzle puffs, chin, nose and a little grin.
	for side in [-1, 1]:
		_kit.add_toon(self, _kit.sphere(0.13), CREAM, Vector3(side * 0.09, 1.44, 0.5), Vector3.ZERO,
			Vector3(1.0, 0.85, 0.9), small)
	_kit.add_toon(self, _kit.sphere(0.1), CREAM, Vector3(0, 1.31, 0.5), Vector3.ZERO, Vector3.ONE, small)
	_kit.add_toon(self, _kit.sphere(0.05), pink, Vector3(0, 1.51, 0.61), Vector3.ZERO,
		Vector3(1.2, 0.8, 0.8), {"outline_width": 1.5})
	_kit.add_toon(self, _kit.box(0.02, 0.05, 0.02), black, Vector3(0, 1.47, 0.625), Vector3.ZERO, Vector3.ONE, plain)

	for side in [-1, 1]:
		# Ears: a thin, tapered shell with a rounded apex, not a spike. Each ear is
		# planted on the head's surface and leans along the surface normal, with its
		# base sunk a little into the skull, so the rim cannot float over the curve
		# and open a gap. The cup's top radius equals the tip sphere's radius, so the
		# two meet tangentially and read as one continuous curve.
		var radii := head_scale * 0.45
		var dir := Vector3(side * 0.55, 1.0, -0.10)  # up and a touch behind the eyes
		var reach := 1.0 / sqrt(
			pow(dir.x / radii.x, 2) + pow(dir.y / radii.y, 2) + pow(dir.z / radii.z, 2))
		var on_head := head_at + dir * reach
		var normal := Vector3(dir.x / (radii.x * radii.x),
			dir.y / (radii.y * radii.y), dir.z / (radii.z * radii.z)).normalized()
		var pivot := on_head - normal * 0.045  # bury the flat base in the skull
		var across := (Vector3.RIGHT - normal * normal.dot(Vector3.RIGHT)).normalized()

		var ear := Node3D.new()
		ear.name = "EarL" if side < 0 else "EarR"
		ear.transform = Transform3D(Basis(across, normal, across.cross(normal)), pivot)
		add_child(ear)

		# Outer shell: flattened front to back (z 0.5) so it is a cup, not a horn.
		_kit.add_toon(ear, _kit.cyl(0.075, 0.175, 0.27), ORANGE, Vector3(0, 0.135, 0),
			Vector3.ZERO, Vector3(1.0, 1.0, 0.5), mid)

		# The rounded apex doubles as the dark tip: its radius matches the cone's
		# top, so the silhouette is one continuous curve with a clean colour break
		# instead of a separate spike sitting on a point.
		_kit.add_toon(ear, _kit.sphere(0.075), DARK_ORANGE.darkened(0.3), Vector3(0, 0.27, 0),
			Vector3.ZERO, Vector3(1.0, 1.0, 0.5), mid)

		# Inner ear: a soft pink pad set into the front of the cup.
		_kit.add_toon(ear, _kit.sphere(0.1), pink, Vector3(0, 0.085, 0.06),
			Vector3.ZERO, Vector3(0.82, 1.15, 0.38), plain)

		# Horns.
		_kit.add_toon(self, _kit.cyl(0.0, 0.07, 0.36), red, Vector3(side * 0.14, 2.1, 0.22),
			Vector3(-8, 0, -side * 10), Vector3.ONE, small)

		# Cheek fluff.
		for k in 3:
			_kit.add_toon(self, _kit.cyl(0.0, 0.07, 0.16), CREAM,
				Vector3(side * 0.5, 1.5 - k * 0.07, 0.3 + k * 0.04), Vector3(0, 0, -side * (95 + k * 12)),
				Vector3.ONE, {"outline_width": 1.5})

		# Glowing slit-pupil eyes, angry lids, highlights.
		_kit.add_toon(self, _kit.sphere(0.1), Color(1.0, 0.9, 0.2), Vector3(side * 0.19, 1.64, 0.56), Vector3.ZERO,
			Vector3(1.0, 1.1, 0.6),
			{"glow": Color(1.0, 0.85, 0.1), "glow_strength": GLOW_EYES, "rim_strength": 0.0, "outline_width": 2.0})
		_kit.add_toon(self, _kit.sphere(0.08), black, Vector3(side * 0.19, 1.64, 0.62), Vector3.ZERO,
			Vector3(0.25, 1.0, 0.3), plain)
		_kit.add_toon(self, _kit.sphere(0.03), Color.WHITE, Vector3(side * 0.19 - 0.035, 1.68, 0.64), Vector3.ZERO,
			Vector3.ONE, {"outline": false, "rim_strength": 0.0, "glow": Color.WHITE, "glow_strength": GLOW_SPARKLE})
		_kit.add_toon(self, _kit.sphere(0.11), ORANGE, Vector3(side * 0.19, 1.71, 0.565), Vector3(0, 0, side * 22),
			Vector3(1.15, 0.55, 0.7), small)

		# Fangs and whiskers.
		_kit.add_toon(self, _kit.cyl(0.03, 0.0, 0.11), Color.WHITE, Vector3(side * 0.07, 1.385, 0.62),
			Vector3.ZERO, Vector3.ONE, plain)
		_kit.add_toon(self, _kit.box(0.08, 0.02, 0.02), black, Vector3(side * 0.05, 1.435, 0.625),
			Vector3(0, 0, side * 25), Vector3.ONE, plain)
		for i in 3:
			_kit.add_toon(self, _kit.box(0.45, 0.012, 0.012), Color.WHITE,
				Vector3(side * 0.45, 1.45 + i * 0.05, 0.5), Vector3(0, 0, side * (i - 1) * 10),
				Vector3.ONE, plain)

	# --- Spiked collar with a gold tag ----------------------------------------
	var collar_c := Vector3(0, 1.22, 0.15)
	_kit.add_toon(self, _kit.torus(0.36, 0.44), red.darkened(0.2), collar_c, Vector3.ZERO, Vector3.ONE, small)
	for a in [-50, -25, 0, 25, 50]:
		var ang := deg_to_rad(a)
		var d := Vector3(sin(ang), 0.0, cos(ang))
		var spike := _kit.add_toon(self, _kit.cyl(0.0, 0.04, 0.14), GOLD, collar_c + d * 0.42,
			Vector3.ZERO, Vector3.ONE, {"outline_width": 1.5, "rim": MOUSE_RIM})
		spike.basis = Basis(Vector3(d.z, 0.0, -d.x), PI / 2.0)
	_kit.add_toon(self, _kit.cyl(0.09, 0.09, 0.025), GOLD, Vector3(0, 1.08, 0.6), Vector3(90, 0, 0),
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
		_kit.add_toon(seg, _kit.capsule(r, seg_len + r * 1.6), ORANGE, Vector3(0, seg_len / 2.0, 0),
			Vector3.ZERO, Vector3.ONE, {"outline_width": 3.0, "stripe": tail_rings})
		tail_segments.append(seg)
		parent_seg = seg
	# Devil-arrow tip on the last segment.
	_kit.add_toon(parent_seg, _kit.cyl(0.17, 0.17, 0.03), red, Vector3(0, 0.36, 0), Vector3.ZERO, Vector3.ONE, small)
	_kit.add_toon(parent_seg, _kit.cyl(0.0, 0.15, 0.3), red, Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, small)
