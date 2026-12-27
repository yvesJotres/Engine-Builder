shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 steel : source_color = vec4(0.45,0.45,0.48,1.0);
uniform float anisotropy : hint_range(0.0,1.0) = 0.91;
varying vec2 plane;
varying float face;

void vertex() {
	// The axle is local X for both sides and both R1M rings.
	plane = VERTEX.yz;
	face = abs(NORMAL.x);
	vec3 radial = normalize(vec3(0.,plane));
	TANGENT = face > 0.5 ? radial : vec3(1.,0.,0.);
	BINORMAL = normalize(cross(NORMAL,TANGENT));
}

// Band-limit the turning marks as their spacing drops below a pixel.
float groove(float r, float footprint, float frequency) {
	float s = r*frequency;
	// Vary the depth and spacing of adjacent grooves without an angular seam.
	vec2 h = fract(vec2(floor(s),floor(s)+1.)*0.1031);
	h *= h+33.33;
	h = fract(h*(h+h));
	float signal = mix(h.x,h.y,smoothstep(0.,1.,fract(s)))*2.-1.;
	return signal*(1.-smoothstep(0.29,0.96,frequency*footprint));
}

void fragment() {
	float r = length(plane);
	float pixel = fwidth(r);
	float track = smoothstep(0.85,0.99,face);
	float broad = groove(r,pixel,14.3);
	float lines = groove(r,pixel,32.7)+0.55*groove(r,pixel,61.4)+0.33*groove(r,pixel,121.7);
	float wear = track*(0.031*broad + 0.046*lines);
	ALBEDO = steel.rgb*(mix(0.60,1.23,track)+wear);
	METALLIC = mix(0.62,0.91,track);
	ROUGHNESS = mix(0.56,0.32,track)+wear;
	// A lathe cuts around the circumference, so microfacet slopes vary
	// most across the grooves, along the outward radial tangent.
	ANISOTROPY = track*anisotropy;
	ANISOTROPY_FLOW = vec2(1.0,0.0);
	vec3 n = normalize(NORMAL);
	if (dot(n,VIEW)<0.0) n = -n;
	vec3 radial = normalize(TANGENT);
	NORMAL = normalize(n+radial*track*(0.009*lines+0.004*broad));
}
