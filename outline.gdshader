shader_type spatial;
render_mode cull_front, unshaded;

// Outline pass: draws the mesh's back faces pushed outward in screen space.
// Used as the "next pass" of the toon material.

uniform vec4 outline_color : source_color = vec4(0.16, 0.04, 0.02, 1.0);
uniform float outline_width = 3.0; // in pixels at 1080p; scales with resolution

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 view_n = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec3 clip_n = mat3(PROJECTION_MATRIX) * view_n;
	vec2 dir = normalize(clip_n.xy + vec2(0.00001));
	vec2 offset = vec2(2.0 * VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 2.0) * outline_width / 1080.0;
	clip.xy += dir * offset * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
