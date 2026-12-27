shader_type particles;
render_mode disable_force, disable_velocity;

uniform float jet_speed;
uniform float mouth;
uniform float wind;
uniform float lift;
uniform float soot_share;
uniform float opacity;
uniform float spread;

float random_value(float x) {
	return fract(sin(x)*43758.5453);
}

void start() {
	float seed = float(NUMBER % 8192u)+float(RANDOM_SEED % 4096u);
	if (random_value(seed+71.2) > AMOUNT_RATIO) { ACTIVE = false; }
	float theta = random_value(seed+3.4)*TAU;
	vec2 radial = vec2(cos(theta),sin(theta))*sqrt(random_value(seed+12.2));
	TRANSFORM = EMISSION_TRANSFORM;
	TRANSFORM[3].xyz += mat3(EMISSION_TRANSFORM)*vec3(radial*mouth*0.72,0.);
	VELOCITY = mat3(EMISSION_TRANSFORM)*vec3(radial*spread,-1.)*jet_speed;
	float carbon = 1.-step(soot_share,random_value(seed+20.7));
	COLOR = vec4(mix(vec3(0.80,0.85,0.91),vec3(0.009,0.008,0.008),carbon),opacity*mix(0.105,0.68,carbon));
	CUSTOM = vec4(theta,0.,mouth*(0.75+0.65*random_value(seed+2.)),lift);
}

void process() {
	float previous = CUSTOM.y*LIFETIME;
	CUSTOM.y += DELTA/LIFETIME;
	float age = CUSTOM.y;
	float swirl = CUSTOM.x+age*7.;
	// Strong entrainment in the jet, then slow buoyant drift in room air.
	vec3 drift = vec3(sin(swirl),0.0,cos(swirl))*0.68;
	drift.y = CUSTOM.w*(0.8+0.24*sin(swirl*1.7));
	// VELOCITY retains the birth pulse. Integrate v(x)=v0/(1+x/L)
	// analytically, with a fading momentum term as the puff disperses.
	// L and mixing time are estimates. At the lip dx/dt is exactly v0.
	float v0 = max(length(VELOCITY),0.0001);
	float L = 6.0*mouth;
	vec2 times = vec2(previous,previous+DELTA);
	vec2 travel = L*(sqrt(1.+2.*v0*0.22*(1.-exp(-times/0.22))/L)-1.);
	vec3 axis = VELOCITY/v0;
	drift += wind*axis;
	TRANSFORM[3].xyz += axis*(travel.y-travel.x)+drift*DELTA*smoothstep(0.,0.18,age);
	float diameter = CUSTOM.z*(1.3+6.*sqrt(age))+age*0.8;
	TRANSFORM[0].xyz = vec3(diameter,0.,0.);
	TRANSFORM[1].xyz = vec3(0.,diameter,0.);
	TRANSFORM[2].xyz = vec3(0.,0.,diameter);
}
