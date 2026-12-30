// The skinned elbow, its two outgoing axes and the inverse of the actual
// handset transform. Distances to the receiver and joint are in metres.
uniform vec4 call_elbow = vec4(0.);
uniform float call_fold = 0.;
uniform vec3 call_upper;
uniform vec3 call_lower;
uniform mat4 call_receiver;
uniform sampler2D call_plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 call_cheek;
varying vec3 call_point;

float call_bar(vec3 p) {
	// Rounded rectangular grip between the two bells.
	vec3 d = abs(p) - vec3(.010,.0045,.073);
	return length(max(d,vec3(0.))) + min(max(d.x,max(d.y,d.z)),0.) - .011;
}

void call_cut(inout vec3 p, inout vec3 n, mat4 model, vec2 chart, vec4 tint) {
	mat3 axes = mat3(model);
	float scale2 = max(dot(axes[0],axes[0]),1.e-9);
	float held = call_elbow.w;
	vec3 at = (model * vec4(p,1.)).xyz;
	if (chart.y < 0.) {
		if (held > 0. && chart.y < -96.) {
			// Only the pads near the bar give under pressure. Do not move
			// the wrist ring or rotate the whole hand to fit one fingertip.
			vec3 local = (call_receiver * vec4(at,1.)).xyz;
			vec2 edge = local.xy - clamp(local.xy,vec2(-.01,-.0045),vec2(.01,.0045));
			vec3 radial = vec3(edge / max(length(edge),.0001),0.) * mat3(call_receiver);
			float pad = max(0.,-dot(radial,normalize(axes * n)));
			float pressure = held * pad * smoothstep(96.,141.,-chart.y) * (1.-smoothstep(.053,.078,abs(local.z)));
			float gap = call_bar(local);
			float move = clamp(.0006-gap,-.0018,.0032) * (1.-smoothstep(.004,.011,gap));
			p += (radial * axes) * (move * pressure / scale2);
		}
	} else if (tint.b > .5 && tint.g > 0.) {
		// Fold up the sewn edge without displacing the bare wrist.
		float d = (tint.g-.5)*284.;
		float hem = smoothstep(-42.,-18.,d)*(1.-smoothstep(-7.,4.,d));
		// On this fitted arm the elbow is 516 mm below the eye in the
		// rest chart. At full flexion the two bones nearly overlap: the
		// nearest-bone rule pulls the cuff onto the wrong side of the fold.
		float station = (chart.y-516.)*.001;
		if (call_fold > 0. && chart.x > 145. && abs(station) < .176) {
			vec3 v = at - call_elbow.xyz;
			vec3 link = normalize(mix(call_upper,call_lower,smoothstep(-.025,.025,station)));
			vec3 offset = v - link*max(0.,dot(v,link));
			float r = length(offset);
			vec3 outward = offset / max(r,.001);
			vec3 hinge = cross(call_upper,call_lower);
			float side = dot(outward,hinge)/max(length(hinge),.001);
			// A narrow olecranon, wider across the two condyles. Rebuild
			// the triceps and flexor belly separately, then taper to the
			// existing wrist before its split seam. Retain the inner crease.
			float triceps = smoothstep(.007,.103,-station);
			float flexor = smoothstep(.005,.071,station);
			float taper = smoothstep(.073,.171,station);
			float radius = .031+.006*side*side+.014*triceps+.007*flexor-.010*taper;
			float sleeve_to_wrist = smoothstep(-.144,-.106,station)*(1.-smoothstep(.117,.176,station));
			float support = call_fold*sleeve_to_wrist*smoothstep(.006,.021,r);
			float adjust = clamp(radius-r,-.026,.013)*support;
			p += (outward * axes)*(adjust/scale2);
			n = normalize(mix(n,(outward * axes)*inversesqrt(scale2),support*.73));
		}
		p += n * (hem * (.0048 + .0013*sin(chart.y*.089+d*.12)) * inversesqrt(scale2));
	}
}

