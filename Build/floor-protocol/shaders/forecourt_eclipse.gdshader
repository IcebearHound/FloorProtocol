shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;

// The black ice under an inverted road cools the concrete first, then
// veils the skyline. The actual yellow sign and the inspection route stay
// unobstructed. A teammate in town sees their own daylight, even on CCTV.
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 bay;
uniform vec2 surge;
void vertex() {
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment() {
	float d=textureLod(depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,d)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,d);
	#endif
	vec4 eye=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 rel=mat3(INV_VIEW_MATRIX)*(eye.xyz/max(eye.w,.00001));
	float dist=length(rel);
	vec3 from=CAMERA_POSITION_WORLD-bay;
	vec3 there=from+rel;
	float shadow=surge.y*(1.-smoothstep(12.,20.,length(from)));
	float ground=1.-smoothstep(.12,.29,abs(there.y));
	float r=length(there.xz);
	float faraway=max(1.-step(.000001,d),smoothstep(6.,16.,r));
	float sky=max(1.-step(.000001,d),smoothstep(8.,19.,there.y));
	float cover=mix(.41,.912,faraway);
	vec3 paint=mix(vec3(.046,.072,.081),vec3(.047,.085,.112),sky);
	float rise=clamp(rel.y/max(.01,dist),0.,1.);
	paint+=vec3(.191,.074,.024)*faraway*exp(-rise*4.8);
	cover=mix(cover,.967,sky);
	if (ground>.0 && r<13. && dist>.38) {
		vec2 uv=there.xz;
		vec3 grains=textureLod(concrete,uv*.37,clamp(dist*.275,0.,5.)).rgb;
		if (!OUTPUT_IS_SRGB) { grains=pow(grains,vec3(.4545)); }
		float rock=grains.g*1.39-.45;
		float puddle=1.-smoothstep(6.,9.,r+rock*2.4);
		float radial=sin(r*9.-surge.x*5.)*.5+.5;
		vec2 ripple=vec2(rock*.63+radial*.14+.043*sin(uv.x*19.+surge.x),rock*.35+.2*sin(uv.y*5.-surge.x));
		vec2 p=uv+rel.xz*3.54/max(-rel.y,.13)+ripple;
		float street=exp(-abs(abs(fract((p.y-.39)/3.12)-.5)-.28)*17.);
		float beam=.5+.5*cos(p.x*1.47+surge.x*2.45);
		vec3 lamps=vec3(.78,.243,.079)*street*beam*(1.-smoothstep(3.,9.,length(p)));
		vec3 oil=vec3(.038,.052,.054)+rock*vec3(.067,.041,.048)+.79*lamps;
		oil+=vec3(.21,.102,.057)*exp(-abs(r-3.17+rock*.28)*7.)*radial;
		paint=mix(paint,oil,puddle*ground);
		cover=mix(cover,.899,puddle*ground);
	}
	// Preserve the red brake glass and the watcher's reflection.
	float exposed=(1.-faraway)*smoothstep(1.64,2.82,there.y);
	ALBEDO=OUTPUT_IS_SRGB?paint:pow(max(paint,vec3(.0)),vec3(2.2));
	ALPHA=cover*shadow*(1.-.86*exposed)*smoothstep(.15,1.7,dist);
}
