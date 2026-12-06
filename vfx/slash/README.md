# Procedural Slash Effect

A self-contained, procedural melee slash for Godot 4.4+ (verified against 4.7).
No textures, meshes or materials to import: the folder works when dropped into
`res://vfx/slash/`.

**Status: this is the game's slash, not a prototype.** `player.gd` builds one
`SlashEffect` when the player is ready and calls `play()` on it for every claw
strike, so a swing allocates nothing and nothing is freed mid-combo.
`SlashPreview.tscn` is the tuning scene for it: open it to see presets and planes
without loading the level.

## Files

```
vfx/slash/
  SlashEffect.tscn          the effect: one Node3D + slash_effect.gd
  slash_effect.gd           builds every layer in code, play()/reset() API
  slash_arc.gdshader        main crescent: sweep, core/edge, streaks, rim
  slash_trail.gdshader      slower afterimage crescent
  slash_flash.gdshader      billboarded starburst, or shockwave ring (ring = 1)
  slash_distortion.gdshader optional screen-space heat warp
  slash_presets.gd          Claw / Bite / Fire / Ice / Shadow + spawn() helper
  SlashPreview.tscn         tuning scene: presets and planes, no level needed
  slash_preview.gd          builds that stage and handles its input
```

## How the game uses it

`player.gd`:

```gdscript
const SLASH_SCENE := preload("res://vfx/slash/SlashEffect.tscn")
const SlashPresets := preload("res://vfx/slash/slash_presets.gd")

func _build_slash() -> void:                 # once, in _ready()
    _slash = SLASH_SCENE.instantiate()
    _slash.free_on_finish = false            # reused, not freed
    SlashPresets.apply(_slash, SlashPresets.claw())
    add_child(_slash)
    _slash.top_level = true                  # world space: stays where swung

func _strike() -> void:                      # when the paw is out
    _slash.play(_mittens.to_global(Vector3(0.0, CLAW_Y, 0.35)),
        _mittens.global_basis.z.normalized(),
        _strike_side != 0)                      # left paw mirrors the sweep
```

The claw preset's `arc_radius` is `1.8`, the same as `CLAW_REACH`, so the arc
reaches exactly as far as the hitbox sweeps.

## Layers

1. **Main arc** - a crescent ArrayMesh (UV.x along the sweep, UV.y across the
   blade) drawn with an additive, unshaded shader: white-hot core fading to the
   edge colour, a ragged leading edge driven by `progress`, a feathered trailing
   end, scrolling noise streaks and a rim term. The script animates `progress`
   with `TRANS_EXPO`/`EASE_OUT`, so the sweep starts violent and decelerates, and
   pops the scale 0.88 -> 1.05 -> 1.0 for punch.
2. **Trail** - the same crescent, 6% wider and 50% thicker, on its own shader:
   no dissolve, softer, dimmer, starting a beat earlier and fading longer. It
   gives the swing an afterimage.
3. **Sparks** - one `GPUParticles3D` burst of thin quads, velocity-aligned
   (`Z_BILLBOARD_Y_TO_VELOCITY`), with gravity, damping and a white -> edge ->
   transparent colour ramp.
4. **Impact** - a camera-facing quad with the flash shader (procedural starburst)
   plus a second quad using the same shader with `ring = 1` for a shockwave.
   Both scale-pop and fade in ~0.1-0.22 s at the arc's mid point.
5. **Distortion** - optional camera-facing quad sampling `hint_screen_texture`
   and pushing it out from the slash centre. Off for the claw; on for Fire and
   Shadow (`use_distortion`).
6. **Light** - one `OmniLight3D`, no shadows, energy `intensity * 1.2`, fading
   over 0.16 s.

## Spawning it anywhere else

```gdscript
PRESETS.spawn(get_parent(), hit_point, direction, PRESETS.fire())   # one shot

var slash: SlashEffect = SLASH_SCENE.instantiate()                  # or pooled
slash.free_on_finish = false
add_child(slash)
slash.play(at, dir)          # reset() is called for you
slash.reset()                # when it goes back in the pool
```

