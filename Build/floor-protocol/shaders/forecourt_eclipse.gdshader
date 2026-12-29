shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;

// One existing depth pass. Only exposed concrete near this bay pays for
// the water film. A far CCTV / second local view keeps its own daylight.
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 bay;
uniform vec3 surge;
uniform vec4 head_0;
uniform vec4 head_1;
uniform vec4 head_2;
varying float cover;
varying vec3 from_bay;

void vertex() {
	from_bay=CAMERA_POSITION_WORLD-bay;
	cover=surge.y*(1.-smoothstep(12.,20.,length(from_bay)));
	POSITION=cover>.003?vec4(VERTEX.xy,1.,1.):vec4(2.,2.,1.,1.);
}

// Project each pair of lamps into the puddle. A broken, elongated return
// follows the car's yaw and the viewer rather than scrolling across the HUD.
vec2 reflection(vec2 p, vec4 car, float blur) {
	vec2 d=car.zw;
	vec2 local=p-car.xy;
	float along=dot(local,d);
	float side=abs(dot(local,vec2(-d.y,d.x)));
	vec2 gap=vec2(abs(side-.46),abs(abs(along)-2.12));
	gap*=vec2(3.6,1.2)/blur;
	float beam=dot(d,d)/(1.+dot(gap,gap)*3.);
	float facing=smoothstep(-.65,1.29,along);
	return vec2(facing,1.-facing)*beam;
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
	vec3 there=from_bay+rel;
	float ground=1.-smoothstep(.064,.212,abs(there.y));
	float r=length(there.xz);
	float skyline=1.-step(.000001,d);
	float faraway=max(skyline,smoothstep(6.6,16.,r));
	float sky=max(skyline,smoothstep(8.,19.,there.y));
	float opacity=mix(.39,.89,faraway);
	vec3 paint=mix(vec3(.046,.072,.081),vec3(.042,.086,.128),sky);
	float rise=clamp(rel.y/max(.01,dist),0.,1.);
	paint+=vec3(.112,.061,.033)*faraway/(1.+rise*8.2);
	opacity=mix(opacity,.96,sky);
	if (ground>.0 && r<10. && dist>.38) {
		vec2 uv=there.xz;
		float lod=clamp(dist*.245,0.,4.);
		vec2 rock=textureLod(concrete,uv*.38,lod).rg;
		float pool=textureLod(concrete,.104*uv,2.).g;
		if (!OUTPUT_IS_SRGB) { rock=sqrt(max(rock,vec2(.0))); pool=sqrt(max(pool,.0)); }
		float puddle=ground*(1.-smoothstep(5.14,8.9,r+pool*2.39));
		float slick=1.-smoothstep(.315,.586,pool+.42*(rock.g-.36));
		vec2 bend=vec2(sin(uv.x*17.+uv.y*7.+surge.x*3.4),cos(uv.y*19.-surge.x*2.71+uv.x*4.));
		vec2 scatter=(rock-.36)*.83+bend*vec2(.064,.074);
		vec2 p=uv+rel.xz*4.43/max(-rel.y,.19)+scatter;
		float slope=1.-clamp(-rel.y/dist,0.,1.);
		float blur=.88+.83*slope+.56*(1.-slick);
		vec2 lamps=reflection(p,head_0,blur)+reflection(p,head_1,blur)+reflection(p,head_2,blur);
		vec3 lights=vec3(1.,.817,.529)*lamps.x*(1.+.56*surge.z)+vec3(.81,.128,.044)*lamps.y;
		vec3 water=vec3(.031,.047,.054)+vec3(.046,.121,.161)*(slope*slope)+rock.g*vec3(.113,.094,.079);
		water+=lights*(.14+.92*slick)*(.59+rock.g);
		paint=mix(paint,water,puddle);
		opacity=mix(opacity,.51+.31*slick,puddle);
	}
	float exposed=(1.-faraway)*smoothstep(1.57,2.73,there.y);
	ALBEDO=OUTPUT_IS_SRGB?paint:paint*paint;
	ALPHA=opacity*cover*(1.-.88*exposed)*smoothstep(.15,1.7,dist);
}
