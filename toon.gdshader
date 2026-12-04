shader_type spatial;
render_mode cull_back;

// Cartoon shader: banded lighting, rim light, optional procedural tabby stripes.

uniform vec4 base_color : source_color = vec4(1.0, 0.58, 0.12, 1.0);

uniform vec4 rim_color : source_color = vec4(1.0, 0.25, 0.15, 1.0);
uniform float rim_strength : hint_range(0.0, 3.0) = 1.0;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;

uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow_strength : hint_range(0.0, 8.0) = 0.0;

uniform float spec_strength : hint_range(0.0, 1.0) = 0.0;

// Tabby stripes, drawn in the mesh's local space.
uniform float stripe_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stripe_color : source_color = vec4(0.6, 0.22, 0.04, 1.0);
uniform vec3 stripe_axis = vec3(0.0, 0.0, 1.0);
uniform float stripe_freq = 4.0;
uniform float stripe_width : hint_range(0.05, 0.95) = 0.35;
uniform float stripe_wobble = 0.3;
uniform float stripe_y_min = -100.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 col = base_color.rgb;

	if (stripe_amount > 0.0) {
		float s = dot(local_pos, stripe_axis) * stripe_freq
			+ sin(local_pos.y * 7.0 + local_pos.x * 5.0 + local_pos.z * 3.0) * stripe_wobble;
		float f = abs(fract(s) - 0.5) * 2.0;
		float mask = 1.0 - smoothstep(stripe_width, stripe_width + 0.08, f);
		mask *= smoothstep(stripe_y_min, stripe_y_min + 0.12, local_pos.y);
		col = mix(col, stripe_color.rgb, mask * stripe_amount);
	}

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;

	// Hard-edged rim light.
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color.rgb * smoothstep(0.35, 0.5, fres) * rim_strength
		+ glow_color.rgb * glow_strength;
}

void light() {
	// Three flat bands: shadow, mid, lit.
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(0.0, 0.04, ndl) * 0.5 + smoothstep(0.5, 0.54, ndl) * 0.5;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;

	// Optional little cartoon highlight.
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += spec_strength * smoothstep(0.96, 0.975, dot(NORMAL, h))
		* ATTENUATION * LIGHT_COLOR / PI;
}
