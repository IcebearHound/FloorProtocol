shader_type spatial;
// All measurements in the door frame, in metres, even when A01 moves.
// Limit the stone to these faces, never override a merged floor batch.
uniform sampler2D mineral : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxide : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool paving;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float strip(float d, float half_width, float pixel) {
	return 1. - smoothstep(half_width-pixel, half_width+pixel, abs(d));
}

void fragment() {
	vec2 p = paving ? local.xz : local.xy;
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
	if (paving) {
		// An old poured-in-place aggregate floor, with a double green
		// border and small brass dividers instead of a new grid of tiles.
		vec2 edge = min(p-vec2(-3.63,.082),vec2(2.966,3.23)-p);
		float d = min(edge.x,edge.y);
		float pixel = clamp(fwidth(d),.0005,.045);
		float field = 1. - smoothstep(.090,.095,d);
		float fillet = strip(d-.141,.011,pixel);
		float brass = max(strip(d-.095,.002,pixel),strip(d-.175,.002,pixel));
		vec2 grid = abs(fract((p-vec2(.57,.56))/1.14 + .5)-.5)*1.14;
		float crossbar = strip(min(grid.x,grid.y),.002,pixel) * smoothstep(.17,.19,d);
		vec3 jade = vec3(.065,.141,.129);
		tint = mix(vec3(.394,.371,.319),jade,max(fillet,field));
		tint *= 1. + .46*dust + .84*flake;
		tint += .54*(stone-vec3(.205));
		float fragments = smoothstep(.126,.21,abs(flake));
		tint += fragments * sign(flake)*.083;
		// Years of traffic between the lift and the door, but the corners
		// and the footprint of the old mat never got buffed.
		vec2 mat = max(abs(p-vec2(0.,.432))-vec2(.526,.274),vec2(0.));
		float shade = 1.-smoothstep(.0,.057,length(mat));
		tint *= 1.-.42*shade;
		tint = mix(tint, vec3(.096,.069,.052), crossbar*.68);
		tint = mix(tint, vec3(.52,.294,.122), brass);
		float rim = 1.-smoothstep(.0,.54,d+.12*dust);
		float polish = smoothstep(.25,1.62,d*2.+dust);
		tint *= 1.-.41*rim;
		ROUGHNESS = clamp(.67-.20*polish+.19*grain,.34,.87);
		METALLIC = .65*brass;
		depth = .0017*flake + .00035*dust + .0004*brass;
	} else {
		float jamb = max(abs(p.x)-.834,p.y-2.614);
		float spread = .035*grain;
		float low = 1.-smoothstep(1.08,1.38,p.y+spread);
		float corner = 1.-smoothstep(2.62,3.,p.x+spread);
		float reveal = 1.-smoothstep(.0,.24,jamb+spread);
		float stain = max(low*.34,max(corner*.41,.42*reveal));
		float chips = smoothstep(.27,.43,-grain + .29*stain);
		tint = vec3(.558,.492,.393) * (1. + .64*dust + .33*flake);
		tint = mix(tint,vec3(.27,.21,.153) + .31*flake, chips);
		tint *= 1.-stain;
		ROUGHNESS = .89;
		depth = .00065*flake + .00128*dust - .001*chips;
	}
	// Derive a shallow surface gradient in view space. Do not rely on
	// mesh tangents for the two differently oriented faces.
	vec3 x = dFdx(VERTEX);
	vec3 y = dFdy(VERTEX);
	vec3 slope = x * dFdx(depth) / max(dot(x,x),1e-8)
			   + y * dFdy(depth) / max(dot(y,y),1e-8);
	NORMAL = normalize(NORMAL-slope);
	tint = clamp(tint,vec3(.018),vec3(.94));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
}
