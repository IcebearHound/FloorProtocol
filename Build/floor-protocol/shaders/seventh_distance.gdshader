shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, skip_vertex_transform;
#include "res://shaders/seventh_fold.gdshaderinc"

// One batch of painted timber, lit paper and moving cloth. UV.x is the
// finish from seventh_scenery; UV.y is the free length below a tied edge.
varying vec4 place;
varying vec3 grain;
varying vec3 tint;
varying float shade;
varying float stock;
uniform float drowned = 0.;
uniform float loose = 0.;
uniform vec2 banks = vec2(0.,1.);
uniform float waterline = 0.;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-anchor;
	vec3 eye = CAMERA_POSITION_WORLD-anchor;
	float finish = floor(UV.x+.5);
	stock = finish;
	float phase = p.z*.68+p.x*.45+seconds*1.69;
	vec3 normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if (finish == 5.) {
		// Cloth lifts from its hem. The pole end stays nailed in place.
		float tug = sin(phase+p.y*1.24)+.25*sin(phase*2.7-p.y*3.1);
		p.xz += vec2(tug,.38*cos(phase+p.y))*UV.y*(.21+.26*shock);
		p.y += UV.y*(.12*tug+.35*shock);
	}
	if (finish == 6.) {
		// Loose confetti is instanced once, with a seed per square of paper.
		vec3 seed = INSTANCE_CUSTOM.xyz;
		float q = seed.x*40.+seconds*(1.+seed.y);
		float span = mix(18.,28.,opening);
		float fall = mix(.035,.084,seed.y)*seconds;
		float h = fract(seed.z-fall+loose*(.61+.26*seed.x));
		vec3 spin = p-(MODEL_MATRIX[3].xyz-anchor);
		p.x += 1.83*sin(q*.41)+.65*sin(q*.87);
		p.z += 1.24*cos(q*.47);
		p.y = (h-.38)*span+spin.y*cos(q)+spin.x*sin(q);
		p.z += spin.y*sin(q);
		// Keep the central line, the tray and the actor's face clear.
		float side = sign(MODEL_MATRIX[3].x-anchor.x);
		p.x = side*max(abs(p.x),1.99+.15*sin(q)+spin.x);
	}
	if (finish == 7.) {
		// The red lines spring back into the puppeteer's fingertips.
		vec3 wrist = MODEL_MATRIX[3].xyz-anchor;
		vec3 pin = p+MODEL_MATRIX[1].xyz*UV.y;
		vec3 tie = vec3(2.26*sign(wrist.x)+.23*VERTEX.x,-3.86,wrist.z+1.61*VERTEX.x);
		float recoil = smoothstep(.0,.44,loose);
		p = mix(pin,tie,UV.y*(1.-recoil));
		p.xz += vec2(sin(UV.y*11.+seconds*11.),cos(9.*UV.y+seconds*12.))*sin(UV.y*3.14159)*recoil*(1.-recoil)*2.3;
	}
	if (finish == 8.) {
		// The timber falls away in pairs under the bronze grating. Use
		// the instance centre, not vertex Z, so the rivets stay attached.
		float z = MODEL_MATRIX[3].z-anchor.z;
		float delay = .37*(z-banks.x)/(banks.y-banks.x);
		float open_leaf = smoothstep(delay,delay+.36,drowned);
		float side = sign(p.x);
		float angle = side*(1.48+.075*cos(z*3.21+seconds*2.))*open_leaf;
		vec2 hinge = vec2(side*1.478,-.091);
		vec2 arm = p.xy-hinge;
		vec2 axis = vec2(cos(angle),sin(angle));
		p.xy = hinge+axis*arm.x+vec2(-axis.y,axis.x)*arm.y;
		normal.xy = axis*normal.x+vec2(-axis.y,axis.x)*normal.y;
	}
	vec4 pushed = fold_point(p,eye);
	place = vec4(p*pushed.w,pushed.w);
	grain = VERTEX*pushed.w;
	tint = COLOR.rgb;
	float key = abs(dot(normal,normalize(vec3(-.41,.58,.71))));
	shade = .41+.59*key;
	VERTEX = (VIEW_MATRIX*vec4(anchor+pushed.xyz,1.)).xyz;
}

void fragment() {
	float finish = floor(stock+.5);
	vec3 p = place.xyz/place.w;
	vec3 local = grain/place.w;
	vec3 eye = CAMERA_POSITION_WORLD-anchor;
	float depth = length(p-eye);
	float rib = .5+.5*cos(local.x*14.+local.z*17.);
	float glint = .51+.49*sin(seconds*1.93+p.y*.81+p.z*.91);
	float stain = .95+.04*sin(97.*local.y+3.2*sin(local.x*23.+local.z*4.))+.022*cos(117.*local.x+177.*local.z);
	float warmth = .55+.45*cos(p.z*2.45+p.y*.71);
	vec3 lit = tint*shade*(.47+.33*warmth)*stain;
	vec3 flame = lantern_fire();
	if (finish == 1.) {
		// Leaf gold catches the moving light even at the back of the court.
		lit += tint*vec3(.42,.31,.17)*(.32+.73*glint)*shade;
	} else if (finish == 2.) {
		// Ribbed lamp paper.
		float reed = .75+.23*smoothstep(.03,.14,rib);
		lit = flame*reed*(.69+.24*shade+.09*glint)*stain;
	} else if (finish == 3.) {
		// A backlit lattice; alternating rooms darken in the downdraft.
		float house = .53+.47*sin(2.1*floor(p.y/3.4)+2.7*floor(p.z/5.)+1.3*floor(p.x/5.));
		float pane = .15+.61*house+.065*glint;
		float stripe = smoothstep(.07,.14,abs(fract(local.x*4.5)-.5)+.15*smoothstep(17.,32.,depth));
		vec3 lit_paper=night==3 ? vec3(.54,.81,.88) : flame;
		lit = mix(tint*.15,lit_paper,pane*(.39+.61*stripe))*stain;
	} else if (finish == 4.) {
		lit = tint*(.77+.26*shade)*stain;
	} else if (finish == 5.) {
		float silk = .61+.33*sin(14.*local.x+6.*local.z+.29*local.y+sin(local.y+seconds));
		lit = tint*(.37+.62*silk)*stain;
	} else if (finish == 6.) {
		lit = tint*(.68+.31*glint);
	} else if (finish == 7.) {
		lit = vec3(1.05,.073,.021)*(.7+.3*glint);
	} else if (finish == 8.) {
		lit *= vec3(.86,1.07,1.18)*(.99+.093*sin(local.z*197.+3.*sin(local.x*4.9)));
	}
	if (night==2 && finish!=2. && finish!=3.) {
		float grey=dot(lit,vec3(.61,.32,.07));
		lit=mix(lit,grey*vec3(.88,1.17,1.37),pall);
	}
	if (night==3) {
		float wash = p.y-waterline+.054*sin(7.3*p.x+11.*p.z-4.*seconds);
		lit += vec3(.17,.281,.307)*(1.-smoothstep(.0,.12,abs(wash)));
		lit+=vec3(.06,.077,.085)*drowned*(1.-smoothstep(-20.,0.,p.y));
	}
	float fog = smoothstep(4.,48.,depth);
	lit = mix(lit,vapour()*(.52+.28*glint),fog*(finish==2. ? .66 : .91));
	lit *= (1.+shock*.27)*(.94+.06*cos(seconds*1.4));
	ALBEDO = OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(0.)),vec3(2.2));
}
