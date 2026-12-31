shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tailoring : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 skin_tone : source_color;
uniform vec4 fabric : source_color;
uniform vec4 trim : source_color;
uniform vec4 panel;
uniform float drop;
uniform int style;
uniform bool sleeveless;
// The skinned hands and their duplicate cuff seams form closed index
// islands below UV2.y = 0. A fitted glove replaces only those triangles.
uniform bool fitted_gloves = false;
uniform vec4 skin_bands = vec4(0.);
uniform float eye_height;
uniform float yoke_length = 67.0;
uniform vec4 cloth_color : source_color = vec4(0.0);
// The portrait on this same mesh owns instance slots 0..10. Only the
// workers at their posts supply a cheek correction and right-hand offset.
instance uniform vec4 counter_cut : instance_index(11) = vec4(0.);
varying float palm_side;

float stripe(float x, float width) {
	return 1. - smoothstep(width-.5, width+.5, abs(x));
}

float thread(float u) {
	return sin(u)* (1. - smoothstep(2.,5.,fwidth(u)));
}

float pores(vec2 pos) {
	vec3 p = fract(vec3(pos.xyx)*.1031);
	p += dot(p,p.yzx + 33.33);
	float f = fract((p.x+p.y)*p.z) - .5;
	return f * (1. - smoothstep(.4,1.4,length(fwidth(pos))));
}


// p runs from the wrist towards the fingertips. Keep all folds in the
// original rest metric so even a tight fist does not swim under the light.
float fillet(float d, float w) {
	float a = d / w;
	return exp(-a*a);
}

float ridge(float d) {
	return .135*fillet(d+1.6,2.25) - .15*fillet(d-2.4,2.6);
}

float crease(float d, float width) {
	return .22*fillet(d,width) - .086*fillet(d + 1.7*width,1.6*width);
}

vec3 weathered(vec3 flesh, float back, float distal, float nail, vec2 metric, vec2 digit_uv) {
	vec2 p = vec2(metric.x,-1.-metric.y);
	float t = clamp((p.y-6.)*.0089,0.,1.);
	float body = smoothstep(4.,31.,p.y) * (1.-smoothstep(100.,145.,p.y));
	float sweep = 3.3 * sin(t*3.14159);
	float cross_palm = p.x + sweep;
	// Four slightly fanned tendons; hollows are broader than the ridges.
	float width = mix(12.,21.,t);
	float fan = (cross_palm + 3.) / width;
	float sinew = ridge(cross_palm+width*1.54)
		+ ridge(cross_palm+width*.49-1.8)
		+ ridge(cross_palm-width*.50-1.)
		+ ridge(cross_palm-width*1.55);
	float bones = abs(fract(fan)-.5);
	float at_joint = fillet(p.y-113.+p.x*p.x*.011,10.);
	float joint = fillet(bones,.31)*at_joint;
	float groove = fillet(bones-.49,.21) * smoothstep(38.,110.,p.y);
	float v = p.x - 8.7 + 6.5*sin(p.y*.061+.7) - .026*p.y;
	float vein = fillet(v,2.9)*fillet(p.y-62.,42.)
		+ fillet(v+.52*(p.y-46.),2.1)*fillet(p.y-78.,19.);
	float edge = abs(p.x+.3) - mix(27.,35.,t);
	float backs = (.81*sinew*body - .138*groove*body + .124*joint
		- .14*fillet(edge+1.,6.)*body + .33*ridge(v)*fillet(p.y-64.,41.));
	float tendon = p.y - 17. + .005*p.x*p.x + p.x*.08;
	float wrist = crease(tendon,1.35)+.7*crease(tendon-6.+p.x*.08,1.);
	float palm = crease(p.y-95.-p.x*.27+.009*p.x*p.x,1.5)*fillet(p.x+9.,27.)
		+ crease(p.y-74.+p.x*.35+.007*p.x*p.x,1.6)*fillet(p.x-5.,21.)
		+ crease(p.x - 2.8 - .007*(p.y-62.)*(p.y-62.),1.45)*fillet(p.y-64.,28.);
	float thenar = fillet(p.x-21.,13.)*fillet(p.y-54.,35.);
	float thumb = fillet(p.x-50.,18.)*fillet(p.y-96.,35.);
	vec3 sun = mix(vec3(1.01,.96,.945),vec3(1.,.79,.73),.77*joint + .48*thenar + .35*thumb);
	flesh *= mix(vec3(1.14,1.13,1.11),sun,back);
	flesh *= 1. + mix(-palm + thenar*.12, backs, back) - wrist*(1.-.61*back);
	flesh *= 1. - vec3(.19,.04,.026)*vein*back;

	// Short, unpolished nails and dust held in the skin around each joint.
	float y = digit_uv.y + digit_uv.x*digit_uv.x*.022;
	float bends = crease(y-23.,1.05) + .68*crease(y-26.,.9)
		+ crease(y-44.,1.25) + .59*crease(y-48.,1.);
	float shade = fillet(y-22.,6.)+fillet(y-45.,6.);
	float edge_n = length((digit_uv-vec2(0.,9.3))/vec2(5.6,7.8));
	float cuticle = fillet(edge_n-1.02,.19);
	flesh *= 1. - (bends+shade*vec3(.045,.095,.11)+.24*cuticle)*distal;
	flesh *= 1. + .125*pores(p*.082) + .097*pores(p*.257);
	float spot = fillet(p.x+19.3,1.6)*fillet(p.y-82.,1.2);
	flesh *= 1. - .43*spot*back;
	float shine = fillet(digit_uv.x+1.1,2.05);
	return mix(flesh,flesh*(1.+.19*shine),nail);
}

