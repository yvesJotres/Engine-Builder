shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

uniform float heat;
uniform float glow;
uniform float flash;
uniform float progress;
uniform float phase;
varying vec3 point;
varying flat vec3 observer;

void vertex() {
	point = VERTEX;
	observer = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
}

void fragment() {
	// Integrate across the chord of the current piston-to-head volume.
	vec3 ray = normalize(point-observer);
	float a = max(dot(ray.xz,ray.xz),0.000001);
	float b = dot(point.xz,ray.xz);
	float side = (sqrt(max(0.,b*b+a*(1.-dot(point.xz,point.xz))))-b)/a;
	float cap = (0.5-sign(ray.y)*point.y)/max(abs(ray.y),0.000001);
	float step_size = min(side,cap)/10.;
	vec3 p = point+ray*step_size*0.5;
	float transmittance = 1.;
	vec3 light = vec3(0.);
	for (int i=0;i<10;i++) {
		float down = 0.5-p.y;
		float eddy = sin(p.x*9.+phase)*cos(p.z*11.-phase+down*4.)
			+0.45*sin(p.z*24.+down*9.+phase*2.);
		float distance_to_plug = length(vec3(p.xz,down*mix(1.5,0.42,progress)))+0.074*eddy;
		float gas = 1.-smoothstep(0.72,1.,distance_to_plug);
		float front = smoothstep(0.38,0.78,distance_to_plug);
		vec3 hot = mix(vec3(1.,0.105,0.012),vec3(1.,0.64,0.14),heat);
		vec3 flame = mix(hot,vec3(1.,0.12,0.014),front)*glow*(1.1+0.26*eddy);
		float kernel = exp(-5.*dot(p.xz,p.xz)-2.5*down)*flash;
		float alpha = 1.-exp(-step_size*(gas*glow*2.4+kernel*6.));
		light += transmittance*alpha*(flame+kernel*vec3(1.2,2.8,6.));
		transmittance *= 1.-alpha;
		p += ray*step_size;
	}
	ALPHA = 1.-transmittance;
	ALBEDO = light/max(ALPHA,0.0001);
}
