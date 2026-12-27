shader_type spatial;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap;
uniform sampler2D mirror : filter_linear_mipmap, repeat_disable;
uniform bool reflecting;
uniform bool dyno;
uniform vec2 axles;
uniform vec2 deck_half_size;
varying vec2 floor_pos;

void vertex(){
	floor_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment(){
	vec2 p = floor_pos;
	float dz = min(abs(p.y-axles.x),abs(p.y-axles.y));
	vec2 deck = abs(p - vec2(0.0, (axles.x + axles.y) * 0.5)) - deck_half_size;
	float edge = max(deck.x, deck.y);
	if(dyno && edge < 0.0) discard;
	vec3 chips = texture(aggregate,p*0.63).rgb;
	vec3 mottling = texture(aggregate,p*0.083).rgb;
	vec3 spill = texture(aggregate,p*0.026+0.36).rgb;
	float oil = smoothstep(0.68,0.79,spill.r*0.68+mottling.b*0.28+chips.g*0.04);
	vec2 seam = abs(fract((p+vec2(5.0,3.0))/14.0)-0.5)*14.0;
	float joint = 1.0-smoothstep(0.012,0.035+fwidth(p.x)+fwidth(p.y),min(seam.x,seam.y));
	float value = (0.55+0.46*mottling.r+0.34*chips.r+0.18*chips.g)*(1.0-0.52*oil-0.32*joint);
	value *= 1.0-0.58*exp(-3.0*p.x*p.x-1.8*dz*dz);
	vec3 base = vec3(0.044,0.052,0.067)*value;
	if(dyno && edge < 0.075) base *= 0.24;
	// Painted bay boundary follows the two axles so it fits each wheelbase.
	vec2 bay = deck - vec2(0.22);
	float boundary = abs(max(bay.x,bay.y));
	float aa = max(fwidth(boundary),0.005);
	float paint = (1.0-smoothstep(0.035,0.11+aa,boundary))
		*smoothstep(0.22,0.50,chips.r+0.18*chips.g)
		*(1.0-0.78*oil)*step(0.01,abs(axles.x-axles.y));
	float black_stripe = smoothstep(0.37,0.55,fract((p.x+p.y)*1.7));
	if(dyno) base = mix(base,mix(vec3(0.031,0.032,0.028),vec3(0.34,0.20,0.035),black_stripe),paint*0.85);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(base) : base;
	// Slab and oil are dielectrics. A filling film smooths the aggregate.
	vec2 slope = texture(relief,p*0.29).rg*2.0-1.0;
	slope += (texture(relief,p*0.86).rg*2.0-1.0)*0.42;
	slope *= mix(0.58,0.085,oil)*(1.0-0.45*paint);
	vec3 bump = normalize(vec3(slope,1.0));
	NORMAL_MAP = bump*0.5+0.5;
	ROUGHNESS = clamp(mix(0.73,0.23,oil)+0.17*(chips.g-0.5)-0.14*paint,0.10,0.94);
	METALLIC = 0.0;
	SPECULAR = mix(0.32,0.53,oil);
	AO = 1.0-0.42*joint;
	if(reflecting){
		vec2 coords = vec2(1.0-SCREEN_UV.x, SCREEN_UV.y)+slope*0.018;
		vec3 bounce = textureLod(mirror,coords,ROUGHNESS*4.0).rgb;
		vec3 n = normalize(mat3(TANGENT,BINORMAL,NORMAL)*bump);
		float facing = clamp(dot(n,VIEW),0.0,1.0);
		float f0 = mix(0.028,0.045,oil);
		float fresnel = f0+(1.0-f0)*pow(1.0-facing,5.0);
		EMISSION = bounce*fresnel*mix(0.32,0.83,oil)*(1.0-joint);
	}
}
