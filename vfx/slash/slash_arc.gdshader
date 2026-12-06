shader_type spatial;
// Demon Cat 3D - the main slash arc.
//
// Additive and unshaded, so it reads on any lighting setup and never needs a
// light to be visible. The mesh is a crescent built in slash_effect.gd:
//   UV.x runs 0 -> 1 along the sweep (0 = trailing end, 1 = leading end)
//   UV.y runs 0 -> 1 across the blade (0 = inner rim, 1 = outer rim)
//
// Layer 1 of the effect. `progress` is the animated sweep head, `fade` is the
// overall lifetime fade; the rest are look controls.

render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.4;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

// How much of the trailing end is feathered away (0 = hard edge, 0.8 = soft).
uniform float trailing_softness : hint_range(0.0, 0.8) = 0.25;
// Energy streaks running along the blade.
uniform float noise_scale : hint_range(1.0, 60.0) = 16.0;
uniform float noise_speed : hint_range(0.0, 20.0) = 6.0;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.55;
// Edge glow: lights the silhouette of the crescent where it turns away.
uniform float rim_boost : hint_range(0.0, 2.0) = 0.7;
// How quickly the two tips pinch out.
uniform float tip_sharpness : hint_range(0.5, 4.0) = 1.4;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = UV.y;

	// Energy streaks: noise squeezed across the blade and stretched along it,
	// scrolling so the arc looks like it is burning rather than frozen.
	float streak = value_noise(vec2(along * noise_scale, across * 1.6 + TIME * noise_speed));
	streak = mix(1.0, 0.35 + 1.3 * streak, streak_strength);

	// Leading edge: a ragged dissolve that follows `progress`, so the arc
	// paints itself on and erases with a torn, energetic head.
	float ragged = (value_noise(vec2(along * noise_scale * 2.0, TIME * noise_speed)) - 0.5) * 0.06;
	float head = 1.0 - smoothstep(progress - 0.03, progress + 0.03, along + ragged);

	// Trailing edge: soft feather, so the tail dissolves instead of stopping.
	float tail = smoothstep(0.0, max(trailing_softness, 0.001), along);

	// Both tips pinch to nothing. max(): sin(PI) comes out a hair negative in
	// float, and pow() of a negative base with a fractional exponent is NaN -
	// one bad pixel that bloom would smear across the screen.
	float tips = pow(max(sin(clamp(along, 0.0, 1.0) * PI), 0.0), tip_sharpness);

	// Across the blade: white-hot core, saturated rim.
	float band = abs(across * 2.0 - 1.0);          // 0 at the middle, 1 at the rims
	float core = pow(1.0 - band, 5.0);
	vec3 color = mix(edge_color.rgb, core_color.rgb, core);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float energy = 0.45 + 0.9 * core + rim_boost * rim * band;

	float mask = head * tail * tips * energy * streak * fade * intensity;
	ALBEDO = color * max(mask, 0.0);
	// Additive: alpha carries no edge, the mask is already in the colour.
	ALPHA = 1.0;
}
