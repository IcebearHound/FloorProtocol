shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// One coordinate system for the original 12 panes and 16 door inserts.
// A coating belongs to the carriage, a wall belongs to the track, and the
// dispatch booth is farther from the eye. None of them follow screen UV.
uniform sampler2D hall : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D chase : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D droplets : filter_linear_mipmap, repeat_enable;
uniform sampler2D print_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 origin;
uniform float metres;
uniform float seconds;
uniform float cabin_light = 1.0;
uniform float trace;
uniform float hand_x;
uniform float hand_y;
uniform float side;
varying vec3 point;
varying vec3 eye;

void vertex() {
	vec3 centre = origin + vec3(metres, 0., 0.);
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz - centre;
	eye = CAMERA_POSITION_WORLD - centre;
}

vec3 decode_light(vec3 rgb) {
	return OUTPUT_IS_SRGB ? rgb * rgb : rgb;
}

float line(float distance_to_line, float thickness, float soft) {
	return 1.0 - smoothstep(thickness, thickness + soft, abs(distance_to_line));
}

void fragment() {
	bool end = abs(point.x) > 11.14 && abs(point.z) < 1.73;
	bool inward = abs(eye.z) < 1.862 && abs(eye.x) < 11.67;
	vec3 beam = normalize(point - eye);
	vec2 through = end ? beam.zy : beam.xy;
	float incidence = abs(end ? beam.x : beam.z);
	vec2 slope = through / max(.155, incidence);
	vec2 local = end ? point.zy : point.xy;

	// Refracted light in a shallow layer of condensation. Never pan the
	// coating with the train. The second scale breaks up repeating marks.
	vec2 skin = local * vec2(.758,-.758);
	float rain = texture(droplets, skin).r;
	float mist = texture(droplets, skin * .434 - .123).r;
	float bead = smoothstep(.36,.78,rain) + .27 * smoothstep(.42,.84,mist);
	vec2 bend = .016 * vec2(rain-.29,mist-.29);
	float offset = end ? sign(point.x)*point.z : point.x;
	float go = metres + offset;
	float heading = end ? .36 : 1.;
	float track = go * heading;
	if (!inward) {
		track = offset - 1.2;
		slope *= .71;
	}
	float behind = point.z < 0. ? .21 : .637;
	vec2 distance_a = vec2(track,local.y) + slope * 3.25 + bend;
	vec2 distance_b = vec2(track,local.y) + slope * 1.11 + bend;
	vec2 far_uv = distance_a * vec2(.071,-.211) + vec2(behind,.814);
	vec2 near_uv = distance_b * vec2(.113,-.33) + vec2(.333,.97);
	float entering = smoothstep(4.96,8.60,seconds + offset * .26);
	float leaving = smoothstep(29.1,34.35,seconds + offset * .21);
	float underground = inward ? entering * (1.-leaving) : .0;
	vec3 station = decode_light(texture(hall,far_uv).rgb);
	vec3 tunnel = decode_light(texture(chase,near_uv).rgb);
	// Keep the top and bottom of each panorama dark beyond its wall.
	station *= 1. - smoothstep(.417,.499,abs(far_uv.y-.5));
	tunnel *= 1. - smoothstep(.406,.5,abs(near_uv.y-.5));
	float column = 1. - .88 * line(fract(distance_b.x*.23)-.5,.019,.017);
	float posts = 1. - .75 * line(fract(distance_b.x*.339)-.5,.022,.021);
	vec3 beyond = mix(station*.88*column, tunnel*posts*.66, underground);
	float watch = (1.-cabin_light) * .48;
	vec3 col = beyond * (.78-.47*mist) * (1.-watch);
	if (!inward) col *= vec3(.33,.52,.58);

	// Reflections are attached to the opposite interior strip and rails.
	vec2 reflect_at = local + slope * 2.86;
	float lamp = line(reflect_at.y-2.38,.036,.049) * line(fract(reflect_at.x*.296)-.5,.186,.035);
	float tube = line(reflect_at.y-2.17,.012,.024);
	float pole = line(fract(reflect_at.x*.62)-.5,.008,.009);
	float fresnel = pow(1.-incidence,3.);
	col += vec3(.136,.163,.157) * cabin_light * (.58*lamp+.13*tube+.067*pole);
	col += vec3(.059,.076,.091) * fresnel * (.28+.42*cabin_light);
	col += vec3(.032,.055,.062) * (.115 + mist*mist*.81 + rain*.13) * (.44+.56*cabin_light);
	col += bead * (.18*sqrt(max(col,vec3(0.))) + vec3(.017,.025,.029)*cabin_light);

	// A print blooms at the knock. The person in the aisle and this residue
	// share the host's recognition timestamp, including a late join.
	if (inward && !end && point.z * side > 0. && trace > 0.) {
		vec2 uv = vec2((point.x-hand_x)*side, hand_y-point.y);
		uv = mat2(vec2(.966,.259),vec2(-.259,.966))*uv;
		uv = uv * vec2(3.55,2.84) + vec2(.5);
		float print_density = texture(print_tex,uv).r;
		float reveal = (1.-smoothstep(.6,1.,length(uv-.5))) * trace;
		col = mix(col, vec3(.294,.417,.428), print_density * reveal);
	}
	float dusk = .69 + .31*smoothstep(.99,1.27,local.y);
	col = min(vec3(1.5),col*dusk);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(col,vec3(0.))) : col;
}
