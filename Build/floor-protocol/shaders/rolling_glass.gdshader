shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, depth_draw_never;

// One coordinate system for the original 12 panes and 16 door inserts.
// All 28 inserts are closed solids: only shade the first surface. Drawing
// both faces would double the tint and split the hand at grazing angles.
uniform sampler2D hall : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D chase : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D droplets : filter_linear_mipmap, repeat_enable;
uniform sampler2D print_tex : filter_linear_mipmap, repeat_disable;
uniform vec3 origin;
uniform float metres;
uniform float seconds;
uniform bool open_track = false;
uniform bool island = false;
uniform float portal;
uniform vec3 outer_lamp;
uniform vec3 ledge_lamp;
uniform float lamp_pitch;
uniform int lamp_count;
uniform float cabin_light = 1.0;
// Inspection only: one far pane. Independent from the passenger's
// handprint, window lights and rain on the moving train.
uniform vec3 false_pane = vec3(0.);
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
	// In the passenger viewport the boarding side faces -Z. Restore car
	// coordinates for the rain, lamp reflections and surviving handprint.
	if (island) {
		point.xz = -point.xz;
		eye.xz = -eye.xz;
	}
}

vec3 decode_light(vec3 rgb) {
	return OUTPUT_IS_SRGB ? rgb * rgb : rgb;
}

float line(float distance_to_line, float thickness, float soft) {
	return 1.0 - smoothstep(thickness, thickness + soft, abs(distance_to_line));
}

