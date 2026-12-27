// Automotive finishes in local coordinates. The pigment, flake distribution
// and clear layer share one lighting pass. Optical coefficients are estimates.
uniform vec4 pigment : source_color;
uniform int finish;
uniform sampler2D flakes : repeat_enable, filter_linear_mipmap;
uniform sampler2D peel : repeat_enable, filter_linear_mipmap;
uniform sampler2D decals : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 uv_transform = vec4(1.,1.,0.,0.);
varying vec3 local_position;
varying vec3 local_normal;

void vertex(){
	local_position = VERTEX;
	local_normal = NORMAL;
}

// Blend slopes in the part's coordinate frame. Neither the tank seams nor
// procedural fairings need authored tangent data.
vec4 surface_field(sampler2D field, vec3 p, vec3 weight) {
	vec3 x = texture(field,p.zy).rgb;
	vec3 y = texture(field,p.xz).rgb;
	vec3 z = texture(field,p.xy).rgb;
	vec3 tilt = vec3(0.,x.g-.5,x.r-.5)*weight.x+
		vec3(y.r-.5,0.,y.g-.5)*weight.y+vec3(z.r-.5,z.g-.5,0.)*weight.z;
	return vec4(tilt,dot(vec3(x.b,y.b,z.b),weight));
}

void fragment(){
	vec3 weight = pow(abs(normalize(local_normal)),vec3(4.0));
	weight /= max(dot(weight,vec3(1.)),0.0001);
	vec4 grain = surface_field(flakes,local_position*2.3,weight);
	vec4 ripple = surface_field(peel,local_position*0.89,weight);
	vec3 n = normalize(NORMAL);
	if(dot(n,VIEW)<0.) n = -n;
	float angle = 1.-clamp(dot(n,VIEW),0.,1.);
	vec4 art = texture(decals,UV*uv_transform.xy+uv_transform.zw);
	vec3 base = pigment.rgb*art.rgb;
	float sparkle = smoothstep(.63,.94,grain.w);
	float tilt = 0.32;
	float gloss = 0.15;
	if(finish==0){
		// Aluminium flakes scatter a neutral component through the basecoat.
		ALBEDO = mix(base,vec3(0.78),.048+.13*sparkle)*(1.08-.34*angle);
		METALLIC = .57+.32*sparkle;
		ROUGHNESS = .32-.12*sparkle+.06*(grain.w-.5);
	} else if(finish==1){
		// Mica shifts from warm pearl face-on to a cooler grazing reflection.
		vec3 mica = mix(vec3(1.,.81,.56),vec3(.39,.68,1.),smoothstep(.08,.72,angle));
		float coat = .045+.19*angle+.055*sparkle;
		ALBEDO = mix(base,mica,coat);
		METALLIC = .24+.13*sparkle;
		ROUGHNESS = .29-.05*sparkle;
		tilt = .14;
		gloss = .13;
	} else {
		// A longer light path through a transparent dye deepens the colour
		// towards the edge of the silver ground coat.
		vec3 dye = pow(max(base,vec3(.0004)),vec3(.78+angle*1.12));
		ALBEDO = dye*(1.13+.30*sparkle);
		METALLIC = .44;
		ROUGHNESS = .245-.035*sparkle;
		tilt = .11;
		gloss = .105;
	}
	vec3 slope = mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*(grain.xyz*tilt+ripple.xyz*.58);
	NORMAL = normalize(n+slope-n*dot(slope,n));
	CLEARCOAT = 1.;
	CLEARCOAT_ROUGHNESS = gloss;
#ifdef TRANSLUCENT_SHELL
	ALPHA = pigment.a*art.a;
#endif
}