// Chart in mm. Height is independent of albedo: a dark crease or a
// shadow between two touching fingers must not become a spike in NORMAL.
vec3 working_hand(vec3 flesh, vec2 p, vec2 digit, float back, float dorsal,
		out float nail, out vec2 gradient) {
	float x = p.x;
	float y = p.y;
	float fan = smoothstep(8.,122.,y);
	float span = mix(10.5,20.5,fan);
	float lane = (x-mix(-1.,4.,fan)+2.3*sin(y*.026))/span;
	float axis = (fract(lane)-.5)*span;
	float joint = y-119.+.012*x*x;
	float fingers = 1.-smoothstep(35.,46.,x);
	float cap = fillet(joint,12.)*fillet(axis,6.8)*fingers;
	float run = smoothstep(6.,42.,y)*(1.-smoothstep(109.,145.,y))*fingers;
	float bridge = fillet(axis,4.6);
	float hollow = fillet(abs(axis)-span*.5,5.);
	// The thumb sweeps obliquely outside the four digit UV strips.
	float thumb = fillet(x-26.-.58*(y-56.),14.)*fillet(y-83.,45.);
	float pinch = thumb*crease(.49*x+.87*y-123.,1.8);
	float fold = crease(y-82.+.21*x+.009*x*x,2.1)*fillet(x-2.,30.)
		+ crease(y-101.-.29*x,1.9)*fillet(x+8.,24.);
	float wrist = crease(y-19.+.006*x*x,1.8)+.52*crease(y-26.+.11*x,1.4);
	float palm = smoothstep(3.,35.,y);
	float planes = run*(bridge-.62*hollow);
	float base = mix(palm*(.14+.15*thumb-.83*fold),.158*planes+.245*cap+.084*thumb,back);
	base -= wrist*(.77-.46*back)+.83*pinch;
	vec2 height = vec2(palm*(1.6*thumb-2.1*fold),1.56*planes+2.2*cap+.94*thumb);
	height -= vec2(.78*wrist+1.36*pinch);

	// UV is per digit, measured back from its own tip. Suppress the
	// interpolated valleys at the webs and resolve folds before pores.
	float u = digit.x;
	float v = digit.y+.019*u*u;
	float finger = smoothstep(121.,150.,y)*fingers;
	float bent = fillet(v-23.,6.)+.96*fillet(v-45.,8.);
	float fine = (1.-smoothstep(1.5,5.5,fwidth(v)))*(1.-smoothstep(9.,19.,fwidth(u)));
	float line = crease(v-23.,1.32)+crease(v-45.,1.52);
	float pad = fillet(u,6.6);
	float top = finger*pad;
	float rim = length((digit-vec2(0.,9.))/vec2(5.54,7.45));
	nail = dorsal*(1.-smoothstep(.71,1.15,rim));
	float cuticle = dorsal*fillet(rim-1.1,.22)*fine;
	base += finger*(.13*pad-.077-.88*line*fine)+.12*top*bent-.14*cuticle;
	height += vec2(top*(.84+.77*bent)-1.22*finger*line+.42*nail);
	// Differentiate the two surfaces before selecting by projected area:
	// the side test itself already contains screen derivatives.
	vec2 dx = dFdx(height);
	vec2 dy = dFdy(height);
	gradient = mix(vec2(dx.x,dy.x),vec2(dx.y,dy.y),back);
	float pressure = back*cap+top*bent+.72*thumb+.72*top*fillet(v-9.,10.);
	vec3 tint = vec3(1.)+vec3(.035,-.096,-.12)*pressure;
	tint += vec3(-.05,.018,.045)*back*run*hollow;
	vec3 skin = flesh*tint*(1.+base+.056*pores(p*.083)*palm);
	vec3 bed = mix(vec3(1.16,1.24,1.29),vec3(1.34,1.54,1.63),1.-smoothstep(2.,5.,v));
	return mix(skin,flesh*bed*(.94+.12*pad),nail);
}