// Project onto the two actual wall planes. Light caught in the moisture
// follows the lens, including across a door seam, not a looping clock.
vec3 scattered_light(vec2 slope, vec2 bend, float bead) {
	bool outer = point.z < 0.;
	vec3 first = outer ? outer_lamp : ledge_lamp;
	vec2 gap = point.xy + vec2(metres, 0.) + slope*abs(first.z-point.z) - first.xy + bend;
	float pitch = 2.*lamp_pitch;
	float last = floor((float(lamp_count) - (outer ? 1. : 2.)) * .5);
	gap.x -= pitch * clamp(round(gap.x / pitch), 0., last);
	gap.x = max(0., abs(gap.x) - (outer ? .203 : .459));
	vec2 r = gap * vec2(3.1, 4.9);
	float haze = 1. / (1. + dot(r,r));
	vec3 tint = outer ? vec3(1.,.41,.126) : vec3(.43,.88,.78);
	return tint * haze * haze * (.082 + .21*bead);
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
	float fresnel = pow(1.-clamp(incidence,0.,1.),3.);
	float depth = metres + point.x - portal;
	float shade = smoothstep(-1.82, 2.64, depth);
	float opacity = 1.;
	vec3 col = vec3(0.);
	if (open_track || (island && !end && point.z > 0.)) {
		// B10 is continuous from the glazed platform to the last ring.
		// Let its actual lights, pillars and wall openings occlude each
		// other through the side AND end windows. No screen texture copy.
		if (inward) {
			opacity = .16 + .19*mist + .31*fresnel + .065*shade + .12*bead;
			opacity += .16*(1.-cabin_light);
			opacity = min(.87,opacity);
			if (open_track && !end) col = scattered_light(slope,bend,bead);
		} else {
			// The last two bands of the platform canopy slip off the
			// departing car. The passengers stay silhouettes behind them.
			opacity = .68 + .12*mist + .18*fresnel;
			vec2 canopy = vec2(metres + point.x, point.y) + slope*2.25 + bend;
			float strip = line(abs(canopy.y-3.94)-.076,.033,.046);
			float lengthwise = line(mod(canopy.x+2.,4.)-2.,1.19,.14);
			col = vec3(.061,.114,.108)*strip*lengthwise*(1.-shade);
		}
	} else {
		// Compact passage, or the far side of the island without a 3D track.
		float offset = end ? sign(point.x)*point.z : point.x;
		float track = (metres + offset) * (end ? .36 : 1.);
		if (!inward) {
			track -= 1.2;
			slope *= .71;
		}
		vec2 far_at = vec2(track,local.y) + slope * 3.25 + bend;
		vec2 near_at = vec2(track,local.y) + slope * 1.11 + bend;
		vec2 far_uv = far_at * vec2(.071,-.211) + vec2(point.z < 0. ? .21 : .637,.814);
		vec2 near_uv = near_at * vec2(.113,-.33) + vec2(.333,.97);
		float entering = smoothstep(4.96,8.60,seconds + offset * .26);
		float leaving = smoothstep(29.1,34.35,seconds + offset * .21);
		float underground = inward ? entering * (1.-leaving) : 0.;
		vec3 station = decode_light(texture(hall,far_uv).rgb);
		vec3 tunnel = decode_light(texture(chase,near_uv).rgb);
		station *= 1. - smoothstep(.417,.499,abs(far_uv.y-.5));
		tunnel *= 1. - smoothstep(.406,.5,abs(near_uv.y-.5));
		float column = 1. - .88 * line(fract(near_at.x*.23)-.5,.019,.017);
		float posts = 1. - .75 * line(fract(near_at.x*.339)-.5,.022,.021);
		col = mix(station*.88*column, tunnel*posts*.66, underground);
		col *= (.78-.47*mist) * (.52+.48*cabin_light);
		if (!inward) col *= vec3(.33,.52,.58);
	}

	// The three pendant pairs are on the centre line. Their reflection
	// grows clearer once the bright platform has passed each window.
	vec2 reflect_at = local + slope * abs(point.z) + bend;
	float fixture = clamp(round(reflect_at.x / 4.32), -1., 1.);
	vec2 blur = clamp(fwidth(reflect_at), vec2(.01), vec2(.18));
	float lamp = line(reflect_at.y-2.137,.028,.041+blur.y)
			* line(reflect_at.x-4.32*fixture,.53+.12*abs(fixture),.048+blur.x);
	vec2 rail_at = local + slope * (abs(point.z)-.883) + bend;
	float tube = line(rail_at.y-2.395,.011,.024+blur.y);
	float pole = line(abs(rail_at.x)-3.5,.009,.02+blur.x);
	if (inward && !end) {
		float reflection = open_track ? .51+.84*shade : 1.;
		col += vec3(.17,.18,.147) * cabin_light * reflection * (.61*lamp+.13*tube+.088*pole);
	}
	col += vec3(.059,.076,.091) * fresnel * (.28+.42*cabin_light);
	col += vec3(.032,.055,.062) * (.115 + mist*mist*.81 + rain*.13) * (.44+.56*cabin_light);
	col += bead * (.18*sqrt(max(col,vec3(0.))) + vec3(.017,.025,.029)*cabin_light);

	if (false_pane.x > .5 && !end && point.z < 0.) {
		float x = point.x*false_pane.y;
		float t = false_pane.z;
		float pane = 1.-smoothstep(.61,.78,abs(x-.34));
		float veil = 0.;
		if (false_pane.x < 1.5) {
			// The reflected pole leans towards the observer; the steel
			// one stays plumb. Only the copy sways when the car settles.
			float phantom = x+.19*slope.x-.39-.17*(point.y-1.45)-.059*sin(t*2.34);
			veil = .68*line(phantom,.009,.021)+.31*line(phantom-.036,.005,.016);
		} else if (false_pane.x < 2.5) {
			float breath = .88+.12*sin(2.72*t);
			vec2 print_at = vec2(x-.36,point.y-1.47)*vec2(3.5,5.);
			veil = (1.-smoothstep(.41,1.22,length(print_at)/breath))*(.38+mist+.36*bead);
		} else {
			float height = point.y-1.44-.12*sin(t*1.35)-.024*sin(12.*x-t*2.3);
			veil = .59*line(height,.006,.017)+(.09+.23*bead)*(1.-smoothstep(-.043,0.,height));
		}
		col += pane*veil*vec3(.214,.271,.324);
		opacity = mix(opacity,1.,clamp(.42*pane*veil,0.,1.));
	}

	// A print blooms at the knock. The person in the aisle and this residue
	// share the host's recognition timestamp, including a late join.
	if (inward && !end && point.z * side > 0. && trace > 0.) {
		vec2 uv = vec2((point.x-hand_x)*side, hand_y-point.y);
		uv = mat2(vec2(.966,.259),vec2(-.259,.966))*uv;
		uv = uv * vec2(3.55,2.84) + vec2(.5);
		float print_density = texture(print_tex,uv).r;
		float reveal = (1.-smoothstep(.6,1.,length(uv-.5))) * trace;
		float ink = print_density * reveal;
		col = mix(col, vec3(.294,.417,.428), ink);
		opacity = mix(opacity, 1., ink);
	}
	float dusk = .69 + .31*smoothstep(.99,1.27,local.y);
	// The highlights and print above are premultiplied. Supply straight
	// colour for Godot's normal alpha blend over the real track.
	col = min(vec3(1.5),col*dusk/opacity);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(col,vec3(0.))) : col;
	ALPHA = opacity;
}
