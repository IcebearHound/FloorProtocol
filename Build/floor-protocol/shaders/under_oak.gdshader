shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Surface detail is in the sculpt's coordinates. The fingers can unfold
// independently; the fine creases and nail beds must not swim over them.
uniform sampler2D salt : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D twill : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 elbow_arc = vec3(0.0);
varying vec3 local_point;
varying vec3 local_axis;

void vertex() {
	local_point = VERTEX;
	local_axis = NORMAL;
	// The sleeve is authored from x=0 (wrist) to x=.1 (opening).
	// Leave both sockets fixed as the arm hooks around the raised rim.
	float along = VERTEX.x * 10.0;
	VERTEX += elbow_arc * smoothstep(.07,.81,along) * (1.0-smoothstep(.81,1.0,along));
}

void fragment() {
	vec3 p = local_point;
	// Apply the ink, worn wool and capillary detail in rest space. The
	// lengthening forearm uses its own scale, not 10 cm finger coordinates.
	float sleeve = 1.0 - smoothstep(0.29, 0.53, COLOR.a);
	float nail = smoothstep(0.74, 0.96, COLOR.a);
	float long_axis = 1.0 - smoothstep(.50, .69, COLOR.a);
	p.x *= mix(1.0, 6.7, long_axis);
	vec3 weights = abs(local_axis);
	weights *= weights;
	weights /= max(0.001, dot(weights, vec3(1.0)));
	vec2 detail = texture(salt, p.zy * vec2(2.4,7.0)).rg * weights.x
		+ texture(salt, p.xz * vec2(2.4,7.0)).rg * weights.y
		+ texture(salt, p.xy * vec2(2.4,7.0)).rg * weights.z;
	float spot;
	float grain = texture(twill, vec2(p.x*1.33, (p.z+p.y)*2.3)).r;
	if (OUTPUT_IS_SRGB) { detail *= detail; grain *= grain; }
	spot = smoothstep(.27,.6,detail.r);
	float net = sin(p.x*99.0 + sin(83.0*p.y + p.z*38.0) + 2.9*detail.r + p.z*78.0);
	float vein = smoothstep(0.91, 0.99, net) * smoothstep(.3,.63,detail.g);
	float dry = 0.85 + .46*spot;
	vec3 tissue = COLOR.rgb * (dry - vein*.35);
	vec3 wax = mix(vec3(1.05,1.01,.84), vec3(.66,.37,.54), (1.-spot)*.62);
	tissue *= mix(wax,vec3(1.12,.83,.66),nail);
	float stitch = smoothstep(.65,.92,cos(p.x*548.0)) * smoothstep(.4,.98,sin((p.z-p.y)*215.0));
	vec3 canvas = COLOR.rgb * clamp(.34 + 5.64*grain + stitch*.26,.41,2.39);
	vec3 pigment = mix(tissue,canvas,sleeve);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(pigment) : pigment;
	ROUGHNESS = mix(.72-.27*nail+.10*detail.g,.92,sleeve);
	SPECULAR = mix(.18+.14*nail,.12,sleeve);
}
