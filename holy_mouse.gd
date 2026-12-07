class_name HolyMouse
extends Node3D
## One holy mouse: a robed, haloed mouse who prays, built from primitive meshes.
##
## He lives in his own scene so the main menu and the opening cutscene show the
## very same little worshipper instead of each building their own. Scenes type
## him as `HolyMouse`, set the three fields below before adding him to the tree,
## then either animate `body` (to bob and sway a hovering mouse) or read the
## foot and wing metas (to walk him along the floor):
##
##   var m := HOLY_MOUSE_SCENE.instantiate() as HolyMouse
##   m.flying = true
##   m.robe = HolyMouse.ROBES[0]
##   m.stole = HolyMouse.STOLES[0]
##   add_child(m)
##
## Files: holy_mouse.gd, holy_mouse.tscn, toon_kit.gd, toon.gdshader,
## outline.gdshader.

const ToonKit := preload("res://toon_kit.gd")

const RIM := Color(1.0, 0.92, 0.55)    # holy golden rim light
const LINE := Color(0.35, 0.24, 0.12)
const GOLD := Color(1.0, 0.78, 0.2)
const HALO := Color(1.0, 0.85, 0.3)
const GLOW_HALO := 1.4
const GLOW_SPARKLE := 1.5

const SCALE := 1.4   # how big a mouse stands next to Mittens
const FOOT := 0.51   # distance from his origin down to his feet

## The robes and stoles both scenes hand out in turn.
const ROBES: Array[Color] = [
	Color(1.0, 0.98, 0.95), Color(0.97, 0.93, 0.82), Color(0.82, 0.9, 1.0),
]
const STOLES: Array[Color] = [
	Color(1.0, 0.78, 0.2), Color(0.62, 0.42, 0.88), Color(0.35, 0.65, 0.95),
	Color(0.9, 0.3, 0.35),
]

## Big flapping wings when true; small folded wings and a walking pose when not.
var flying: bool = false
var robe: Color = ROBES[0]
var stole: Color = STOLES[0]

## Every mesh hangs off body, so a scene can bob and sway him for a hover
## without fighting the transform it gives the mouse himself.
var body: Node3D

var _kit := ToonKit.new()


func _ready() -> void:
	_build()


