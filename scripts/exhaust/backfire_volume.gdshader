shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

uniform sampler2D background : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D solids : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D turbulence : repeat_enable, filter_linear;
uniform float age;
uniform float heat;
uniform float power;
uniform float phase;
uniform int samples = 20;
varying vec3 entry;
varying flat vec3 eye;
varying vec3 view_entry;

void vertex() {
	entry = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0., 0., 0., 1.)).xyz;
	view_entry = (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
}

// Two slices of a periodic noise lattice, interpolated along the jet.
float noise3(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 uv = cell.xy + f.xy + vec2(17., 31.)*cell.z + 0.5;
	return mix(textureLod(turbulence, uv/128., 0.).r,
		textureLod(turbulence, (uv+vec2(17.,31.))/128., 0.).r, f.z);
}

void fragment() {
	// March through the local [-1,1] bounds, from the near face to the far face.
	vec3 ray = normalize(entry-eye);
	vec3 exits = (1.0-sign(ray)*entry)/max(abs(ray), vec3(0.00001));
	float depth = textureLod(solids,SCREEN_UV,0.).r;
	vec3 ndc = vec3(SCREEN_UV*2.-1., OUTPUT_IS_SRGB ? depth*2.-1. : depth);
	vec4 obstacle = INV_PROJECTION_MATRIX * vec4(ndc,1.);
	float clearance = length(entry-eye)*max(0.,obstacle.z/(obstacle.w*view_entry.z)-1.);
	float stride = min(clearance,min(exits.x,min(exits.y,exits.z)))/float(samples);
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.005837))+phase));
	vec3 pos = entry + ray*stride*grain;
	vec3 radiance = vec3(0.);
	float transmission = 1.;
	float haze = 0.;
	for (int i=0; i<samples; i++) {
		float t = (1.-pos.z)*0.5;
		vec3 flow = vec3(pos.xy*3.2, t*8.-phase);
		float eddy = noise3(flow)-0.5;
		float detail = noise3(flow*2.7+phase*0.4)-0.5;
		vec2 center = t*vec2(0.27*sin(phase+t*9.), 0.20*cos(phase*1.3+t*14.));
		vec2 q = pos.xy-center;
		float r = length(q) + (0.12+0.47*t)*(eddy+0.65*detail);
		// Nested conical density fields, with a short hot core and a longer turbulent sheath.
		float width = (0.39+0.22*smoothstep(0.,0.17,t))*(1.-t);
		float outer = 1.-smoothstep(width*0.55,width+0.10,r);
		float core = 1.-smoothstep(0.,0.34*max(0.,1.-1.65*t)+0.006,r);
		core *= 1.-smoothstep(0.28,0.62,t);
		float envelope = smoothstep(0.,0.025,t)*(1.-smoothstep(0.64,0.98,t));
		// The pulse breaks free of the lip and stretches as it mixes with air.
		float trail = 0.35*smoothstep(0.37,0.95,age);
		envelope *= smoothstep(trail-0.06,trail+0.04,t+0.10*eddy);
		float tongues = smoothstep(-0.38,0.09,eddy+detail*0.54+0.43-t*0.72);
		float density = envelope*(outer*tongues+core)*(1.+0.7*eddy+0.35*detail);
		// Approximate optical depth from the emitting axis to the outer gas.
		float shadow = exp(-density*max(r,0.)*1.6);
		float hot = clamp(outer*0.56+core*0.53+heat*0.14-0.32*t+0.19*eddy,0.,1.);
		vec3 tint = mix(vec3(0.045,0.15,1.),vec3(1.,0.019,0.003),smoothstep(0.18,0.37,hot));
		tint = mix(tint,vec3(1.,0.30,0.018),smoothstep(0.38,0.72,hot));
		tint = mix(tint,vec3(1.,0.93,0.72),smoothstep(0.74,1.,hot));
		float root = (1.-smoothstep(0.02,0.31,t))*(1.-core);
		tint = mix(tint,vec3(0.085,0.29,1.0),root);
		// Integrate extinction front to back. Dense near-side gas attenuates the far side.
		float absorbed = 1.-exp(-density*stride*2.6);
		radiance += transmission*absorbed*tint*(0.75+hot*hot*3.2)*shadow;
		transmission *= 1.-absorbed;
		haze += stride*(1.-smoothstep(width, width+0.32,r))*envelope*(eddy+detail*0.35);
		pos += ray*stride;
	}
	float fade = (1.-age)*power;
	float bend = haze*heat*fade;
	float alpha = clamp((1.-transmission)*fade+abs(bend)*1.8,0.,1.);
	if(alpha < 0.002) discard;
	vec2 offset = vec2(bend,-bend*0.6)*0.013;
	vec3 behind = texture(background,SCREEN_UV+offset).rgb;
	ALBEDO = behind*(1.-(1.-transmission)*fade/alpha)+radiance*fade/alpha;
	ALBEDO += (grain-0.5)*0.012;
	ALPHA = alpha;
}
