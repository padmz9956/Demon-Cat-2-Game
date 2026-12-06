shader_type spatial;
// Demon Cat 3D - the impact flash.
//
// One shader, two looks: a spiky starburst (ring = 0) and a shockwave ring
// (ring = 1). The quad always faces the camera, so it reads at any angle, and
// the mesh's own scale is kept so the script can scale-pop it.

render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.95, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 8.0) = 2.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float ring : hint_range(0.0, 1.0) = 0.0;
uniform float rays : hint_range(3.0, 32.0) = 10.0;

void vertex() {
	// Billboard: replace the model basis with the camera basis, keeping this
	// object's world position and its scale (so scaling the node still shows).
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
	float ang = atan(p.y, p.x);

	// Starburst: thin spikes radiating from a hot centre.
	float spikes = pow(abs(sin(ang * rays * 0.5)), 14.0);
	float burst = spikes * (1.0 - smoothstep(0.15, 1.0, d));
	float core = smoothstep(0.4, 0.0, d);

	// Shockwave: one bright ring, thin at the leading edge.
	float wave = 1.0 - smoothstep(0.02, 0.10, abs(d - 0.72));
	wave *= 1.0 - smoothstep(0.85, 1.0, d);

	float shape = mix(burst * 0.85 + core, wave, ring);
	// Fade the quad's own square edge out of the picture.
	shape *= 1.0 - smoothstep(0.96, 1.0, d);

	ALBEDO = color.rgb * shape * fade * intensity;
	ALPHA = 1.0;
}
