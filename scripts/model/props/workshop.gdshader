shader_type sky;
uniform sampler2D workshop : source_color, filter_linear, repeat_enable;
uniform bool srgb_output;

void sky(){
	vec3 dir = normalize(EYEDIR);
	vec2 uv = vec2(atan(dir.x,dir.z)/TAU + 0.21,acos(clamp(dir.y,-1.0,1.0))/PI);
	vec3 light = texture(workshop,uv).rgb;
	if (AT_CUBEMAP_PASS) {
		COLOR = light*0.19;
	} else {
		// Preserve bright light sources while keeping the bay behind the vehicle subdued.
		COLOR = min(light*0.073,vec3(3.2));
	}
	if (srgb_output) COLOR = sqrt(COLOR);
}
