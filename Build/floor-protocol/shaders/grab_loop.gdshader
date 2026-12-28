shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Sample the shared displacement curve, never shader TIME. The ferrule is
// solid; the double hide only starts to twist below its brass stop.
uniform vec3 travel;  // longitudinal lean, joint phase, speed
uniform vec3 catch_at; // bay, pull, stain
varying vec3 work;
varying vec3 grain;
varying float mark;

mat2 spin(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	work = VERTEX;
	float phase = INSTANCE_CUSTOM.z*6.2831853;
	float mine = 1. - step(.07,abs(INSTANCE_CUSTOM.a-catch_at.x));
	float locked = mine*catch_at.y;
	float roll = travel.z * sin(travel.y * .72+phase*.24);
	float tip = travel.x * (.94+.085*sin(phase)) + .018*roll;
	float twist = .062*sin(phase*7.) + travel.z*.08*sin(phase+travel.y*.56);
	float d = smoothstep(.027,.173,-VERTEX.y);
	float side = INSTANCE_CUSTOM.y*2.-1.;
	float crosswind = travel.z*(.017*sin(phase*.58+travel.y*.99)+.012*sin(travel.y*1.41));
	// When the palm slides down the outside of the glass, one handle
	// alone pulls in towards the aisle. It no longer follows the others.
	tip = mix(tip,-.136,locked);
	crosswind = mix(crosswind,side*.365,locked);
	twist = mix(twist,.83,locked);
	mat2 axle = spin(crosswind);
	mat2 turn = spin(twist*d);
	mat2 lean = spin(tip*smoothstep(.03,.088,-VERTEX.y));
	VERTEX.xz = turn*VERTEX.xz;
	NORMAL.xz = turn*NORMAL.xz;
	VERTEX.xy = lean*VERTEX.xy;
	NORMAL.xy = lean*NORMAL.xy;
	VERTEX.yz = axle*VERTEX.yz;
	NORMAL.yz = axle*NORMAL.yz;
	grain = INSTANCE_CUSTOM.xyz;
	mark = mine * catch_at.z;
}

void fragment() {
	vec3 mm = work*1000.;
	float part = COLOR.r;
	float t = grain.z;
	vec3 ink = vec3(.024,.032,.036);
	vec3 paint = ink;
	float satin = .48;
	float plate = .05;
	float dx = abs(mm.x);
	float y = -mm.y;
	float dist = max(fwidth(y),fwidth(mm.x));
	float resolve = 1.-smoothstep(.6,3.,dist);
	if (part > .89) {
		paint = vec3(.68,.44,.2);
		plate = .84;
		satin = .27;
	} else if (part > .69) {
		paint = vec3(.18,.168,.135);
		plate = .61;
		satin = .4;
	} else if (part > .49) {
		vec3 aged = mix(vec3(.87,.747,.52),vec3(.92,.391,.046),grain.x);
		paint = aged*(.87+.1*t);
		satin = .29;
		float top = 1.-smoothstep(204.,213.,y);
		paint *= 1.-.17*top;
		// Burnished to a lighter colour by the passengers' hands.
		float grip = smoothstep(321.,352.,y)*(1.-smoothstep(46.,86.,dx));
		float ribs = sin(dx*1.784)*.5+.5;
		paint = mix(paint,vec3(.94,.851,.633),.29*grip);
		satin -= .097*grip;
		if (y>222. && y<348.) {
			float edge = 1.-smoothstep(.45,1.2,abs(abs(mm.z)-9.3));
			paint*=1.-.19*resolve*edge;
		}
		if (mark>.0001 && y>339.) {
			// Signed distance along the curved bar, not straight rings of paint.
			// A tapered pad, a crease, then a second damp patch at each joint.
			float v = atan(mm.z, y - 360.) * 18.;
			float w = mm.x + .13*mm.z + .16*(y-360.);
			float salt = sin(1.43*w + .6*v)*cos(.56*w - 1.77*v);
			vec4 trail = vec4(v) - vec4(7.,-1.,-5.,-8.);
			vec4 u = vec4(w + .91*salt) - vec4(-28.,-9.,11.,30.) + trail*vec4(.12,.05,-.03,-.16);
			u /= vec4(6.5,8.2,8.5,7.2);
			vec4 arc = trail / vec4(28.,32.,33.,27.);
			vec4 pads = u*u + arc*arc;
			float edge = min(min(pads.x,pads.y),min(pads.z,pads.w));
			float crease = 1.-.57*(1.-smoothstep(.5,2.7,abs(v-5.-w*.28+salt)));
			float stain = (1.-smoothstep(.48,1.26,edge))*crease;
			paint = mix(paint,vec3(.036,.024,.015),stain*mark*(.85+.13*salt));
			satin = mix(satin,.09,stain*mark);
		}
		paint *= 1.-.08*resolve*ribs*grip;
	} else if (part > .29) {
		paint = mix(vec3(.08,.031,.019),vec3(.212,.086,.047),t);
		float line = 1.-smoothstep(.42,1.4,abs(dx-18.));
		float sew = line*smoothstep(-.13,.52,cos(y*1.04))*smoothstep(43.,52.,y);
		paint = mix(paint,vec3(.63,.434,.232),.82*resolve*sew);
		paint *= 1.-.26*smoothstep(20.,22.8,dx);
		satin = .73;
	} else if (part > .1) {
		plate = .87;
		satin = .24;
		paint = vec3(.67,.645,.533);
	}
	float speck = sin(mm.y*.42+t*13.+mm.x*.78)*cos(mm.y*.71+mm.z*.41);
	paint *= .975 + .081*resolve*speck;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(paint) : paint;
	METALLIC = plate;
	ROUGHNESS = satin;
}
