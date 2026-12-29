shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// One aperture, per-eye parallax. Fold the virtual room into the last 45 mm
// of the door jamb along each eye ray. Keep the normal depth test, including
// the stairs, the player and the railing, without a second city viewport.
uniform float approach : hint_range(0.,1.) = 0.;
uniform float shut : hint_range(0.,1.) = 0.;
uniform vec2 knock = vec2(0.);
uniform float seconds = 0.;
uniform float bow : hint_range(0.,1.) = 0.;
uniform bool on_floor = false;
uniform bool empty_veil = false;
uniform vec2 opening = vec2(.72,2.33);
varying vec3 eye;
varying vec3 leaf;
varying vec4 source;
varying vec3 normal;
varying vec3 tone;
varying vec3 pattern;

vec2 guest_position(vec3 viewpoint) {
	return vec2(.64*clamp(viewpoint.x,-.37,.37)*approach,mix(9.2,.43,approach));
}

void vertex() {
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	vec3 p = VERTEX;
	normal = NORMAL;
	if (on_floor) {
		float a = bow * .79 * smoothstep(.59,1.19,p.y);
		mat2 tilt = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		p.yz = tilt*(p.yz-vec2(.88,0.))+vec2(.88,0.);
		normal.yz = tilt*normal.yz;
		p.z += .009*sin(1.78*seconds+3.*p.x)*smoothstep(.0,1.32,p.y);
	} else if (UV.x > 1.5 && UV.x < 3.5) {
		// The veil dips, not the feet. Never let the sleeve cross the door.
		if (UV.x > 2.5) {
			float a = bow * .46;
			mat2 tilt = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
			p.xy = tilt*(p.xy-vec2(0.,1.47))+vec2(0.,1.47-.072*bow);
			normal.xy = tilt*normal.xy;
		}
		vec2 guest = guest_position(eye);
		p.z -= guest.y;
		p.x += guest.x;
	}
	if (UV.x>3.5) {
		bool ring = UV.x>5.5;
		bool right = ring ? UV.x>6.5 : UV.x>4.5;
		if (ring) {
			// Compress the forward swing to stay inside the same relief.
			float angle=(right ? knock.y : knock.x)*1.44;
			float length_below=1.28-p.y;
			p.y=1.28-length_below*cos(angle);
			p.z+=.31*length_below*sin(angle);
		}
		p.x += (right ? 1. : -1.)*(1.-shut)*1.04;
	}
	float k = max(.008,eye.z-.045);
	float w = k / max(.001,eye.z - k*p.z/max(.045,eye.z));
	if (on_floor) {w = 1.;}
	leaf = mix(eye,p,w);
	source = vec4(p*w,w);
	pattern = VERTEX*w;
	tone = COLOR.rgb;
	VERTEX = leaf;
}

// Staggered plum blossoms, woven into the cloth before the head tilts.
float brocade(vec3 rest) {
	vec2 stitch = vec2(rest.x+.34*rest.z,rest.y)*7.7;
	stitch.x += floor(stitch.y)*.5;
	vec2 q = fract(stitch)-.5;
	float r = length(q);
	float edge = .228+.074*cos(5.*atan(q.y,q.x)+.5);
	float outline = 1.-smoothstep(.012,.046,abs(r-edge));
	float pistil = 1.-smoothstep(.042,.072,r);
	return (outline+.88*pistil)*(1.-smoothstep(.08,.35,fwidth(stitch.y)));
}

void fragment() {
	vec2 at = eye.xy + (leaf.xy-eye.xy) * (eye.z/max(.001,eye.z-leaf.z));
	if (!on_floor && (eye.z<.06 || abs(at.x) > opening.x || at.y < 0. || at.y > opening.y)) { discard; }
	if (on_floor && empty_veil && UV.x<2.5) { discard; }
	vec3 p = source.xyz / max(.00001,source.w);
	float depth = -p.z;
	float z = mod(depth-1.54+1.32,2.64)-1.32;
	vec3 light_dir = vec3((p.x<0. ? -1. : 1.)*.885-p.x, 1.99-p.y, z);
	float falloff = .78/(.53 + dot(light_dir,light_dir)*.69);
	vec3 n = normalize(normal);
	float rim = .22 + .78*abs(dot(normalize(light_dir),n));
	vec3 light = vec3(1.12,.41,.18)*falloff*rim + vec3(.165,.207,.237);
	// The embossed underside of the lintels and wet brick course.
	float grain = .976+.024*sin(p.y*137.+sin(p.x*17.+p.z*13.)*2.);
	vec3 lit = tone*light*grain;
	if (UV.x>.5 && UV.x<1.5) {
		float line = min(abs(fract(p.x*3.)-.5),abs(fract(depth*1.42)-.5));
		lit *= mix(.38,1.,smoothstep(.002,.025,line));
		float glare = 1.-smoothstep(.07,.31,abs(abs(p.x)-.76+.021*sin(p.z*218.)));
		lit += vec3(.36,.053,.022)*glare*(.47+.40*cos(p.z*2.38))*(.8+.2*sin(p.z*131.));
		vec2 foot = (vec2(p.x,depth)-guest_position(eye))*vec2(1.84,2.86);
		lit *= 1.-.82*exp(-dot(foot,foot));
		if (depth<.125) { lit = vec3(.118,.044,.033); }
	}
	if (UV.y>.5) {
		// The distant lamps go out first.
		float outwards = smoothstep(14.3-12.*approach,15.-12.*approach,depth);
		float rib = smoothstep(.77,.96,cos(12.*atan(z+.161,abs(p.x)-.853)));
		float ember = 1.-smoothstep(.01,.197,abs(p.y-1.961));
		vec3 paper = mix(vec3(.77,.127,.052),vec3(1.16,.428,.122),ember);
		lit = mix(paper,vec3(.16,.018,.01),outwards)*(.936+.064*cos(p.y*150.)-.25*rib);
	}
	if (UV.x>1.5 && UV.x<3.5) {
		vec3 rest = pattern/max(.00001,source.w);
		if (on_floor) {
			float cut = .42+.56*abs(dot(n,normalize(vec3(.71,.52,.55))));
			lit=tone*vec3(.97,.55,.49)*cut*grain;
			lit+=tone*vec3(.37,.27,.19)*abs(n.x);
		}
		lit += tone*vec3(.33,.18,.12)*(.42+abs(n.x));
		if (tone.r>.31 && tone.g<.25) {
			float stitch = brocade(rest);
			lit *= .85+.123*abs(n.x);
			lit += vec3(.205,.103,.027)*stitch*(.46+abs(n.x));
		}
		if (tone.g>.56 && tone.b>.55) { lit += vec3(.22,.28,.31); }
	}
	if (UV.x>3.5) {
		float fibre = sin(p.x*280.+sin(p.y*6.+sin(p.x*90.))*1.4);
		lit *= .97+.045*fibre;
		if (tone.g>.6) { lit += vec3(.14,.089,.037)*(.75+n.y*.5); }
	}
	float dim = smoothstep(.0,18.,depth);
	lit = mix(lit,vec3(.077,.032,.027),dim);
	// Painted vertex colours are stored as sRGB in the shared joinery mesh.
	ALBEDO = OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(0.)),vec3(2.2));
}
