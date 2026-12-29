shader_type spatial;
render_mode specular_schlick_ggx;

// A02/A03. Keep the original atlas registration on all five slates.
// Only the cast zinc, timber and copper profiles carry a zero vertex mask.
uniform sampler2D slate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 home;
uniform float wetness;
uniform bool lodgings;
varying vec3 at;
varying vec3 side;

void vertex() {
	at=mat3(MODEL_MATRIX)*VERTEX+(MODEL_MATRIX[3].xyz-home);
	side=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float quarry(vec2 block) {
	vec3 n=fract(block.xyx*vec3(.177,.132,.139));
	n+=dot(n,n.zxy+32.97);
	return fract((n.x+n.y)*n.z);
}

float cut(float gap,float radius,float aa) {
	return (1.-smoothstep(radius-aa,radius+aa,gap))*min(1.,1.35*radius/aa);
}

void fragment() {
	bool trim=COLOR.a<.5;
	bool sky=side.y>.34;
	vec2 p=abs(side.y)>.45 ? at.xz : vec2(abs(side.z)>.7 ? at.x : at.z,at.y);
	vec2 dx=dFdx(p),dy=dFdy(p);
	vec2 px=max(vec2(.0004),.54*(abs(dx)+abs(dy)));
	vec2 du=dFdx(UV),dv=dFdy(UV);
	float d=length(VERTEX);
	float broad=1.-smoothstep(41.,93.,d);
	float fine=(1.-smoothstep(16.,49.,d))*(1.-smoothstep(.035,.118,max(px.x,px.y)));
	float bleed=0.;
	float flake=0.;
	if(broad>0.) {
		vec2 scale=vec2(.182,.167);
		vec3 wash=textureGrad(lime,p*scale,dx*scale,dy*scale).rgb;
		if(OUTPUT_IS_SRGB) wash*=wash;
		bleed=(wash.g-.49)*broad;
	}
	if(fine>0.) {
		vec2 scale=vec2(.893,1.036);
		vec3 grain=textureGrad(zinc,p*scale,dx*scale,dy*scale).rgb;
		if(OUTPUT_IS_SRGB) grain*=grain;
		flake=(grain.g-.374)*fine;
	}
	vec3 tint=COLOR.rgb*COLOR.rgb;
	float relief=flake*.0016;
	float wet=wetness*smoothstep(-.14,.8,side.y);
	float rough=.57;
	float ao=1.;
	float metal=.17;
	if(trim) {
		tint*=1.+.91*bleed+.48*flake;
		if(lodgings) tint*=vec3(.817,.901,.834);
	} else {
		// 13 staggered slates x 16 courses on the measured 256 x 254
		// sheet. Neighbouring dormers share the original valley cuts.
		vec3 raw=textureGrad(slate,UV,du,dv).rgb;
		if(OUTPUT_IS_SRGB) raw*=raw;
		tint=(sky ? vec3(.056,.069,.077) : vec3(.042,.054,.063))+raw*1.37;
		metal=0.;
		rough=.782;
		if(sky) {
			vec2 cell=UV*vec2(13.,16.);
			vec2 aa=max(.54*(abs(du)+abs(dv))*vec2(13.,16.),vec2(.001));
			float readable=fine*(1.-smoothstep(.21,.56,max(aa.x,aa.y)));
			if(readable>0.) {
				cell.x+=.52-.5*mod(floor(cell.y),2.);
				vec2 uv=fract(cell);
				vec2 gap=min(uv,1.-uv);
				float leading=cut(gap.y,.024,aa.y);
				float joint=cut(gap.x,.013,aa.x);
				float space=max(leading,joint)*readable;
				float colour=(quarry(floor(cell))-.5)*readable;
				tint*=vec3(1.+.345*colour,1.+.302*colour,1.+.206*colour);
				tint*=1.-.292*space;
				relief+=readable*(.0051*(uv.y-.5)+.0023*colour)-.0038*space;
				rough+=.098*colour+.081*space;
				ao-=.154*space;
			}
			// Lichen below the dormer cheeks, silvery drying along the
			// ridges. The older west wall belongs to the shuttered house.
			float pocket=abs(abs(at.x+5.316)-1.126);
			float east=abs(abs(at.z-.797)-2.106);
			float west_run=smoothstep(1.01,1.62,at.z)*(1.-smoothstep(5.13,5.74,at.z));
			float east_run=smoothstep(3.11,3.91,at.x)*(1.-smoothstep(5.98,6.36,at.x));
			float edge=max((1.-smoothstep(.045,.591,pocket))*west_run,(1.-smoothstep(.05,.51,east))*east_run);
			float low=1.-smoothstep(3.66,4.821,at.y-.67*bleed);
			float moss=clamp(.69*edge+.32*low+.123+1.42*bleed+.59*flake,0.,1.);
			tint=mix(tint,vec3(.086,.116,.075),moss*(lodgings ? .79 : .46));
			tint*=clamp(.916+.99*bleed+.76*flake-.167*edge+.126*smoothstep(7.92,8.85,at.y),.51,1.53);
			wet*=clamp(.812+.28*edge+.3*low+.37*bleed,0.,1.);
			ao-=.13*edge;
		} else {
			tint*=.671+.53*bleed;
		}
	}
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope,vec3(-.32),vec3(.32)));
	tint=clamp(tint*(1.-.269*wet),vec3(.009),vec3(.86));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	AO=ao;
	ROUGHNESS=clamp(rough+.214*flake+.09*bleed-.307*wet,.24,.932);
	METALLIC=metal;
	SPECULAR=.329;
}
