shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.);
uniform bool streak = false;
void fragment() {
	vec2 p = UV*2.-1.;
	float edge = dot(p,p);
	if (!streak) {
		float ripple = sin(7.*p.x+3.*p.y+TIME*3.)*cos(5.*p.y-2.*p.x-TIME*2.);
		edge += 0.19*ripple+0.05*sin(17.*p.x+9.*p.y+TIME*4.);
	}
	ALBEDO = COLOR.rgb*tint.rgb*(streak ? 3.8 : 1.);
	ALPHA = COLOR.a*tint.a*(1.-smoothstep(0.0,1.,edge));
}