`play(at, direction, mirrored = false)` places and orients the effect: its local
+X is the attack direction, local +Y is up, and `plane_tilt_deg` rolls the
crescent around the direction - 0 = vertical, 90 = horizontal, 45 = diagonal.
`mirrored` swaps which tip leads: the arc stays in front, but paints from the
other side, for alternating combos. It is an argument, not a node property, so
a pooled effect can never carry it over into someone else's swing. Rotation and scale are
randomised per use when `random_variation` is on. `finished` is emitted when the
whole effect has played out; `is_playing()` says whether it is mid-swing.

## The five parameters worth tweaking

1. **`edge_color` / `core_color`** - the accent that identifies fire, ice, holy,
   shadow; everything else (sparks, flash, light) follows them.
2. **`arc_angle` + `arc_radius`** - reach and sweep width; the crescent mesh and
   the trail are rebuilt from these.
3. **`sweep_time` + `duration`** - snap versus weight. `sweep_time` 0.08 reads
   fast and precise, 0.12 heavy; `duration` is the total lifetime.
4. **`arc_thickness` + `intensity`** - blade body and blow-out; thin + dim is a
   katana, thick + bright is a greatsword.
5. **`plane_tilt_deg` + `random_tilt`** - horizontal / vertical / diagonal and
   how much it varies, which is most of the "feel" of a combo.

## Presets

| preset | look | tilt | notes |
|---|---|---|---|
| Claw | warm gold, short | 65 | the game's swipe: 1.8 m reach, 0.4 s, diagonal, paws sweep opposite ways |
| Bite | holy gold, small and fast | 90 | the mice's bite: 0.85 m reach, 0.3 s, horizontal, so it cannot be mistaken for a claw |
| Fire | orange, thick, wide | 45 | distortion on, 0.46 s, noisy streaks |
| Ice | cyan-white, thin, long | 0 | 135° arc, 2.1 m reach, fast 0.08 s sweep |
| Shadow | violet, heavy, ragged | 45 | 200° arc, 0.5 s, distortion, more random tilt |

## Looking at `SlashPreview.tscn`

Press F6. The stage autoplays a slash every 1.2 s, cycling the presets and
the three planes; Space or click also swings, 1-4 pick a preset, Tab toggles
autoplay, T cycles the plane. Check, in order:

1. **Shape** - a clean crescent, pinched at both tips, no square edges.
2. **Colour** - white-hot core, saturated edge; the tips should not flicker or
   bloom into a white smear.
3. **Sweep** - the arc paints itself from one tip to the other in ~0.1 s and
   decelerates; it should read as a cut, not a fade-in.
4. **Trail** - a dimmer ghost just behind and slightly wider than the arc.
5. **Sparks** - a short burst along the sweep, stretched, falling under gravity.
6. **Impact** - a starburst plus a ring at the arc's midpoint, ~0.2 s.
7. **Light** - the floor and the target brighten for a moment in the slash
   colour.
8. **Planes** - T should give a horizontal, a vertical and a diagonal slash;
   none of them should clip through the floor at the default radius.
9. **Distortion** - only Fire and Shadow use it: the background just behind the
   arc should ripple, with no visible quad edge.

## Renderer and performance notes

- Written against Forward+ (the project's renderer). The arc, trail and flash
  shaders use only features every renderer supports; `slash_distortion.gdshader`
  needs `hint_screen_texture`, which works on Compatibility from Godot 4.2 but
  costs a screen copy - keep it off on mobile.
- `GPUParticles3D` needs Forward+ or Mobile. On a Compatibility-only target,
  swap the particle node for `CPUParticles3D` (same process material) or set
  `use_sparks = false`.
- No per-frame allocations: meshes and materials are built once per instance,
  particles reuse one `ParticleProcessMaterial`, and a whole effect is six draw
  calls (arc, trail, flash, ring, distortion, sparks) plus one light.
- The game keeps one effect alive for the player's whole lifetime; for dozens of
  simultaneous enemies, pool a handful and call `play()` again - it resets the
  previous run itself.
