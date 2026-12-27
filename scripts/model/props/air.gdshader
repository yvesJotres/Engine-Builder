shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 exhaust;
uniform vec4 rear;
uniform vec4 front;

float plume(vec2 uv, vec4 source, float aspect) {
	if (source.w <= 0.0) return 0.0;
	vec2 p = (source.xy-uv)*vec2(aspect,1.0)/source.z;
	float mask = smoothstep(0.0,0.22,p.y)*(1.0-smoothstep(0.35,1.6,p.y));
	return mask*source.w*exp(-7.0*p.x*p.x)*sin(p.y*23.0-TIME*8.0+sin(p.x*14.0+TIME*3.0));
}
void fragment(){
	float ratio = SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
	float wave = plume(SCREEN_UV,exhaust,ratio)+plume(SCREEN_UV,rear,ratio)+plume(SCREEN_UV,front,ratio);
	vec3 c = texture(scene,SCREEN_UV+vec2(wave*0.0012,0.0)).rgb;
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.005837))+floor(TIME*24.0)*0.013));
	COLOR = vec4(c+(grain-0.5)*0.009,1.0);
}
