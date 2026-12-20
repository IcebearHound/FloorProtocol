shader_type spatial;
// Every fold gets a strip of the same piece of sawn ash. Coordinates in
// metres continue across the four cuts around the inspection opening.
uniform sampler2D ash : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 half_board;
uniform vec4 mapping;
uniform float cut;
uniform float flex = 0.0;
varying vec2 face;
varying vec2 grain_uv;

void vertex() {
	face = VERTEX.xy;
	vec2 wrapped = face + NORMAL.xy * (VERTEX.z - .036);
	grain_uv = wrapped * mapping.xy + mapping.zw;
	float along = clamp(face.x / max(half_board.x, 0.001), -1., 1.);
	VERTEX.z -= flex * (1. - along * along);
}

void fragment() {
	// Read the scan in its original colour space. Use the fibres to break
	// up the cut edge and the roughness of what little varnish remains.
	vec3 scan = texture(ash, grain_uv).rgb;
	float field = textureLod(ash, grain_uv, 4.0).g;
	float fibre = scan.g - field;
	vec2 edge = half_board - abs(face);
	float dist = min(edge.x, edge.y);
	float wear = 1.0 - smoothstep(.001, .006 + .031 * max(fibre, 0.0), dist);
	float rim = 1.0 - smoothstep(.0, .003, dist);
	vec3 timber = scan * vec3(1.09, 1.16, 1.22) + fibre * .43;
	timber *= .98 + .082 * sin(2.4 * cut);
	timber = mix(timber, vec3(.80, .63, .42), wear * clamp(.34 + fibre * 5., .02, .83));
	timber *= 1. - .29 * rim;
	vec3 wood = pow(clamp(timber, vec3(.01), vec3(1.)), vec3(2.2));
	ALBEDO = OUTPUT_IS_SRGB ? pow(wood, vec3(.4545)) : wood;
	ROUGHNESS = clamp(.73 - 1.5 * fibre + wear * .18, .45, .94);
	SPECULAR = 0.27;
}
