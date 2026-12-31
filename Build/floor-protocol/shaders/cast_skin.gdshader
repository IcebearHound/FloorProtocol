shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 skin_tone : source_color;
uniform vec4 root_tone : source_color;
uniform vec4 cheek;
uniform float mm;
uniform vec4 iris_tint : source_color = vec4(.284,.198,.156,1.);
instance uniform float expression = 0.0;
instance uniform float blink = 0.0;
instance uniform vec2 glance = vec2(0.);
// Independent channels: scripted expressions, recorded speech and the
// recipient's gaze (mm), half-smile and binocular convergence.
instance uniform vec2 speech = vec2(0.);
instance uniform vec4 offer = vec4(0.);
// Separate from contact cues: releasing a conversation must never clear
// a service worker's glance towards the plug or a caller's handset.
instance uniform vec4 attention = vec4(0.);
// Only the private contact double thirsts. Shared town materials stay dry.
instance uniform float thirst = 0.0;
instance uniform float impression = 0.0;
// Only late copies hold this expression. The sign picks the higher corner.
instance uniform float crooked_smile = 0.0;
instance uniform vec3 stare_right = vec3(1., 0., 0.);
instance uniform vec3 stare_up = vec3(0., 1., 0.);
// The ward reader alone supplies a sight line in globe mm, lid weight
// and convergence. Slot 11 is the garment's counter_cut.
instance uniform vec4 reader : instance_index(12) = vec4(0.);

bool reading_leaf() {
	return reader.w > 0. && crooked_smile == 0. && thirst == 0. && impression == 0.;
}

void vertex() {
	vec4 focus = (crooked_smile == 0. && offer == vec4(0.)) ? attention : vec4(0.);
	float cheek_pull = max(expression, offer.z);
	float closure = max(blink, .105*cheek_pull - min(0., offer.y)*.063);
	closure = max(closure, -.067*focus.y + .049*focus.z);
	if (crooked_smile != 0.) {
		// No answering squint or blink. Keep the existing attack pose.
		closure = min(0., blink) - .065*abs(crooked_smile);
	}
	vec3 delta = vec3(0., CUSTOM0.x, CUSTOM0.y) * closure;
	if (reading_leaf()) {
		float shut = mix(reader.z, 1., closure);
		delta = (stare_up*CUSTOM0.x + cross(stare_right,stare_up)*CUSTOM0.y)*shut;
	}
	float opening = max(-expression, .92*speech.x);
	delta.y -= opening * CUSTOM0.z;
	// A voiced jaw hinges behind the upper teeth. Keep the original seam
	// and all authored silent openings, including the inverted portrait.
	float voiced = min(speech.x, opening);
	delta.z -= .19*voiced*max(CUSTOM0.z,0.);
	// Move the corners and compress the lower eyelids on the same gesture.
	float biased = cheek_pull*(1.+.14*sign(UV2.x)*offer.z);
	delta += vec3(sign(UV2.x)*3.4, 5.3, 1.2)*CUSTOM0.w*biased;
	if (crooked_smile != 0.) {
		// Keep the seam free for speech and the silent jaw cycle. The
		// corners stay pulled even when the speaker stops mid-sentence.
		float hook = .84*abs(crooked_smile) + .42*sign(UV2.x)*crooked_smile;
		float corner = CUSTOM0.w*(1. - smoothstep(12., 32., abs(UV2.y + 69.)));
		delta += vec3(2.3*sign(UV2.x), 5.4, .8)*corner*max(0., hook - biased);
	}
	if (COLOR.b < .38 && COLOR.r > .01) {
		vec2 mouth = vec2(UV2.x, UV2.y + 69.)/vec2(32., 15.);
		float lip = (1. - smoothstep(.30, 1.23, length(mouth)))*speech.y;
		delta.z += lip*3.45;
		delta.x -= lip*UV2.x*.19;
		// Rounded vowels project the centre; wide vowels tighten the
		// cheek at both corners without cancelling a scripted smile.
		float spread = max(0.,voiced-speech.y)*CUSTOM0.w;
		delta.x += sign(UV2.x)*spread*1.43;
		delta.y += spread*.54;
		vec2 brow = vec2(abs(UV2.x)-30., UV2.y-23.)/vec2(25., 12.);
		float raise = 1. - smoothstep(.15, 1.34, length(brow));
		delta.y += raise*(offer.z*(2.6-.92*sign(UV2.x)) + speech.x*.87 + focus.z*(1.35+.39*sign(UV2.x)));
		delta.z += .42*raise*offer.z;
	}
	VERTEX += delta*mm;
	if (thirst > 0.0) {
		VERTEX.y -= CUSTOM0.z * mm * thirst * 1.58;
		VERTEX.x += CUSTOM0.w * mm * sign(UV2.x) * 8.0 * thirst;
		VERTEX.y -= CUSTOM0.z * mm * impression * 1.06;
	}
}

