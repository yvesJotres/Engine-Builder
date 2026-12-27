shader_type spatial;
render_mode cull_disabled;

// Local coordinates on the existing swept wall. Express the light falloff
// in bore radii so the same finish works on small tips and wide outlets.
uniform vec3 lip;
uniform vec3 axis;
uniform float radius;
uniform float exposure = 1.0;
varying vec3 local;
varying vec3 inward;

void vertex() {
	local = (VERTEX-lip)/radius;
	inward = NORMAL;
}

void fragment() {
	float depth = max(0.0,-dot(local,axis));
	float opening = 1.0/(1.0+depth*depth*1.55);
	float light = exposure*opening;
	// Soot collects farther inside. Fine circumferential marks stay fixed
	// to the metal as the camera moves.
	float grain = sin(93.0*depth+2.8*sin(depth*21.0)+dot(inward,vec3(4.,2.,3.)));
	grain *= 1.0-smoothstep(0.005,0.035,fwidth(depth));
	float deposit = smoothstep(0.0,2.2,depth+0.035*grain);
	vec3 steel = mix(vec3(0.24,0.215,0.196),vec3(0.039,0.033,0.03),deposit);
	ALBEDO = steel*(1.0+0.07*grain)*light;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO,vec3(1.0/2.2));
		AO = sqrt(light);
	} else {
		AO = light;
	}
	ROUGHNESS = mix(0.46,0.93,deposit);
	METALLIC = 0.54*(1.0-deposit);
	SPECULAR = 0.38*light;
	AO_LIGHT_AFFECT = 0.86;
}