// The short sleeves are cut on lowered arms. G is signed distance to
// the cuff, but saturates 142 mm below it; follow the rest chart from
// there to the wrist. Fade both the planes and their slope at the seam.
float working_sleeve(inout vec3 base, vec2 chart, float d, float bare, float amount) {
	float y = chart.y;
	float u = abs(chart.x)-258.-.10*(y-360.);
	float elbow = fillet(y-474.,45.);
	float fore = smoothstep(397.,534.,y)*(1.-smoothstep(640.,714.,y));
	float flex = u+.109*(y-588.)+5.*sin(.031*y);
	float plane = fillet(flex-12.,14.)-.77*fillet(flex+5.,11.)+.48*fillet(flex+23.,9.);
	float tendon = fore*plane;
	float lip = .14*fillet(d+3.,2.8)-.27*fillet(d,2.1)-.19*fillet(d-5.,8.);
	float fold = crease(y-476.+u*.22,2.3)*fillet(u+4.,31.)*elbow;
	float value = .135*tendon-.64*fold-.094*elbow+.054*pores(chart*.068)*fore;
	vec3 tone = counter_cut.rgb*(1.+value);
	tone += vec3(.025,-.057,-.067)*elbow + vec3(-.057,.013,.044)*tendon;
	base *= mix(vec3(1.),tone,bare*amount)*(1.+lip*amount);
	return amount*(bare*(1.73*tendon-1.35*fold)+2.35*lip);
}

// Long white shirt. The old garment UVs include a *second*, mottled tie
// all the way to the belt. UV2's front projection fades above that belt.
// Anchor the new blade to the original shirt island, not the fading dye.
float tie_front(vec2 texel) {
	return (1.-smoothstep(13.,18.,abs(texel.x-331.2))) *
		smoothstep(326.,345.,texel.y)*(1.-smoothstep(436.5,438.,texel.y));
}

// Keep the knot and the pocket in place. Fit the entire striped silk
// below the knot, leaving a small filter margin inside the bottom tile.
vec2 shirt_panel(vec2 coord, vec2 cut, vec2 chart, vec2 seam, bool lapel) {
	if (lapel) {
		// Cut both leaves from uninterrupted cotton beside the placket.
		return vec2(-.34+abs(seam.x)*.00065,.43+seam.y*.0024);
	}
	float blade = 1.-smoothstep(46.,64.,abs(chart.x));
	float silk = .278+.785*max(0.,cut.y-.278);
	return vec2(coord.x,mix(coord.y,min(.974,silk),blade*step(.278,cut.y)));
}

vec3 tie_tip(vec3 silk, vec3 cotton, vec2 texel, vec2 chart, out float face) {
	// V-shaped turned edge over the waistband. Retain the old belt,
	// never the spotted backing inside the two lower corners.
	float edge = texel.y+.82*abs(texel.x-331.2)-436.35;
	float aa = clamp(.55*fwidth(edge),.26,1.8);
	float point = 1.-smoothstep(-aa,aa,edge);
	float width = mix(16.,40.,smoothstep(242.,377.,chart.y));
	face = (1.-smoothstep(-1.5,.42,edge))*(1.-smoothstep(width-6.,width+1.,abs(chart.x+1.5)));
	float seam = .11*fillet(edge+.82,.42)-.39*fillet(edge-.53,1.04);
	return mix(cotton,silk,point)*(1.+seam);
}

