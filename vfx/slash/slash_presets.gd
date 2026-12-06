extends RefCounted
## Demon Cat 3D - slash flavours and the one-line spawn helper.
##
## A preset is just a Dictionary of SlashEffect property names, so anything the
## effect exports can be preset - including layer toggles, timing and shape.
## `spawn()` builds one, applies the preset, starts it and hands it back.
##
## Files: slash_presets.gd, slash_effect.gd, SlashEffect.tscn.

const SLASH_SCENE := preload("res://vfx/slash/SlashEffect.tscn")

## Every flavour, in the order the tuning scene cycles them.
const NAMES: Array[String] = ["Claw", "Bite", "Fire", "Ice", "Shadow"]


## The move the game uses: Mittens' own unarmed swipe. Short, warm gold, and
## sized to his claw reach (CLAW_REACH in player.gd), so the arc reads exactly
## as far as the hitbox sweeps.
static func claw() -> Dictionary:
	return {
		"core_color": Color(1.0, 1.0, 0.9),
		"edge_color": Color(1.0, 0.78, 0.26),
		"secondary_color": Color(1.0, 0.45, 0.1),
		"intensity": 2.2,
		"trail_intensity": 0.5,
		"arc_angle": 140.0,
		"arc_radius": 1.8,
		"arc_thickness": 0.45,
		"duration": 0.4,
		"sweep_time": 0.09,
		"plane_tilt_deg": 65.0,
		"noise_scale": 18.0,
		"streak_strength": 0.5,
		"use_distortion": false,
		"random_tilt": 5.0,
		"random_scale": 0.06,
	}


## The holy mice's bite: small, quick and horizontal, in their halo's gold, so
## an enemy swing never reads as one of Mittens' claws.
static func bite() -> Dictionary:
	return {
		"core_color": Color(1.0, 0.99, 0.86),
		"edge_color": Color(1.0, 0.85, 0.35),
		"secondary_color": Color(1.0, 0.62, 0.1),
		"intensity": 2.0,
		"trail_intensity": 0.35,
		"arc_angle": 100.0,
		"arc_radius": 0.85,
		"arc_thickness": 0.34,
		"duration": 0.3,
		"sweep_time": 0.06,
		"plane_tilt_deg": 90.0,
		"noise_scale": 24.0,
		"streak_strength": 0.4,
		"use_distortion": false,
		"random_tilt": 4.0,
		"random_scale": 0.05,
	}


## A wide, slow, heavy swing: orange bloom, thick arc, heat distortion.
static func fire() -> Dictionary:
	return {
		"core_color": Color(1.0, 0.96, 0.82),
		"edge_color": Color(1.0, 0.42, 0.08),
		"secondary_color": Color(0.85, 0.16, 0.02),
		"intensity": 3.0,
		"trail_intensity": 0.7,
		"arc_angle": 170.0,
		"arc_radius": 1.9,
		"arc_thickness": 0.7,
		"duration": 0.46,
		"sweep_time": 0.11,
		"noise_scale": 22.0,
		"streak_strength": 0.8,
		"use_distortion": true,
		"distortion_strength": 0.03,
		"plane_tilt_deg": 45.0,
	}


## A fast, thin, precise cut: cyan-white, long reach, bright afterimage.
static func ice() -> Dictionary:
	return {
		"core_color": Color(0.95, 0.99, 1.0),
		"edge_color": Color(0.35, 0.8, 1.0),
		"secondary_color": Color(0.15, 0.45, 1.0),
		"intensity": 2.6,
		"trail_intensity": 0.9,
		"arc_angle": 135.0,
		"arc_radius": 2.1,
		"arc_thickness": 0.34,
		"duration": 0.38,
		"sweep_time": 0.08,
		"noise_scale": 30.0,
		"streak_strength": 0.35,
		"trailing_softness": 0.45,
		"use_distortion": false,
		"plane_tilt_deg": 0.0,
	}


## A heavy, ragged cleave: violet, big arc, distortion, more random tilt.
static func shadow() -> Dictionary:
	return {
		"core_color": Color(0.9, 0.8, 1.0),
		"edge_color": Color(0.45, 0.15, 0.85),
		"secondary_color": Color(0.16, 0.03, 0.35),
		"intensity": 2.3,
		"trail_intensity": 0.6,
		"arc_angle": 200.0,
		"arc_radius": 2.0,
		"arc_thickness": 0.8,
		"duration": 0.5,
		"sweep_time": 0.12,
		"noise_scale": 12.0,
		"streak_strength": 0.7,
		"trailing_softness": 0.35,
		"use_distortion": true,
		"distortion_strength": 0.025,
		"random_tilt": 12.0,
		"plane_tilt_deg": 45.0,
	}


## Preset by display name, for menus and demo scenes.
static func by_name(preset_name: String) -> Dictionary:
	match preset_name:
		"Bite":
			return bite()
		"Fire":
			return fire()
		"Ice":
			return ice()
		"Shadow":
			return shadow()
		_:
			return claw()


## Copy every key of `preset` onto `effect`.
static func apply(effect: SlashEffect, preset: Dictionary) -> void:
	for key in preset:
		effect.set(key, preset[key])


## Spawn, apply, play and return a slash. The effect frees itself when done
## unless you set `free_on_finish = false` in the preset for pooling.
static func spawn(parent: Node, at: Vector3, direction: Vector3,
		preset: Dictionary = {}) -> SlashEffect:
	var effect: SlashEffect = SLASH_SCENE.instantiate()
	apply(effect, preset)
	parent.add_child(effect)
	effect.play(at, direction)
	return effect