func _build() -> void:
	var fur := Color(1.0, 0.98, 0.95)
	var pink := Color(1.0, 0.65, 0.75)

	var o := {"rim": RIM, "outline_color": LINE, "outline_width": 2.5}
	var o_small := {"rim": RIM, "outline_color": LINE, "outline_width": 1.5}
	var plain := {"rim_strength": 0.0, "outline": false}
	var gold_o := {"rim": RIM, "outline_color": LINE, "outline_width": 1.5}

	body = Node3D.new()
	body.name = "Body"
	add_child(body)

	# The mouse stands upright and faces -Z so look_at() points his face at
	# things. His feet are at about y = -0.51 (see FOOT).

	# --- Robe: long tunic with pleats, gold hem, gold collar, rope belt --------
	var folds := {"axis": Vector3(1, 0, 0), "freq": 6.0, "width": 0.18, "wobble": 0.15,
		"color": robe.darkened(0.1)}
	var robe_o := o.duplicate()
	robe_o["stripe"] = folds
	# The skirt stops two centimetres short of the gold hem's underside rather
	# than ending in the same plane as it: two discs in one plane, both facing
	# down, would shimmer along the hemline whenever he is seen from below.
	_kit.add_toon(body, _kit.cyl(0.15, 0.3, 0.53), robe, Vector3(0, -0.11, 0),
		Vector3.ZERO, Vector3.ONE, robe_o)
	_kit.add_toon(body, _kit.sphere(0.2), robe, Vector3(0, 0.12, 0), Vector3.ZERO,
		Vector3(1.1, 0.8, 0.85), o)
	_kit.add_toon(body, _kit.cyl(0.297, 0.31, 0.06), GOLD, Vector3(0, -0.365, 0),
		Vector3.ZERO, Vector3.ONE, gold_o)
	_kit.add_toon(body, _kit.torus(0.11, 0.17), GOLD, Vector3(0, 0.22, 0),
		Vector3.ZERO, Vector3.ONE, gold_o)
	_kit.add_toon(body, _kit.torus(0.176, 0.236), GOLD.darkened(0.15), Vector3(0, -0.05, 0),
		Vector3.ZERO, Vector3.ONE, gold_o)
	_kit.add_toon(body, _kit.capsule(0.018, 0.24), GOLD.darkened(0.15),
		Vector3(0.07, -0.2, -0.245), Vector3(12, 0, 0), Vector3.ONE, gold_o)

	# --- Stole draped over the shoulders (the colored sash) --------------------
	for side in [-1, 1]:
		_kit.add_toon(body, _kit.box(0.08, 0.45, 0.025), stole,
			Vector3(side * 0.075, -0.02, -0.195), Vector3(15, 0, -side * 8),
			Vector3.ONE, o_small)

	# --- Head: face, ears, whiskers -------------------------------------------
	_kit.add_toon(body, _kit.sphere(0.19), fur, Vector3(0, 0.38, -0.02),
		Vector3.ZERO, Vector3.ONE, o)
	_kit.add_toon(body, _kit.sphere(0.05), pink, Vector3(0, 0.36, -0.21),
		Vector3.ZERO, Vector3.ONE, o_small)

	for side in [-1, 1]:
		_kit.add_toon(body, _kit.cyl(0.1, 0.1, 0.03), fur, Vector3(side * 0.14, 0.55, -0.01),
			Vector3(90, 0, 0), Vector3.ONE, o_small)
		_kit.add_toon(body, _kit.cyl(0.065, 0.065, 0.03), pink,
			Vector3(side * 0.14, 0.55, -0.025), Vector3(90, 0, 0), Vector3.ONE, plain)
		_kit.add_toon(body, _kit.sphere(0.03), Color(0.05, 0.05, 0.05),
			Vector3(side * 0.07, 0.42, -0.185), Vector3.ZERO, Vector3.ONE, plain)
		_kit.add_toon(body, _kit.sphere(0.011), Color.WHITE,
			Vector3(side * 0.07 - 0.01, 0.435, -0.208), Vector3.ZERO, Vector3.ONE,
			{"rim_strength": 0.0, "outline": false, "glow": Color.WHITE,
			"glow_strength": GLOW_SPARKLE})
		_kit.add_toon(body, _kit.sphere(0.03), Color(1.0, 0.7, 0.75),
			Vector3(side * 0.12, 0.33, -0.15), Vector3.ZERO, Vector3(1.0, 0.6, 0.5), plain)
		for j in 2:
			_kit.add_toon(body, _kit.box(0.2, 0.008, 0.008), Color(0.55, 0.45, 0.45),
				Vector3(side * 0.17, 0.34 + j * 0.03, -0.15),
				Vector3(0, 0, side * (j * 2 - 1) * 12), Vector3.ONE, plain)

		# Sleeves leading to paws held together in front, as if praying.
		var shoulder := Vector3(side * 0.19, 0.14, -0.02)
		var hand := Vector3(side * 0.045, 0.05, -0.25)
		var d := hand - shoulder
		var sleeve := _kit.add_toon(body, _kit.cyl(0.085, 0.05, d.length()), robe,
			shoulder + d * 0.5, Vector3.ZERO, Vector3.ONE, o_small)
		sleeve.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
		_kit.add_toon(body, _kit.sphere(0.05), pink, hand, Vector3.ZERO, Vector3.ONE, o_small)

		# Little pink feet peeking out from under the hem (animated when walking).
		var foot := _kit.add_toon(body, _kit.sphere(0.07), pink,
			Vector3(side * 0.1, -0.47, -0.08), Vector3.ZERO, Vector3(1.0, 0.6, 1.5),
			o_small)
		set_meta("foot_l" if side < 0 else "foot_r", foot)

		# Wings hang off a shoulder pivot so they can flap.
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.1, 0.2, 0.15)
		body.add_child(pivot)
		if flying:
			for f in 3:
				_kit.add_toon(pivot, _kit.sphere(0.24 - f * 0.035), Color.WHITE,
					Vector3(side * (0.18 + f * 0.15), f * 0.03, f * 0.06), Vector3.ZERO,
					Vector3(1.0, 0.25, 0.55), o_small)
		else:
			# Small wings folded up against the back.
			for f in 2:
				_kit.add_toon(pivot, _kit.sphere(0.13 - f * 0.025), Color.WHITE,
					Vector3(side * (0.1 + f * 0.09), 0.0, f * 0.03), Vector3.ZERO,
					Vector3(1.0, 0.3, 0.6), o_small)
			pivot.rotation.z = side * 1.2
		set_meta("wing_l" if side < 0 else "wing_r", pivot)

	# Curly tail poking out behind the robe.
	_kit.add_toon(body, _kit.capsule(0.02, 0.35), pink, Vector3(0, -0.36, 0.3),
		Vector3(70, 0, 0), Vector3.ONE, o_small)
	_kit.add_toon(body, _kit.sphere(0.035), pink, Vector3(0, -0.25, 0.45),
		Vector3.ZERO, Vector3.ONE, o_small)

	# Halo.
	_kit.add_toon(body, _kit.torus(0.11, 0.17), HALO, Vector3(0, 0.76, -0.02),
		Vector3.ZERO, Vector3.ONE,
		{"rim_strength": 0.0, "outline": false, "glow": HALO, "glow_strength": GLOW_HALO})
