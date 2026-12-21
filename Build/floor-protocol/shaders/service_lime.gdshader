shader_type spatial;
// Salt rising up the mortar in the maintenance gallery. Project in metres
// after cutting the new opening: the two tunnel sections use different UVs.
uniform sampler2D courses : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lime : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 datum;
varying vec2 wall;
varying float height;

void vertex() {
	vec3 position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - datum;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 across;
	vec3 along;
	if (abs(n.y) > 0.74) {
		across = vec3(1.0,0.0,0.0);
		along = vec3(0.0,0.0,-sign(n.y));
	} else {
		across = abs(n.x) > abs(n.z) ? vec3(0.0,0.0,-sign(n.x)) : vec3(sign(n.z),0.0,0.0);
		along = vec3(0.0,1.0,0.0);
	}
	wall = vec2(dot(position,across),-dot(position,along));
	height = position.y;
	// The source mesh has no reliable tangent basis on recut faces.
	TANGENT = normalize(transpose(mat3(MODEL_MATRIX)) * across);
	BINORMAL = normalize(cross(NORMAL,TANGENT));
}

void fragment() {
	vec2 uv = wall * vec2(0.445,0.47);
	vec3 oxide = texture(courses,uv).rgb;
	vec3 orm = texture(pores,uv).rgb;
	vec3 stain = texture(lime,wall*vec2(.31,.23)).rgb;
	float salt = texture(lime,wall*vec2(1.1,.46) + vec2(.29,.1)).g;
	if (OUTPUT_IS_SRGB) {
		oxide = pow(oxide, vec3(2.2));
		stain = pow(stain, vec3(2.2));
		salt = pow(salt,2.2);
	}
	float deposits = smoothstep(.30,.68,stain.g + .34*(salt-.4));
	float tide = 1.0 - smoothstep(.04,.47,height - deposits*.17 - salt*.16);
	float lime_edge = smoothstep(.08,.45,tide) * (1.0 - smoothstep(.48,.71,tide));
	float wet = clamp(tide*.83 + (1.-smoothstep(.36,.64,stain.g))*.17,0.,1.);
	vec3 brick = mix(oxide, vec3(dot(oxide, vec3(.34,.57,.09))),.48);
	brick *= vec3(.84,.86,.84);
	brick = mix(brick, stain*.28, deposits*.51);
	brick += vec3(.06,.065,.052)*lime_edge*salt;
	brick *= 1.-wet*.51;
	ALBEDO = OUTPUT_IS_SRGB ? pow(brick,vec3(.45455)) : brick;
	AO = orm.r;
	ROUGHNESS = clamp(orm.g - wet*.42,.33,.95);
	NORMAL_MAP = texture(relief,uv).xyz;
	NORMAL_MAP_DEPTH = .79;
}
