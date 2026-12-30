shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
// The rain is on the road, not on the player's screen. Water carries the
// shadow of the coat behind you. The bell sends ripples through that water.
uniform sampler2D silhouettes : repeat_disable, filter_linear_mipmap;
uniform sampler2D fogged : repeat_enable, filter_linear_mipmap;
uniform sampler2D ground_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float grade[9];
uniform float age;
uniform float pressure;
uniform float reach;
uniform float limit;
uniform float bell;
uniform float tilt = 0.;
uniform float ink;
uniform bool white;
// Project into the actual floor, with separate height checks for the
// curb and the recessed drainage strip. The street trace supplies a hard
// stop at obstacles. Reject the sides of parked cars and vertical walls.
void fragment(){
	float z = textureLod(ground_depth,SCREEN_UV,.0).r;
	vec4 clip=vec4(SCREEN_UV*2.-1.,mix(CLIP_SPACE_FAR,1.,z),1.);
	vec4 eye=INV_PROJECTION_MATRIX*clip;
	vec3 road=(INV_VIEW_MATRIX*vec4(eye.xyz/max(eye.w,.00001),1.)).xyz;
	vec3 local=transpose(mat3(MODEL_MATRIX))*(road-MODEL_MATRIX[3].xyz);
	vec2 p=vec2(local.x,4.-local.z);
	int i=clamp(int(floor(p.y)),0,7);
	float h=mix(grade[i],grade[i+1],fract(p.y));
	vec3 normal=normalize(cross(dFdx(road),dFdy(road)));
	if (abs(normal.y)<.72 || abs(local.y-h)>.326 || abs(p.x)>2.125 || p.y<.0 || p.y>limit) {
		discard;
	}
	vec2 grit=texture(fogged,road.xz*.81).rg;
	vec2 tile=texture(fogged,road.xz*.233+grit*.047).rg;
	float end=(1.-smoothstep(limit-.63,limit,p.y))*smoothstep(.01,.58,p.y);
	float d=length(p-vec2(.0,.6));
	float wave=0.;
	if(white && bell>0.) {
		for(int ring=0;ring<3;ring++){
			float delta=d-7.6*fract(bell*.68-float(ring)*.319);
			float chord=delta+.084*(grit.g-.5);
			wave+=exp(-16.*abs(chord))+.21*exp(-21.*abs(chord+.141));
		}
		wave*=(.32+.68*pressure)*(1.-tilt);
	}
	// Stretch early in the approach. The ribbed top reaches the runner
	// before either of the keeper's real feet does.
	float length_m=min(reach,limit+.26)*(.984+.016*sin(5.*age));
	float v=p.y/max(.3,length_m);
	float sway=sin(age*4.48)*.037*v+.032*sin(1.77*p.y+age);
	// The boots stay put. The neck in the water bends with the head
	// behind the player, even if they never look over their shoulder.
	sway+=tilt*smoothstep(.55,.84,v)*.53;
	vec2 uv=vec2(.5+(p.x+sway)/(2.31+1.445*v),1.-v);
	vec2 blur=(tile-.5)*.039+.014*(grit-.5);
	uv+=blur;
	uv.y+=.017*wave+.005*sin(p.y*21.+grit.x*3.+age*5.);
	uv.x=.5*(clamp(uv.x,.001,.999)+(white?1.:0.));
	float shade=texture(silhouettes,uv).r;
	float feather=texture(silhouettes,uv+vec2(.006,-.007)).r;
	float penumbra=texture(silhouettes,uv+vec2(-.007,.006)).r;
	float body=(.46*shade+.32*feather+.22*penumbra)*smoothstep(-.03,.04,uv.y);
	float hem=abs(shade-penumbra);
	float stain=abs(p.x)+.087*sin(4.*p.y+tile.x)+.268*(tile.y-.5)+.13*(grit.y-.5);
	float rim=1.-smoothstep(.019,.122,abs(stain-.91-.097*sin(3.*p.y)));
	float film=(1.-smoothstep(.63,1.322,stain))*(1.-smoothstep(.71,1.03,v));
	float spec=pow(max(0.,sin(p.y*13.+p.x*.52+tile.x*11.+age*2.36)),14.);
	vec3 tint=white ? vec3(.21,.315,.316) : vec3(.386,.048,.016);
	vec3 base=mix(vec3(.007,.012,.013),vec3(.063,.095,.098),grit.x);
	base+=tint*(spec*.208+rim*.194)*(.38+tile.x);
	base=mix(base,vec3(.0018,.0022,.0038),min(1.,body*1.6));
	base+=tint*(wave*.91+hem*(.061*pressure+.57*tilt)+rim*spec*.145);
	float opacity=body*(.635+.232*tile.x)+film*(.27+.19*spec)+wave*.799;
	ALBEDO=OUTPUT_IS_SRGB ? pow(base,vec3(.4545)) : base;
	ALPHA=ink*end*(1.-smoothstep(1.25,2.076,abs(p.x)))*clamp(opacity,0.,.914);
}
