shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D billows : repeat_enable, filter_linear;
uniform float strength;
uniform float phase;
varying vec3 entry;
varying flat vec3 eye;
void vertex() {
	entry = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
}
void fragment() {
	vec3 ray = normalize(entry-eye);
	vec3 exits = (1.-sign(ray)*entry)/max(abs(ray),vec3(0.00001));
	float span = min(exits.x,min(exits.y,exits.z));
	vec3 mid = entry + ray*span*0.5;
	float t = (1.-mid.z)*0.5;
	float mask = (1.-smoothstep(0.14,0.72,length(mid.xy)))*smoothstep(0.,0.09,t)*(1.-smoothstep(0.23,1.,t));
	vec2 uv = vec2(t*0.85-phase,mid.x*0.27+mid.y*0.24);
	vec2 distortion = vec2(texture(billows,uv).r,texture(billows,uv.yx+0.25).r)-0.5;
	ALBEDO = texture(scene,SCREEN_UV+distortion*0.009*mask*strength).rgb;
	ALPHA = mask*strength*min(span,1.);
}
