shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 glass_tint : source_color = vec4(0.66, 0.78, 0.79, 1.0);
uniform float weathering : hint_range(0.0, 1.0) = 0.25;
uniform float opacity : hint_range(0.0, 1.0) = 0.145;
uniform bool single_surface = false;
uniform bool flyscreen = false;
uniform sampler2D screen_mask : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 window_horizon : source_color = vec4(0.);
uniform float pane_end = 172.;
uniform bool street = false;
uniform vec3 district_origin;
uniform float wetness;
uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 pane;

void vertex() {
	vec3 at=mat3(MODEL_MATRIX)*VERTEX;
	vec3 normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	// Dirt remains attached to a moving door; only the height is read in
	// the district frame, so the two station panes sharing this glass stay dry.
	vec2 face=vec2(dot(vec2(normal.z,-normal.x),at.xz),at.y);
	pane=vec3(face,at.y+(MODEL_MATRIX[3].y-district_origin.y));
}

// Existing pane geometry and UVs; no screen texture, refraction or extra camera.
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float smudge(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 dx=dFdx(pane.xy);
	vec2 dy=dFdy(pane.xy);
	// Filter the real weave while it is resolved. Once several texels
	// share a pixel, use one translucent layer, never an alpha depth cut.
	float weave=0.;
	float wire=0.;
	if(flyscreen) {
		vec2 span=fwidth(UV)*vec2(textureSize(screen_mask,0));
		weave=1.-smoothstep(.65,3.,max(span.x,span.y));
		wire=texture(screen_mask,UV).a;
	}
	// Most imported panes already have opposing physical faces. Shade only
	// the visible face; hospital quads explicitly opt into both directions.
	if (!FRONT_FACING && !single_surface) discard;
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) n = -n;
	float grazing = pow(clamp(1.0 - abs(dot(n, normalize(VIEW))), 0., 1.), 5.0);
	float d=length(VERTEX);
	float near_view=street && pane.z>-.32 ? 1.-smoothstep(9.,32.,d) : 1.;
	float dirt=0.;
	float rain=0.;
	if(street && pane.z>-.32) {
		float film=.31;
		if(near_view>0.) {
			vec2 scale=vec2(1.48,.219);
			vec3 trails=textureGrad(zinc,pane.xy*scale,dx*scale,dy*scale).rgb;
			if(OUTPUT_IS_SRGB) trails*=trails;
			film=mix(film,smoothstep(.287,.512,trails.g),near_view);
		}
		float low=1.-smoothstep(.31,1.12,pane.z+.14*film);
		dirt=weathering*(.088+.357*film+.22*low);
		rain=wetness*(.197+.643*film+.16*low);
	} else if(near_view>0.) {
		float dust=smoothstep(.40,.92,smudge(UV*19.));
		float streak=smoothstep(.58,.88,smudge(UV*vec2(47.,3.)));
		dirt=near_view*weathering*(dust*.65+streak*.35);
	}
	ALBEDO=mix(glass_tint.rgb,vec3(.52,.49,.40),dirt*.45)*(1.-.14*rain);
	ROUGHNESS=.14+dirt*.30+.102*(1.-near_view)-.066*rain;
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = opacity + grazing * .36 + dirt * .24 + rain * .061;
	if(flyscreen) {
		ALBEDO=mix(ALBEDO,vec3(OUTPUT_IS_SRGB ? .30 : .075),weave);
		ROUGHNESS=mix(ROUGHNESS,.68,weave);
		ALPHA=mix(.22+.14*grazing+.04*rain,.72*wire,weave);
	}
	// Glass blends after street air. Let it pick up the same sky rather
	// than laying another dark pane over a distant, already misted room.
	if(street && pane.z>-.32) {
		float reach=smoothstep(6.,38.,d)*(1.-weave);
		EMISSION=window_horizon.rgb*reach*(OUTPUT_IS_SRGB ? .42 : .16);
		ALPHA=(ALPHA+.07*reach)*(1.-smoothstep(.5*pane_end,pane_end,d));
	}
}
