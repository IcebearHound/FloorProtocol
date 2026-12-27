shader_type spatial;
// A01 sits far from the world origin. Project in building metres so that
// poured sections line up across separate slabs AND baked spatial batches.
uniform sampler2D mineral : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxide : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform mat4 block_from_world;
uniform bool paving;
uniform bool tread;
uniform bool exterior;
varying vec3 local;
varying vec3 face;

void vertex() {
	mat4 basis = block_from_world * MODEL_MATRIX;
	local = (basis * vec4(VERTEX,1.)).xyz;
	face = normalize(mat3(basis)*NORMAL);
}

float strip(float d, float half_width, float pixel) {
	return 1. - smoothstep(half_width-pixel, half_width+pixel, abs(d));
}

// Distance to the actual returns, not a separate picture-frame rug in
// front of each flat. The border turns once from the vestibule to the lift.
float edge_distance(vec2 p) {
	float edge = min(10.27-abs(p.x),13.27-abs(p.y));
	edge = min(edge, length(max(p + vec2(1.27,4.27), vec2(0.))));
	vec2 shaft = max(abs(p-vec2(1.3,-5.02))-vec2(2.60,2.03),vec2(0.));
	vec2 stair = max(abs(p-vec2(8.40,-3.34))-vec2(1.91,3.64),vec2(0.));
	edge = min(edge,min(length(shaft),length(stair)));
	vec2 pocket = max(abs(p-vec2(-1.70,-3.1))-vec2(.4,.11),vec2(0.));
	edge = min(edge,length(pocket));
	if (p.x >= 6.65 && p.y <= .35 && p.y >= -5.9) {
		// The half-landing and open ground below the return flight are
		// inside the stair void, not a solid green inlay.
		edge = min(min(p.x-6.65,10.27-p.x),p.y+5.90);
	}
	if (local.y < 7.9) {
		vec2 island = max(abs(p-vec2(5.73,5.875))-vec2(4.66,3.155),vec2(0.));
		edge = min(edge, min(abs(p.x+1.92),length(island)));
		edge = min(edge,abs(p.y+6.97));
	}
	return edge;
}

void fragment() {
	vec2 p = abs(face.y) > .6 ? local.xz : vec2(abs(face.z) > .6 ? local.x : local.z, local.y);
	vec3 stone = texture(mineral, p * .59).rgb;
	vec3 weather = texture(lime, p * vec2(.245,.37)).rgb;
	vec3 speck = texture(oxide, p * vec2(1.1,.81)).rgb;
	if (OUTPUT_IS_SRGB) {
		stone *= stone;
		weather *= weather;
		speck *= speck;
	}
	float flake = speck.g - .31;
	float dust = (weather.g-.465) * 1.75 + .5 * (stone.g-.41);
	float grain = flake + dust;
	float depth;
	vec3 tint;
	if (paving && face.y > .6) {
		float d = edge_distance(p);
		float pixel = clamp(fwidth(d)*.55,.0005,.045);
		float hall = 1.;
		if (local.y < 7.9) {
			// The rooms retain plain stone. The brass stops at the thresholds.
			if (p.x < -2. || p.y < -7.05 || (p.x > 1.15 && abs(p.y-5.875)<3.075)) {
				hall = 0.;
				d = min(10.27-abs(p.x),13.27-abs(p.y));
			}
		}
		float rim = (tread ? 0. : hall);
		float field = 1.-smoothstep(.091-pixel,.091+pixel,d);
		float fillet = strip(d-.137,.010,pixel);
		float brass = rim * max(strip(d-.096,.002,pixel),strip(d-.171,.002,pixel));
		vec2 grid = abs(fract((p-vec2(-.41,.44))/1.14 + .5)-.5)*1.14;
		float gap = min(grid.x,grid.y);
		float width = clamp(max(fwidth(p.x),fwidth(p.y))*.5,.0005,.04);
		float line = strip(gap,.002,width) * min(1.,.0036/width);
		float joint = tread ? 0. : line * smoothstep(.17,.19,d);
		vec3 jade = vec3(.058,.136,.113);
		tint = mix(vec3(.394,.371,.319),jade,max(fillet,field)*rim);
		tint *= 1. + .46*dust + .84*flake;
		tint += .54*(stone-vec3(.205));
		float fragments = smoothstep(.126,.21,abs(flake));
		tint += fragments * sign(flake)*.083;
		tint = mix(tint, vec3(.096,.069,.052), joint*.68);
		tint = mix(tint, vec3(.52,.294,.122), brass);
		tint *= 1.-.39*(1.-smoothstep(.0,.49,d+.12*dust));
		float polish = smoothstep(.25,1.62,d*2.+dust);
		ROUGHNESS = clamp(.67-.20*polish+.19*grain,.34,.87);
		METALLIC = .65*brass;
		depth = .0017*flake + .00035*dust + .0004*brass;
	} else {
		float h = mod(local.y+.045,4.)-.045;
		float spread = .035*grain;
		float low = 1.-smoothstep(1.07,1.39,h+spread);
		float high = smoothstep(3.47,3.86,h+spread);
		float stain = low*.29 + high*.15;
		float chips = smoothstep(.27,.43,-grain + .29*stain);
		tint = vec3(.558,.506,.424) * (1. + .54*dust + .29*flake);
		tint = mix(tint,vec3(.3,.25,.19) + .27*flake, chips);
		if (abs(face.y)>.6) tint = vec3(.62,.59,.53)*(1.+.19*dust);
		else tint *= 1.-stain;
		if (exterior) {
			// Washed render on the original surveyed shell. A sill leaves
			// twin runs of rain below its horns; slabs darken at their lips.
			float bay = abs(mod(p.x + 1.5,3.)-1.5);
			float sill = (1. - smoothstep(.65,.86,bay)) * (1. - smoothstep(1.14,1.25,h));
			float rain = texture(lime, p * vec2(1.27,.128)).r;
			if (OUTPUT_IS_SRGB) rain *= rain;
			float runoff = (1. - smoothstep(.0,.13,abs(bay-.675))) * smoothstep(.18,.47,rain);
			float belt = 1. - smoothstep(.09,.24,abs(h-3.765));
			float upper = smoothstep(3.62,3.83,local.y);
			tint *= mix(vec3(.94,.95,.93),vec3(.8,.81,.76),upper);
			tint *= 1.+.49*dust+.37*(rain-.45);
			tint *= 1.-sill*(.12+.29*runoff)*smoothstep(.1,1.21,h+grain)-.28*belt;
			if (local.y>27.82) tint *= .65;
		}
		if (tread) tint *= .56;
		ROUGHNESS = .89;
		depth = .00065*flake + .00128*dust - .001*chips;
	}
	vec3 x = dFdx(VERTEX);
	vec3 y = dFdy(VERTEX);
	vec3 slope = x * dFdx(depth) / max(dot(x,x),1e-8)
			   + y * dFdy(depth) / max(dot(y,y),1e-8);
	NORMAL = normalize(NORMAL-slope);
	tint = clamp(tint,vec3(.018),vec3(.94));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
}