float grain(vec2 pos) {
	vec3 p = fract(vec3(pos.xyx) * .1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 tone = skin_tone.rgb;
	vec3 albedo = texture(plate, UV).rgb;
	float eye = COLOR.b;
	vec2 lock_shift = vec2(0.);
	if (eye > .8) {
		// Eye sockets and lash shadows stay on the head; the iris alone
		// follows the gaze. The two globes have the same local UV2 frame.
		float side = sign(UV.x - cheek.x + 37.*cheek.z);
		vec4 look = (offer == vec4(0.)) ? attention : offer;
		vec2 local = UV2 - vec2(0., .39) - glance - look.xy + vec2(side*look.w, 0.);
		if (reading_leaf()) {
			// Male_36's globe equator is +1.1 on the fitted UV2 chart.
			local = UV2 - vec2(0.,1.1) - reader.xy - .16*glance + vec2(side*reader.w,0.);
		}
		if (crooked_smile != 0.) {
			// VIEW starts at each cornea: close lenses naturally converge
			// the eyes. Use the 12.1 mm globe, bounded by the lid opening.
			vec3 sight = mat3(INV_VIEW_MATRIX)*VIEW;
			vec3 right = normalize(mat3(MODEL_MATRIX)*stare_right);
			vec3 up = normalize(mat3(MODEL_MATRIX)*stare_up);
			lock_shift = clamp(12.1*vec2(dot(sight,right),dot(sight,up)), vec2(-4.6,-2.8), vec2(4.6,2.1));
			local = UV2 - vec2(0., .39) - lock_shift;
		}
		float radius = length(local);
		float angle = atan(local.y, local.x);
		float pixel = clamp(fwidth(radius), .14, 3.);
		float resolve = 1.-smoothstep(.22,1.05,pixel);
		float fibres = sin(angle*39. + sin(angle*17.) + radius*.72);
		vec3 iris = iris_tint.rgb * (1.14 + resolve*(.21*fibres + .09*sin(angle*62.)));
		iris *= 1. - .36*clamp(local.y/5., -.9, .9);
		iris = mix(iris, vec3(.011,.006,.006), smoothstep(4.4,5.9,radius));
		iris = mix(vec3(.003,.002,.003), iris, smoothstep(2.14,2.64,radius));
		float wing = smoothstep(5.,12.,abs(UV2.x));
		vec3 white = vec3(.415,.365,.329)*mix(vec3(1.),vec3(.72,.49,.46),wing);
		float upper = UV2.y + .022*UV2.x*UV2.x + (crooked_smile != 0. ? min(blink,0.) : blink)*6.;
		if (reading_leaf()) {
			// The narrowed aperture already hides both corners. Keep the
			// remaining strip of sclera distinct from the blue limbus.
			upper += reader.z*(1.-blink)*8.4;
			white = mix(vec3(.50,.466,.428),vec3(.335,.214,.19),wing);
			albedo = mix(iris,white,smoothstep(5.38,6.27,radius));
			albedo *= 1. - .46*smoothstep(-.35,4.65,upper);
			albedo *= 1. - .22*smoothstep(2.,5.,-UV2.y);
		} else {
			albedo = mix(iris,white,smoothstep(5.62,6.62,radius));
			albedo *= 1. - .70*smoothstep(-1.6,4.5,upper);
			albedo *= 1. - .37*smoothstep(1.2,5.,-UV2.y);
		}
		// A narrow reflection broken into two panes rather than one painted
		// dot. Keep its energy across a sub-pixel footprint in the hallway.
		vec2 window = local - vec2(-1.38,1.12);
		float edge = length(window*vec2(.82,1.22));
		float reflection = 1.-smoothstep(.20,.80+.48*pixel,edge);
		reflection *= .66+.34*smoothstep(.02,.27,abs(window.x-.25));
		float bounce = 1.-smoothstep(.0,.68+.28*pixel,length(local-vec2(2.26,-1.52)));
		albedo += (vec3(.57,.64,.72)*reflection + vec3(.23,.20,.16)*bounce)/(1.+.29*pixel);
		// The corneal cap is wetter than the sclera. Its real highlight
		// moves with the lamp, while the reflected window stays readable.
		float cap = 1.-smoothstep(4.8,7.4,radius);
		ROUGHNESS = mix(.37,.18,cap);
		SPECULAR = mix(.26,.37,cap);
	} else if (eye > .6) {
		float opening = smoothstep(.09,.69,max(-expression,speech.x));
		vec3 enamel = vec3(.39,.32,.255)*COLOR.g;
		ROUGHNESS = .5;
		SPECULAR = .1;
		if (-VERTEX.z<2.8 && thirst==0.) {
			// portrait.py bakes a curved upper arch with 8 mm incisors.
			// The scalloped bottom edge is geometry. Roll the enamel back
			// into the contacts without cutting black lines through it.
			float x = UV2.x;
			float pixel = max(.12,fwidth(x));
			float detail = (1.-smoothstep(.95,2.8,-VERTEX.z))*(1.-smoothstep(.72,2.,pixel));
			float along = fract((x+.14+.026*(UV2.y+70.))*.125)*2.-1.;
			float margin = (1.-abs(along))*4.;
			float contact = 1.-smoothstep(.0,.38+.62*pixel,margin);
			float roll = 1.-smoothstep(.0,1.88,margin);
			float lateral = smoothstep(7.3,9.,abs(x));
			// Recover crown height from the baked occlusion, independent
			// of the two sculpts' different lip seam heights.
			float arc = 1.-.74*smoothstep(2.,16.,abs(x));
			float tip = smoothstep(.57,.89,COLOR.g/arc);
			vec3 ivory = mix(vec3(.49,.425,.351),vec3(.52,.486,.425),tip);
			ivory *= COLOR.g*(1.-.11*lateral)*(1.-.23*roll-.33*contact);
			enamel = mix(enamel,ivory,detail);
			vec3 side = dFdx(VERTEX)*dFdx(x)+dFdy(VERTEX)*dFdy(x);
			side -= NORMAL*dot(NORMAL,side);
			// A soft shoulder catches the key light on each tooth, not
			// on the whole dental strip at once.
			side /= max(.0000001,length(side));
			NORMAL = normalize(NORMAL+side*along*(.13+.31*roll)*detail);
			ROUGHNESS += (.11*contact-.065*tip)*detail;
			SPECULAR *= mix(1.,opening*(1.-.65*roll),detail);
		}
		albedo = mix(vec3(.013,.004,.005),enamel,opening);
	} else if (eye > .38) {
		albedo = vec3(.033,.018,.017);
		ROUGHNESS = .67;
		SPECULAR = .14;
	} else {
		// Extend the cheek to the temples, ears and neck. The folds
		// already have occlusion; a second tint leaves a red seam.
		float footprint = length(fwidth(UV2));
		float portrait = 1.-smoothstep(1.6,3.65,-VERTEX.z);
		float micro = (1.-smoothstep(.94,4.7,footprint))*portrait;
		vec3 average = textureLod(plate, cheek.xy, 4.).rgb;
		tone = mix(tone, average, .64);
		if (micro>0. && COLOR.r<1.) {
			vec2 offset = abs(fract(UV2 / 47.) - .5) * 44. - 11.;
			vec2 sample_uv = cheek.xy+offset*cheek.zw;
			vec3 pores = textureLod(plate,sample_uv,clamp(log2(max(.1,footprint*1.47)),0.,2.5)).rgb;
			vec3 blur = textureLod(plate,sample_uv,2.5).rgb;
			tone += clamp(pores-blur,vec3(-.092),vec3(.092)) * (.52*micro);
		}
		albedo = mix(tone, albedo, COLOR.r);
		float grain_mask = (1.-smoothstep(.45,1.5,footprint))*portrait;
		vec2 socket = vec2(abs(UV2.x)-33.,UV2.y);
		float lid = 1.-smoothstep(.4,1.,length(socket/vec2(21.,10.)));
		float cavity = COLOR.g;
		if (reading_leaf() && portrait>0.) {
			// On plate 6 the photographed upper fold is only 5% of cheek
			// red at y=8, before the sculpted cavity and the ward light.
			// Rebuild that skin band; leave the brows and real lashes.
			float orbit = 1.-smoothstep(.54,1.,length((socket+vec2(0.,1.6))/vec2(23.,15.)));
			float band = orbit*COLOR.r*portrait;
			float pigment = 1.-smoothstep(.075,.52,albedo.r/max(.03,tone.r));
			albedo = mix(albedo,tone*vec3(.50,.422,.395),.72*pigment*band);
			cavity = mix(cavity,sqrt(cavity),.77*band);
		} else if (lid>0. && portrait>0. && crooked_smile==0. && thirst==0.) {
			// On high-contrast plates the photographed orbital fold sits
			// under a second, sculpted shadow. Return a little cheek bounce
			// where they overlap. Keep the socket interior, brows, actual
			// lash strip and the entire moving cornea on their own masks.
			float pigment = 1.-smoothstep(.055,.32,albedo.r/max(.024,tone.r));
			float overlap = smoothstep(.15,.44,COLOR.g)*(1.-smoothstep(.72,.98,COLOR.g));
			float lift = lid*portrait*COLOR.r*pigment*overlap;
			albedo = mix(albedo,tone*vec3(.44,.39,.36),.34*lift);
		}
		albedo *= cavity;
		albedo = mix(albedo, vec3(.018,.004,.007), min(1.,COLOR.a*1.7));
		float roots = min(1.,eye * 3.4)*.86;
		if (portrait>0.) {
			albedo *= 1. + .06*grain_mask*(grain(floor(UV2 * 1.6))-.5);
			// Fine, directionally brushed brow texture over the original brows.
			vec2 brow = vec2(abs(UV2.x)-32.,UV2.y-21.);
			brow.y += .01*brow.x*brow.x;
			float arch = 1. - smoothstep(.69,1.,length(brow/vec2(28.,10.)));
			float pigment = 1.-smoothstep(.18,.64,albedo.r / max(tone.r,.03));
			float strand = UV2.y*3.1 - abs(UV2.x)*(.72-brow.x*.032);
			albedo *= 1.+.19*sin(strand+2.*grain(floor(UV2*vec2(.3,1.2))))*(1.-smoothstep(1.7,3.4,fwidth(strand)))*pigment*arch*portrait;
		}
		if (eye>0. && micro>0.) {
			// Keep the fitted follicle boundary, including receding
			// temples. Sweep out from the brow in sculpt space. Resolve
			// the soft root first and individual hairs only up close.
			float comb = UV2.x-.23*(UV2.y-51.)*sin(UV2.x*.031);
			float group = 2.13*comb+.58*sin(.79*comb+.17*UV2.y);
			float strand = 6.94*comb+.95*sin(group)+.15*UV2.y;
			float fringe = .67*sin(group)*(1.-smoothstep(1.,3.,fwidth(group)));
			fringe += .66*sin(strand)*(1.-smoothstep(1.,3.,fwidth(strand)));
			float soft = roots*(1.-roots);
			roots = clamp(roots+soft*(.16+fringe)*micro,0.,1.);
		}
		albedo = mix(albedo, root_tone.rgb*.5, roots);
		// Shallow texture relief, in metres in view space. The highlights
		// turn with the actual key light rather than with the portrait.
		float nose = 1.-smoothstep(.24,1.,length(vec2(UV2.x,UV2.y+19.)/vec2(23.,35.)));
		float lip = 1.-smoothstep(.2,1.,length(vec2(UV2.x,UV2.y+68.)/vec2(30.,12.)));
		// Vascular warmth reaches the cheekbone, not the beard, whites
		// or lip cavity. Keep pigmentation tied to each portrait.
		float flush = 1.-smoothstep(.1,1.,length((socket+vec2(-8.,26.))/vec2(26.,21.)));
		float blood = (.77*flush+.58*lid+.51*nose+.68*lip)*COLOR.r*(1.-COLOR.a);
		albedo *= mix(vec3(1.),vec3(1.05,.963,.946),blood);
		if (micro>0. && lip>0.) {
			// Short vertical furrows fan out over the vermilion. Preserve
			// the cavity and leave the actual seam and speech socket fixed.
			float line = UV2.x*(1.+.009*(UV2.y+69.))+.31*sin(UV2.x*1.39);
			float crease = smoothstep(.31,1.,sin(line*4.4));
			float flesh = lip*grain_mask*COLOR.r*(1.-COLOR.a);
			albedo *= 1.+(.042-.131*crease)*flesh;
			float bounce = smoothstep(.11,.93,COLOR.a)*lip*micro;
			albedo += vec3(.014,.002,.001)*bounce*(1.-smoothstep(-71.,-65.,UV2.y));
		}
		float T = max(nose,.52*(1.-smoothstep(23.,68.,abs(UV2.x)))*smoothstep(15.,37.,UV2.y));
		float neck = 0.;
		if (portrait>0. && UV2.y < -88.) {
			// UV2 is the continuous sculpt in mm, not the projected face
			// photograph. Carry the cheek into the shadow below the jaw.
			neck = smoothstep(88.,123.,-UV2.y)*(1.-COLOR.r)*portrait;
			float weather = smoothstep(.11,.24,root_tone.g);
			float x = UV2.x-28.*clamp(UV2.x/36.,-1.,1.);
			float fold = UV2.y+144.-.0014*x*x+.036*x+1.47*sin(.083*x);
			float furrow = 1.-smoothstep(.0,1.56,abs(fold));
			furrow += .64*(1.-smoothstep(.0,1.3,abs(fold+15.+.056*x)));
			float ridge = 1.-smoothstep(.0,2.2,abs(fold-1.81));
			float tendon = abs(x)-29.+.59*(UV2.y+141.);
			float band = smoothstep(-14.,0.,tendon)*(1.-smoothstep(.0,17.,tendon));
			float lift = (.064*ridge-.141*furrow)*(.29+.71*weather)*grain_mask;
			float warmth = .12*smoothstep(.27,.78,COLOR.g);
			albedo *= 1.+(vec3(1.,.94,.9)*warmth+lift+.098*band)*neck;
		}
		float relief = dot(albedo,vec3(.36,.52,.12));
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 slope = dx*dFdx(relief)/max(dot(dx,dx),0.00000001) + dy*dFdy(relief)/max(dot(dy,dy),0.00000001);
		// The printed lower-lid shadow is pigment, not a second ridge.
		// Keep the sculpt normal through the trough and feather the
		// derivative relief back over the cheek, not across the lashes.
		float relief_gain = .00048;
		if (reading_leaf() && portrait>0.) {
			float trough = length((socket+vec2(2.,8.))/vec2(32.,28.));
			relief_gain *= mix(1.,smoothstep(.58,1.,trough),portrait*COLOR.r);
		}
		if (relief_gain>0.) {
			NORMAL = normalize(NORMAL - clamp(slope*relief_gain,vec3(-.12),vec3(.12)));
		}
		// Rim light belongs on the moist lip, not the dark inner fold.
		float surface_lip = lip*(1.-COLOR.a);
		ROUGHNESS = .62 - .12*T - .123*surface_lip - .052*lid + .09*roots + .058*neck;
		SPECULAR = (.29 + .055*T + .075*surface_lip - .07*roots - .055*neck)*(1.-.86*COLOR.a);
	}
	if (thirst > 0.0) {
		if (eye > .8) {
			float glint = 1.0-smoothstep(.33,.90,length(UV2-vec2(.15,.52)-lock_shift));
			albedo = mix(albedo, vec3(.004,.002,.003), thirst);
			EMISSION = vec3(1.0,.71,.32)*glint*thirst;
		} else if (eye > .6) {
			float tip = smoothstep(.65,.98,COLOR.g);
			albedo = mix(albedo,vec3(.004,.0003,.0006)+vec3(.29,.12,.076)*tip,thirst);
			SPECULAR = mix(SPECULAR,.07,thirst);
		} else if (eye < .38) {
			vec2 p = vec2(abs(UV2.x)-31.,UV2.y);
			float vein = sin(UV2.x*1.8+sin(UV2.y*.14))*.52+sin(UV2.x*3.1-p.y*.13)*.33;
			float stain = 1.-smoothstep(.25,1.32,length(p/vec2(27.,19.))+.09*vein);
			float track = p.x+sin(p.y*.081)*2.+sign(UV2.x)*2.6;
			float streak = (1.-smoothstep(.57,5.,abs(track)+vein))*(1.-smoothstep(33.,66.,-p.y))*step(p.y,-3.);
			float lip = 1.-smoothstep(.49,1.35,length(vec2(UV2.x,p.y+68.)/vec2(32.,11.))+.14*vein);
			albedo = mix(albedo,vec3(.21,.26,.235)*dot(albedo,vec3(.9,1.,1.4)),thirst);
			albedo = mix(albedo,vec3(.018,.002,.004),thirst*max(max(stain,streak*.83),lip*.86));
			float hollow = smoothstep(.048,.43,COLOR.a);
			albedo = mix(albedo,vec3(.003,.0002,.0006),hollow*thirst);
			SPECULAR *= 1.-hollow*thirst;
			ROUGHNESS -= streak*.32*thirst;
		}
	}
	if (impression > 0.) {
		// Same courier face all the way into the lens. The machine keeps
		// printing the missing signature across it, even across one eye.
		vec2 tag=UV2;
		tag.y+=tag.x*.54+2.2*sin(tag.x*.083);
		float down=1.-smoothstep(-5.,1.,tag.y+93.-125.*impression);
		float band=1.-smoothstep(11.,13.,abs(tag.y+24.));
		float bar=step(.46,fract(sin(floor(tag.x*.72)*112.43)*244.59));
		float seal=1.-smoothstep(.75,1.37,abs(length(tag-vec2(-32.,-43.))-9.));
		float press=impression*down;
		albedo=mix(albedo,vec3(.45,.372,.261),.74*press*band);
		albedo=mix(albedo,vec3(.002,.001,.0006),bar*band*press);
		albedo=mix(albedo,vec3(.49,.033,.006),seal*press);
	}
	ALBEDO = albedo;
}
