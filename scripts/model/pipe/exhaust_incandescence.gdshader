shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec2 wall_c;
uniform float emissivity;
uniform float onset_c;

// UV2.x is normalized distance along the pipe's centerline. Interpolate
// temperature before applying the light curve so the hot region can expand.
void fragment() {
	float temperature_c = mix(wall_c.x, wall_c.y, UV2.x);
	float kelvin = clamp(temperature_c, onset_c, 1100.0) + 273.15;
	// Wien tail at roughly 650 nm, normalized to the display level at 1000 C.
	float red = emissivity * smoothstep(onset_c, 650.0, temperature_c)
		* exp(22135.0 * (1.0 / 1273.15 - 1.0 / kelvin));
	float tint = smoothstep(650.0, 1100.0, temperature_c);
	vec3 glow = red * mix(vec3(1.0, 0.025, 0.002), vec3(1.0, 0.36, 0.045), tint);
	ALBEDO = OUTPUT_IS_SRGB ? pow(glow, vec3(1.0 / 2.2)) : glow;
	ALPHA = 1.0;
}
