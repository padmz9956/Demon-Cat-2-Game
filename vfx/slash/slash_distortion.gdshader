shader_type spatial;
// Demon Cat 3D - the optional distortion pass.
//
// A camera-facing quad that refracts the screen underneath it along the slash
// sweep, like heat haze. Off by default; turn on `use_distortion` on the
// effect. Costs one extra screen copy, so keep it for hero attacks.
//
// Compatibility renderer: hint_screen_texture works from Godot 4.2 on, but the
// screen copy is not free on mobile - test on device before shipping.

render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 0.08) = 0.02;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float progress : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	// Billboard, keeping world position and node scale.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);

	// Strongest behind the sweep head, falling off toward the quad's edges.
	float sweep = 1.0 - smoothstep(progress - 0.25, progress, UV.x);
	float radial = 1.0 - smoothstep(0.2, 1.0, d);
	float mask = sweep * radial * fade;

	// Push the screen sample out from the arc's centre: a hot ripple.
	vec2 dir = normalize(p + vec2(0.0001));
	vec2 offset = dir * strength * mask;
	vec3 warped = texture(screen_tex, SCREEN_UV + offset).rgb;

	// blend_mix: the mask blends the warped screen over the real one, so the
	// quad has no visible square edge.
	ALBEDO = warped;
	ALPHA = mask;
}