void call_finish(inout vec3 dye, inout vec3 n, inout float rough, inout float shine,
		vec3 pos, vec2 digit, vec2 chart, vec4 tint, vec3 at) {
	float closeup = 1. - smoothstep(2.,3.25,-pos.z);
	bool hand = chart.y < 0.;
	if (closeup <= 0. || (!hand && (tint.b < .5 || tint.g <= .0))) {
		return;
	}
	float d = (tint.g-.5)*284.;
	float skin = hand ? 1. : smoothstep(-1.,1.,d);
	float relief = 0.;
	if (!hand) {
		// Under-fold, double topstitch and the dark contact under the cuff.
		float seam = fillet(d+18.,1.3) + .8*fillet(d+5.,1.24);
		float stitches = (.29+.21*thread(chart.y*1.33+d*.13))*seam;
		float roll = .17*fillet(d+11.,6.)-.34*fillet(d+22.,2.8)-.3*fillet(d,2.9);
		float bunch = fillet(d+31.,31.)*thread(.125*d+.074*chart.y+1.3*sin(.11*chart.y));
		dye *= 1.+closeup*(roll+stitches+.14*bunch);
		relief = .0024*roll+.0013*stitches+.00085*bunch;
	}
	if (skin > 0.) {
		// Reuse the man's own cheek sample and its high frequencies. Rest
		// charts travel with the skin even as the wrist rolls over the dial.
		vec2 uv = chart + vec2(.24*chart.y, 5.*sin(chart.x*.046));
		vec2 sample_uv = call_cheek.xy+(abs(fract(uv/59.)-.5)*44.-11.)*call_cheek.zw;
		vec3 mean = textureLod(call_plate,call_cheek.xy,4.).rgb;
		vec3 detail = textureLod(call_plate,sample_uv,.65).rgb-textureLod(call_plate,sample_uv,2.65).rgb;
		float grain = clamp(dot(detail,vec3(1.4,2.7,.73)),-.25,.25);
		grain *= 1.-smoothstep(2.3,5.,length(fwidth(uv)));
		vec3 tone = mix(skin_tone.rgb,mean,.64)/max(skin_tone.rgb,vec3(.012));
		vec3 stain = clamp(tone,vec3(.82),vec3(1.43)) * vec3(.98,1.08,1.13);
		float held = call_elbow.w;
		float value = grain + .14*pores(uv*.072);
		if (hand) {
			// Follow the baked knuckle and nail masks, preserving finger gaps.
			float u = chart.x + 3.*sin(chart.y*.026);
			float span = mix(13.,21.,smoothstep(0.,100.,-chart.y));
			float tendon = abs(fract((u+3.)/span)-.5);
			float ridge_line = fillet(tendon,.15);
			float knuckle = fillet(chart.y+113.-chart.x*chart.x*.011,11.);
			float run = fillet(chart.y+73.,42.);
			float fold = crease(digit.y-23.+.017*digit.x*digit.x,1.5)+crease(digit.y-44.,1.45);
			value += (.23*ridge_line-.094)*run+(.34*ridge_line-.12)*knuckle-.98*fold*tint.a;
			stain *= mix(vec3(1.),vec3(1.07,.87,.82),knuckle);
			if (held > 0.) {
				vec3 local = (call_receiver * vec4(at,1.)).xyz;
				float bell = max(length(vec2(local.x,abs(local.z)-.086))-.033,abs(local.y+.007)-.031);
				float contact = 1.-smoothstep(.001,.019,min(bell,call_bar(local)));
				value -= .46*held*contact;
			}
			relief += .0018*run*ridge_line-.0013*fold*tint.a;
		} else {
			// Pull the forearm planes into the wrist. A warm, compressed
			// elbow with paired creases breaks up the unlit outside bend.
			vec3 v = at-call_elbow.xyz;
			float elbow = held*(1.-smoothstep(.046,.113,length(v)));
			float arc = dot(v,call_lower)*1000.+chart.y*(.115+.000175*chart.y);
			float fold = crease(arc-32.,1.9)+.77*crease(arc-40.,1.6);
			float axis = chart.y+.083*abs(chart.x)+5.*sin(.029*chart.x);
			float planes = .11*thread(.081*axis)+.056*thread(.169*axis+.025*chart.x);
			float flex = smoothstep(56.,132.,d)*(1.-elbow);
			value += planes*flex - .28*fillet(d-4.,8.) - elbow*(.095+fold);
			stain *= mix(vec3(1.),vec3(1.,.87,.83),elbow);
			relief += .008*planes*flex - .0023*elbow*fold;
		}
		dye *= mix(vec3(1.),stain*max(.33,1.+value),skin*closeup);
		relief += .00049*grain;
		rough = mix(rough,.58-.08*value,skin*closeup*.83);
		shine = mix(shine,.30,skin*closeup*.84);
	}
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 slope = dx*dFdx(relief)/max(dot(dx,dx),1.e-8) + dy*dFdy(relief)/max(dot(dy,dy),1.e-8);
	slope -= n * dot(n,slope);
	n = normalize(n-clamp(slope,vec3(-.22),vec3(.22))*closeup);
}
