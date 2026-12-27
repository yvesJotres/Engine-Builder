shader_type spatial;
render_mode cull_disabled;

uniform vec4 paint : source_color = vec4(0.60, 0.61, 0.58, 1.0);
uniform vec4 skirting : source_color = vec4(0.24, 0.29, 0.30, 1.0);
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform sampler2D variation : repeat_enable, filter_linear_mipmap;
uniform float ribs = 1.0;
uniform bool two_tone = true;
varying vec3 panel_position;
varying float across;

void vertex() {
	panel_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	across = VERTEX.x + VERTEX.z;
}

void fragment() {
	vec2 panel = vec2(across, panel_position.y);
	vec3 weather = texture(variation, panel * vec2(0.08, 0.045)).rgb;
	float height_above_slab = panel_position.y + 2.0;
	float rolled_edge = fract(panel.y * ribs);
	float seam = smoothstep(0.76, 0.89, rolled_edge) * (1.0 - smoothstep(0.91, 0.99, rolled_edge));
	seam *= 1.0 - smoothstep(0.15, 0.65, fwidth(panel.y * ribs));
	float edge_highlight = smoothstep(0.51, 0.73, rolled_edge) * (1.0 - smoothstep(0.78, 0.85, rolled_edge));
	edge_highlight *= 1.0 - smoothstep(0.15, 0.65, fwidth(panel.y * ribs));
	vec3 finish = mix(paint.rgb, skirting.rgb, two_tone ? 1.0 - smoothstep(7.4, 7.45, height_above_slab) : 0.0);
	float wear = texture(variation, panel * 0.62).r;
	float grime = (1.0 - smoothstep(0.0, 5.0, height_above_slab)) * (1.0 - weather.r);
	ALBEDO = finish * (0.74 + 0.31 * weather.r + 0.08 * wear - 0.32 * seam + 0.09 * edge_highlight - 0.49 * grime);
	// Use a screen-space height gradient on the folded sheet. Gables
	// and procedural wall meshes do not all have tangent arrays.
	float grain = texture(relief,panel*0.57).a-0.5;
	float fold = cos(6.2831853*(rolled_edge-0.88));
	float height = 0.002*grain-0.009*fold*(1.0-smoothstep(0.04,0.22,fwidth(panel.y*ribs)));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 u = cross(dy,NORMAL);
	vec3 v = cross(NORMAL,dx);
	float det = dot(dx,u);
	vec3 gradient = (u*dFdx(height)+v*dFdy(height))*sign(det)/max(abs(det),0.000001);
	NORMAL = normalize(NORMAL-gradient);
	ROUGHNESS = clamp(0.46+0.29*grime+0.14*wear-0.16*seam,0.25,0.92);
	METALLIC = two_tone ? 0.04 : 0.52;
	AO = 1.0-0.28*seam;
}
