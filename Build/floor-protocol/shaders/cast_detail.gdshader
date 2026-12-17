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
uniform vec4 skin_bands = vec4(0.);
uniform float eye_height;
uniform float yoke_length = 67.0;
uniform vec4 cloth_color : source_color = vec4(0.0);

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

void fragment() {
	vec2 cut = vec2(UV2.x/422., (UV2.y - drop)/486.);
	vec2 coord = clamp(cut, vec2(-.488,.009), vec2(.488,.986));
	vec3 cloth = texture(tailoring, panel.xy + coord * panel.zw).rgb;
	float hem = 1. - smoothstep(.76,.987,cut.y);
	float valid = style < 0 ? 0. : smoothstep(.00065,.004,max(cloth.r,max(cloth.g,cloth.b)));
	vec3 base;
	float dye = COLOR.r;
	vec3 flesh = skin_tone.rgb * vec3(.87,.86,.86);
	if (UV2.y < 0.) {
		float nail = (1. - smoothstep(.78,1.16,length((UV-vec2(0.,9.))/vec2(4.9,7.2)))) * COLOR.a;
		float folds = stripe(UV.y-24.,1.) + stripe(UV.y-46.,1.);
		base = flesh * COLOR.g * mix(vec3(1.),vec3(1.07,.88,.91),smoothstep(87.,170.,-UV2.y));
		float joint = stripe(UV.y-23.,6.7)+stripe(UV.y-86.,11.)+stripe(UV.y-44.,6.);
		base *= mix(vec3(1.),vec3(.99,.85,.81),joint*COLOR.a*.56);
		base *= 1. + .07*pores(UV2*.31) + .1*pores(UV2*1.52);
		vec3 nailbed = flesh*mix(vec3(1.29,1.07,1.15),vec3(1.34,1.46,1.42),1.-smoothstep(3.,4.,UV.y));
		base = mix(base*(1.-.13*folds*COLOR.a),nailbed,nail);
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
		base *= COLOR.g * (.93 + .046*thread(UV.x*3.2)*thread(UV.y*2.9));
	} else {
		flesh *= 1. + .045*pores(UV2*.18) + .087*pores(UV2*1.52);
		base = texture(atlas, UV).rgb * .86;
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
		base = mix(base, cloth, COLOR.a * valid * hem);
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
			dye *= 1.-bare*coverage;
		}
		// Cover the old painted cuff before the fabric gives way to skin.
		// The signed field is interpolated on the arm and survives bending.
		if (sleeveless) {
			float arm = smoothstep(.04,.56,COLOR.g)*smoothstep(112.,157.,abs(UV2.x));
			base = mix(base,flesh*COLOR.b,arm);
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
			base = mix(base,finish,smoothstep(-118.,-16.,d));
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
			vec3 skin = flesh * (.72+.41*min(.85,relief));
			base = mix(base,skin,tint*warm);
			dye *= 1.-tint*warm;
		}
	}
	float luma = dot(base, vec3(.299,.587,.114));
	base = mix(base, cloth_color.rgb * (.45 + luma * .9), dye * cloth_color.a);
	ALBEDO = base;
	ROUGHNESS = .8;
	SPECULAR = .18;
	RIM = .1;
	RIM_TINT = .68;
}
