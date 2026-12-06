shader_type spatial;
// Demon Cat 3D - the secondary afterimage arc.
//
// A wider, dimmer copy of the main arc that runs a beat behind it and fades
// much more slowly, so the swing leaves a ghost behind. Same mesh layout as
// slash_arc.gdshader: UV.x along the sweep, UV.y across the blade.

render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.3, 0.55, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 0.9;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// 0.05 = a crisp echo, 1.0 = a soft glow that dissolves in both directions.
uniform float softness : hint_range(0.05, 1.0) = 0.5;

void fragment() {
	float along = UV.x;
	float across = UV.y;

	float head = 1.0 - smoothstep(progress - 0.06, progress + 0.06, along);
	float tail = smoothstep(0.0, softness, along);
	float tips = max(sin(clamp(along, 0.0, 1.0) * PI), 0.0);

	// Thicker and softer than the main arc: no hot core, just the rim glow.
	float band = abs(across * 2.0 - 1.0);
	float body = pow(1.0 - band, 2.0) * (0.75 + 0.25 * band);

	float mask = head * tail * tips * body * fade * intensity;
	ALBEDO = color.rgb * max(mask, 0.0);
	ALPHA = 1.0;
}
