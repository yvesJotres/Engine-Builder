shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D solids : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D billows : repeat_enable, filter_linear_mipmap;
varying vec2 state;

void vertex() {
	state = INSTANCE_CUSTOM.xy;
	float diameter = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0]*diameter,INV_VIEW_MATRIX[1]*diameter,INV_VIEW_MATRIX[2]*diameter,MODEL_MATRIX[3]);
}
void fragment() {
	float age = state.y;
	float angle = state.x+age*1.4;
	vec2 p = UV*2.-1.;
	vec2 q = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*p;
	vec2 uv = q*0.29+vec2(state.x,age*0.19);
	float n = texture(billows,uv).r*0.68+texture(billows,uv*2.4-age*0.3).r*0.32;
	float edge = 1.-smoothstep(0.08,1.,length(p)+(0.45-n)*0.68);
	float depth = textureLod(solids,SCREEN_UV,0.).r;
	vec4 surface = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,OUTPUT_IS_SRGB ? 2.*depth-1. : depth,1.);
	float soft = smoothstep(0.,0.13,VERTEX.z-surface.z/surface.w);
	float life = smoothstep(0.,0.009,age)*(1.-smoothstep(0.12,1.,age));
	ALBEDO = COLOR.rgb*(0.68+0.36*n);
	ALPHA = COLOR.a*edge*life*soft*smoothstep(0.17,0.68,n);
}