// The closed cuffs have no exposed-arm G field. Measure from the wrist
// ring along the rest forearm; neither the ring nor a finger is displaced.
float shirt_cuff(inout vec3 base, vec2 chart, float detail) {
	vec2 q = vec2(abs(chart.x)-421.,chart.y-589.);
	float d = dot(q,vec2(-.511,-.86));
	float across = dot(q,vec2(.86,-.511));
	float pressed = 1.-smoothstep(43.,48.,d);
	float turn = fillet(d-8.,6.2)-1.4*fillet(d-3.,2.4);
	float join = fillet(d-39.,5.)-1.5*fillet(d-46.,2.85);
	float fold = fillet(d-64.,21.)*thread(.157*d+.068*across+.84*sin(.084*across));
	float stitch = fillet(d-11.,.93)+fillet(d-36.,1.);
	float cloth = .143*turn+.176*join+.118*fold-.135*stitch;
	base = mix(base,fabric.rgb,.33*pressed*detail);
	base *= 1.+detail*(cloth-.18*fillet(d,4.));
	return detail*(.76*turn+1.17*join+.93*fold-.23*stitch);
}

// Recut the cardigan from its own lace panel instead of stretching the
// flat pink FBX texels over the shoulder. UV2 is the rest pose in mm.
// Reflect only within the unbroken knit, clear of buttons and neckline.
vec3 lace(vec2 p) {
	vec2 tile = abs(fract(p/vec2(168., 540.)) - .5);
	vec2 at = vec2(-.319, .185) + vec2(.32, 1.218)*tile;
	return texture(tailoring, panel.xy + panel.zw*at).rgb;
}

// Rest coordinates are millimetres below the eyes and across the spread
// arms. The drag lines fan out from the armhole and compress at the waist.
// No world-space noise, displacement of the wrist seam or extra draw.
float tension(vec2 p, float cut_height) {
	float x = abs(p.x);
	float side = smoothstep(48.,168.,x);
	float arm = smoothstep(169.,242.,x);
	float underarm = 1.-smoothstep(0.,165.,abs(p.y-335.+.24*x));
	float waist = smoothstep(372.,519.,p.y)*(1.-smoothstep(540.,664.,p.y));
	float drape = p.y+.34*x + 13.*sin(.018*p.x+cut_height*.031);
	float stress = thread(.067*drape+.56*sin(p.x*.052));
	float pull = (.63*stress-.37*thread(.113*drape+.05*p.x))*underarm*side;
	float tuck = thread(.082*(p.y-.14*p.x)+.94*sin(p.x*.029)) * waist;
	float gather = thread(.114*x+.049*p.y+1.75*sin(x*.037-p.y*.023));
	float elbow = 1.-smoothstep(12.,155.,abs(x-435.));
	return mix(pull+.68*tuck,gather*(.29+.6*elbow),arm);
}

void vertex() {
	if (fitted_gloves && UV2.y < 0.) VERTEX = vec3(0.);
	palm_side=clamp(VERTEX.x*8.,-1.,1.);
	// Reaching across the counter changes posed X, never the hand's side.
	if (counter_cut.w>0. && UV2.y<0. && COLOR.r<=.05) {
		palm_side = VERTEX_ID < int(counter_cut.w) ? 1. : -1.;
	}
	if (style==0 && UV2.y>0. && COLOR.b>.5 && COLOR.g>0.) {
		// The pushed-up cuff stands proud of the bare arm. Never move
		// the wrist join or the contact skin at the tips of the fingers.
		float d = (COLOR.g-.5)*284.;
		float sleeve = smoothstep(-141.,-122.,d)*(1.-smoothstep(-12.,.0,d));
		float fold = sin(.108*d + .046*UV2.y) + .45*sin(.17*d-.057*UV2.y);
		VERTEX += NORMAL*sleeve*(.0027 + .0018*fold);
	}
}

void fragment() {
	vec2 cut = vec2(UV2.x/422., (UV2.y - drop)/486.);
	vec2 coord = clamp(cut, vec2(-.488,.009), vec2(.488,.986));
	if (style==40 && UV2.y>0.) coord = shirt_panel(coord,cut,UV2,UV,COLOR.b<.5);
	vec3 cloth = texture(tailoring, panel.xy + coord * panel.zw).rgb;
	float hem = 1. - smoothstep(.76,.987,cut.y);
	float valid = style < 0 ? 0. : smoothstep(.00065,.004,max(cloth.r,max(cloth.g,cloth.b)));
	vec3 base;
	float dye = COLOR.r;
	float skin = 0.;
	float silk = 0.;
	float plate = 0.;
	float close_layer = 1.-smoothstep(2.9,7.8,length(VERTEX));
	float working = counter_cut.w>0. ? 1.-smoothstep(2.15,3.55,-VERTEX.z) : 0.;
	vec3 flesh = skin_tone.rgb * vec3(.87,.86,.86);
	if (UV2.y < 0.) {
		// Close-up prop copies use the red channel as a different hand mask.
		skin = COLOR.r <= .05 ? 1. : 0.;
		float nail = (1. - smoothstep(.78,1.16,length((UV-vec2(0.,9.))/vec2(4.9,7.2)))) * COLOR.a;
		float folds = stripe(UV.y-24.,1.) + stripe(UV.y-46.,1.);
		base = flesh * COLOR.g * mix(vec3(1.),vec3(1.07,.88,.91),smoothstep(87.,170.,-UV2.y));
		float joint = stripe(UV.y-23.,6.7)+stripe(UV.y-86.,11.)+stripe(UV.y-44.,6.);
		base *= mix(vec3(1.),vec3(.99,.85,.81),joint*COLOR.a*.56);
		base *= 1. + .07*pores(UV2*.31) + .1*pores(UV2*1.52);
		vec3 nailbed = flesh*mix(vec3(1.29,1.07,1.15),vec3(1.34,1.46,1.42),1.-smoothstep(3.,4.,UV.y));
		base = mix(base*(1.-.13*folds*COLOR.a),nailbed,nail);
		// Close-up arm copies use the otherwise empty dye channel. Wardrobe
		// colours still affect cloth only, never the player's bare hands.
		if (COLOR.r > .05) {
			float back = clamp((COLOR.r-.1)/.9,0.,1.);
			base = mix(base,weathered(base,back,COLOR.a,nail,UV2,UV),smoothstep(1.,17.,-UV2.y));
			plate = nail;
			dye = 0.;
		}
		if (COLOR.r<=.05 && style==0) base *= mix(vec3(1.),vec3(.905,.879,.875),close_layer);
		if (COLOR.r<=.05 && (-VERTEX.z<2.6 || working>0.)) {
			// The palm projection reverses on the back of each hand. Compare
			// its signed area to the surface in mm, independent of API Y flip.
			vec2 du = dFdx(UV2);
			vec2 dv = dFdy(UV2);
			vec3 dx = dFdx(VERTEX)*1000.;
			vec3 dy = dFdy(VERTEX)*1000.;
			vec3 area = cross(dx,dy);
			float projected = (du.x*dv.y - du.y*dv.x)*dot(area,NORMAL);
			float facing = -palm_side*projected/max(.0001,dot(area,area));
			float back = max(COLOR.a,smoothstep(-.42,.47,facing));
			vec2 gradient;
			float amount;
			if (working>0.) {
				vec2 p = vec2(UV2.x,-1.-UV2.y);
				vec3 relief = working_hand(flesh*counter_cut.rgb*COLOR.g,p,UV,back,COLOR.a,nail,gradient);
				base = mix(base,relief,working);
				plate = nail*working;
				amount = working*smoothstep(3.,22.,p.y)*(1.-.64*nail);
			} else {
				vec3 relief = weathered(base,back,COLOR.a,nail,UV2,UV);
				float portrait = 1.-smoothstep(1.25,2.6,-VERTEX.z);
				float life = (style==0 ? 1. : .52)*portrait;
				base = mix(base,relief,.77*smoothstep(1.,36.,-UV2.y)*life);
				plate = nail*life;
				float height = dot(relief,vec3(.30,.58,.12))+.049*nail;
				gradient = vec2(dFdx(height),dFdy(height))*2.8;
				amount = portrait*smoothstep(7.,32.,-UV2.y)*(1.-.66*nail);
				float bed = 1.-smoothstep(1.9,5.,abs(UV.x+.56));
				base *= 1.+(.18*bed-.11)*nail*amount;
				base *= mix(vec3(1.),vec3(.949,1.047,1.081),back*amount);
			}
			// Fold the light around the same joints as the creases.
			vec3 slope = dx*gradient.x/max(dot(dx,dx),.001)+dy*gradient.y/max(dot(dy,dy),.001);
			slope -= NORMAL*dot(slope,NORMAL);
			NORMAL = normalize(NORMAL-clamp(slope,vec3(-.14),vec3(.14))*amount);
		}
	} else if (COLOR.b < .5) {
		float seam = stripe(UV.y-2.4,.56) * (.62+.38*thread(UV.x*2.8));
		base = trim.rgb;
		if (COLOR.a < .5) {
			base *= .94 + .062*thread(UV.x*3.4);
		} else {
			base = mix(fabric.rgb, cloth, valid * smoothstep(.01,.1,cut.y));
			// Don't project the shirt placket back over a folded lapel.
			if (style==2) {
				// Follow the actual hem, not the two stripes in the flat photograph.
				vec2 weave = vec2(abs(UV2.x)*.0014+.12,UV.y*.0017+.34);
				base = mix(fabric.rgb, texture(tailoring,panel.xy + weave*panel.zw).rgb,.78);
				float bands = stripe(UV.y-5.5,1.6)+stripe(UV.y-11.5,1.55);
				base = mix(base, vec3(.021,.019,.025),bands);
				base *= .81+.19*smoothstep(.0,2.2,UV.y);
			}
			if (style==1) base = mix(vec3(.75,.78,.91),base,smoothstep(44.,74.,abs(UV2.x)));
			if (style==5) {
				vec2 k = abs(fract(UV / 15.)-.5);
				vec3 check = mix(trim.rgb, vec3(.45,.41,.36), .25*(step(.32,k.x)+step(.34,k.y)));
				base = mix(check, base, smoothstep(.081,.147,cut.y));
			}
			base *= 1.-.16*seam;
		}
		if (style==40) {
			float roll = .102*fillet(UV.y-5.,4.2)-.224*fillet(UV.y,1.84);
			float press = fillet(UV.y-14.,10.)*thread(.085*UV.x+.14*UV.y);
			base *= 1.+close_layer*(roll+.064*press-.124*fillet(UV.y-3.65,.88));
		}
		base *= COLOR.g * (.93 + .046*thread(UV.x*3.2)*thread(UV.y*2.9));
	} else {
		flesh *= 1. + .045*pores(UV2*.18) + .087*pores(UV2*1.52);
		base = texture(atlas, UV).rgb * .86;
		float pink = smoothstep(.025,.089,min(base.r,base.b)-base.g);
		float center = 1.-smoothstep(74.,153.,abs(UV2.x));
		float yoke = 1. - smoothstep(181.+yoke_length*center,244.+yoke_length*center,UV2.y);
		base = mix(base, fabric.rgb, yoke);
		if (style < 0) {
			base *= .99+.053*thread(UV2.x*2.4)*thread(UV2.y*3.9);
		}
		if (style==2) {
			float behind = (1.-smoothstep(.213,.29,cut.y))*smoothstep(.07,.127,abs(cut.x));
			valid *= 1.-behind;
			base = mix(base, fabric.rgb, behind*COLOR.a);
		}
		if (style==0) {
			float upper = smoothstep(132.,202.,abs(UV2.x))*(1.-smoothstep(496.,594.,UV2.y));
			float coat = max(pink,upper);
			float side = abs(UV2.x);
			// Use the original unwrapped charts around the arm and the hip.
			// Frontal projection is degenerate at the sides of a cylinder.
			vec2 p = UV.yx * vec2(2020.,2110.);
			vec3 yarn = lace(p);
			float drape = .86+.41*min(base.r,.70);
			base = mix(base,mix(yarn,fabric.rgb,.14)*drape,coat);
			vec2 vest = vec2(-.04,.65) + abs(fract(p/vec2(83.,256.))-.5)*vec2(.16,.5);
			vec3 shirt = texture(tailoring,panel.xy+panel.zw*vest).rgb;
			float cotton = (1.-coat)*smoothstep(.15,.37,base.g)*(1.-smoothstep(48.,63.,side));
			base = mix(base,shirt*.89,cotton);
		}
		float bib = COLOR.a*valid*hem;
		if (style==40) {
			vec2 texel = UV*512.;
			float blade = tie_front(texel);
			vec3 cotton = mix(fabric.rgb*.87,base,smoothstep(436.,437.65,texel.y));
			vec3 tucked = tie_tip(cloth,cotton,texel,UV2,silk);
			silk *= blade*close_layer;
			cloth = mix(cloth,tucked,blade);
			bib = max(bib,blade);
		}
		base = mix(base,cloth,bib);
		if (style==2) {
			float x = abs(UV2.x);
			float hem_y = min(288.-1.11*x,137.+x*1.17);
			float shadow = (UV2.y-hem_y-4.)/10.;
			base *= 1. - .32*exp(-shadow*shadow)*COLOR.a*smoothstep(17.,46.,x);
		}
		base *= COLOR.b;
		if (sleeveless) {
			// Shape the scoop and straps on the skinned shoulders, not the
			// low-resolution neckline that was painted on the original shirt.
			float u = abs(UV2.x);
			float v = UV2.y;
			float inside = (1.-length(vec2(u/77.,max(0.,v-174.)/132.)))*80.;
			float outside = u-113.-smoothstep(244.,403.,v)*34.;
			float edge = max(inside,outside);
			float bare = smoothstep(-1.,1.,edge);
			vec3 rib = fabric.rgb * (.91+.059*thread(UV2.x*2.5));
			rib *= 1.-.26*stripe(edge+5.,1.);
			float coverage = 1.-smoothstep(374.,435.,v);
			base = mix(base,mix(rib,flesh*COLOR.b,bare),coverage);
			skin = bare*coverage;
			dye *= 1.-bare*coverage;
		}
		// Cover the old painted cuff before the fabric gives way to skin.
		// The signed field is interpolated on the arm and survives bending.
		if (sleeveless) {
			float arm = smoothstep(.04,.56,COLOR.g)*smoothstep(112.,157.,abs(UV2.x));
			base = mix(base,flesh*COLOR.b,arm);
			skin = max(skin,arm);
			dye *= 1.-arm;
		} else if (COLOR.g>0.) {
			float d = (COLOR.g-.5)*284.;
			float bare = smoothstep(-1.1,1.1,d);
			vec3 finish = fabric.rgb * (.94+.042*thread(UV2.y*3.2));
			finish *= 1.-.21*stripe(d+8.,.8)+.08*stripe(d+6.,.95);
			if (style==2) {
				float stripes = stripe(d+5.,1.55)+stripe(d+12.,1.35);
				finish = mix(finish,vec3(.023,.021,.026),stripes);
			}
			if (style==0) {
				vec2 p = UV.yx * vec2(2020.,2110.);
				finish = mix(lace(p),fabric.rgb,.19);
				float gathers = sin(.138*d+.032*p.x) -.37*sin(.28*d-.054*p.x);
				finish *= .92+.17*gathers;
				float rib = .8+.14*thread(p.x*1.37) + .043*thread(d*2.41);
				vec3 cuff = fabric.rgb*vec3(.83,.77,.74)*rib;
				finish = mix(finish,cuff,smoothstep(-37.,-34.,d));
				finish *= 1. - .44*stripe(d+34.,1.7) - .21*stripe(d+4.,1.12);
				finish *= .71+.29*smoothstep(0.,3.,abs(d));
				flesh *= vec3(.924,.90,.889)*(.69+.31*smoothstep(1.,8.,d));
			}
			base = mix(base,finish,smoothstep(-118.,-16.,d));
			skin = bare;
			base = mix(base, flesh*(.81+.17*smoothstep(.0,28.,d)),bare);
			dye *= 1.-bare;
		}
		if (skin_bands.y>0. || skin_bands.w>0.) {
			float h = eye_height-UV2.y;
			float calf = smoothstep(skin_bands.x-12.,skin_bands.x+3.,h)*(1.-smoothstep(skin_bands.y-5.,skin_bands.y+12.,h));
			float waist = smoothstep(skin_bands.z-6.,skin_bands.z+8.,h)*(1.-smoothstep(skin_bands.w-9.,skin_bands.w+9.,h));
			float tint = max(calf,waist * (1.-smoothstep(146.,189.,abs(UV2.x))));
			float warm = smoothstep(.002,.052,base.r-base.b);
			float relief = dot(base,vec3(.299,.587,.114));
			vec3 exposed = flesh * (.72+.41*min(.85,relief));
			base = mix(base,exposed,tint*warm);
			skin = max(skin,tint*warm);
			dye *= 1.-tint*warm;
		}
	}
	float luma = dot(base, vec3(.299,.587,.114));
	base = mix(base, cloth_color.rgb * (.45 + luma * .9), dye * cloth_color.a);
	// Distinct responses for bare forearms, cotton, knit and the hospital
	// smock. The close layer fades before the garment becomes sub-pixel.
	float fibre = 0.;
	if (UV2.y > 0. && COLOR.b > .5 && close_layer > 0.) {
		float weave = thread(UV2.x*2.34+UV2.y*.83)*thread(UV2.y*3.1);
		float folded = tension(UV2,drop) * (style==0 ? .48 : 1.);
		// Keep the shirt's broad drag folds from crossing onto the silk.
		float cloth_mask = (1.-skin)*smoothstep(106.,168.,UV2.y)*(1.-smoothstep(678.,754.,UV2.y))*(1.-.72*silk);
		fibre = (.041*weave + .107*folded)*cloth_mask*close_layer;
		base *= 1.+fibre;
		// Contact at the cuff, colour at the elbow and a broad tendon
		// plane prevent the cut from reading as two different people.
		float arm = smoothstep(219.,315.,abs(UV2.x))*(1.-smoothstep(496.,657.,UV2.y))*(1.-working);
		float elbow = fillet(abs(UV2.x)-439.,57.);
		float compression = fillet((COLOR.g-.5)*284.-2.,6.);
		float runner = thread(UV2.y*.077+abs(UV2.x)*.019);
		base *= mix(vec3(1.),vec3(1.03,.965,.94)*(1.-.13*compression+.036*runner)*mix(vec3(1.),vec3(.94,.87,.86),elbow),arm*skin*close_layer);
		float planes = 0.;
		if (style==40 && abs(UV2.x)>314. && UV2.y>437.) {
			planes = shirt_cuff(base,UV2,close_layer);
		} else if (working>0. && COLOR.g>.32) {
			planes = working_sleeve(base,UV2,(COLOR.g-.5)*284.,skin,working);
		} else if (arm*skin>0. && -VERTEX.z<2.6) {
			// Preserve the cuff field. Subtle change of hue and paired
			// flexor planes travel with the arm, never with screen space.
			float side = abs(UV2.x);
			float fold = UV2.y+.064*side+3.4*sin(.067*side);
			float tendons = thread(.165*fold)+.38*thread(.28*fold+.053*side);
			float joint = fillet((COLOR.g-.5)*284.-13.,13.);
			float strength = (1.-smoothstep(1.25,2.6,-VERTEX.z))*arm*skin;
			vec3 warmth = vec3(.016,-.063,-.087)*joint;
			base *= 1.+strength*(warmth+.05*tendons+.103*pores(UV2*.127));
			runner += .89*tendons*strength;
		}
		// Differentiate height in view metres, then project the slope
		// back into the tangent plane (no tangents in the skinned atlas).
		float h = (.013*folded+.00041*weave)*cloth_mask + .00125*runner*arm*skin;
		h = .19*h + .001*planes + .00135*silk;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 slope = dx*dFdx(h)/max(1.e-8,dot(dx,dx)) + dy*dFdy(h)/max(1.e-8,dot(dy,dy));
		slope -= NORMAL*dot(slope,NORMAL);
		NORMAL = normalize(NORMAL-clamp(slope,vec3(-.17),vec3(.17))*close_layer);
	}
	float cloth_roughness = style==0 ? .89 : (style==1 ? .71 : .81);
	if (UV2.y < 0. && COLOR.r > .05) {
		ROUGHNESS = .8-.42*plate;
		SPECULAR = .18+.2*plate;
		RIM = .1;
	} else {
		ROUGHNESS = mix(cloth_roughness-fibre*.26,.62,skin)-.24*plate-.19*silk;
		SPECULAR = mix(.19,.29,skin)+.09*plate+.045*silk;
		if (skin>0. && working>0.) {
			// A satin nail catches a broader highlight than polished plastic.
			ROUGHNESS += .028*working*skin+.085*plate;
			SPECULAR -= .026*working*skin+.055*plate;
		} else if (skin>0. && -VERTEX.z<2.6) {
			// Keep hand and forearm on one palette across the duplicated
			// wrist ring. The cardigan's cuff shadow already darkens both.
			float matte = skin*(1.-plate)*(1.-smoothstep(1.25,2.6,-VERTEX.z));
			if (style==0) base *= mix(vec3(1.),vec3(.878,.93,.992),matte);
			ROUGHNESS += .069*matte;
			SPECULAR -= .063*matte;
		}
		RIM = mix(style==0 ? .16 : .092,.039,skin);
	}
	ALBEDO = base;
	RIM_TINT = .68;
}
