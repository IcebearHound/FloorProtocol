shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
// The five shadows get to the pedestrian before the bodies do. Project
// onto real wet ground (including steps and kerbs), never a floating disc.
uniform sampler2D scene_depth: hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D grain: repeat_enable, filter_linear_mipmap;
uniform vec4 bearers[5];
uniform vec3 lead;
uniform vec2 along;
uniform float age;
uniform float power;
uniform float silent;

void vertex(){
	// A distant resident or CCTV lens gets zero opacity. Cull the whole
	// quad there instead of running the depth pass at every pixel.
	vec3 delta=CAMERA_POSITION_WORLD-lead;
	POSITION=dot(delta,delta)>=576. ? vec4(2.,2.,1.,1.) : vec4(VERTEX.xy,1.,1.);
}

float stroke(vec2 p,vec2 a,vec2 b,float width){
	vec2 v=b-a;
	float t=clamp(dot(v,p-a)/dot(v,v),0.,1.);
	return length(p-a-v*t)-width;
}

float shade(vec2 p,float seed,float tooth){
	// The head and both arms of the shadow keep reaching when the
	// corresponding person has stopped raising their arms.
	float heave=sin(age*3.85+seed);
	p.y/=max(.4,1.+heave*.092-.15*silent);
	p.x+=.018*tooth+.095*sin(p.y*1.74+seed+age*2.1)*p.y;
	float robe=stroke(p,vec2(0.,0.),vec2(0.,1.53),.242+.035*heave);
	float skull=length(p-vec2(.07*heave,1.79))-.184;
	vec2 hand=vec2(abs(p.x),p.y);
	float bend=heave*sign(p.x)*.29;
	vec2 elbow=vec2(.57+bend*.46,1.78-.43*bend);
	vec2 palm=vec2(.42+.43*bend,2.29+.157*heave);
	float arm=min(stroke(hand,vec2(.16,1.39),elbow,.096),stroke(hand,elbow,palm,.062));
	float fingers=length((hand-palm-vec2(0.,.078))*vec2(.9,.51))-.094;
	fingers+=smoothstep(.08,.19,hand.y-palm.y)*(.047+.048*sin(hand.x*147.));
	return min(min(arm,fingers),min(skull,robe));
}

void fragment(){
	float z=textureLod(scene_depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 view=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 offset=mat3(INV_VIEW_MATRIX)*(view.xyz/max(view.w,.00001));
	float dist=length(offset);
	vec3 ray=offset/max(.01,dist);
	vec3 here=CAMERA_POSITION_WORLD+offset;
	float dusk=smoothstep(.71,2.1,age);
	float halo=smoothstep(5.,25.,dist);
	float local=1.-smoothstep(14.,24.,length(CAMERA_POSITION_WORLD-lead));
	float sky=z<=.000001 ? 1. : smoothstep(78.,156.,dist)*smoothstep(-.04,.26,ray.y);
	vec3 ink=vec3(.002,.004,.009);
	vec3 line=vec3(.543,.19,.076);
	vec3 dusk_color=vec3(.118,.043,.022);
	float light=smoothstep(.04,.34,ray.y);
	vec3 dye=mix(vec3(.007,.008,.011),dusk_color,halo);
	float veil=.14+.35*smoothstep(1.7,8.,dist)+.29*halo;
	if(sky>.0){
		// The sky is singed at the horizon, like an overexposed negative.
		vec2 p=ray.xz/(.14+max(.04,ray.y))*.27+age*.006;
		float m=textureLod(grain,p,1.).r;
		float streak=textureLod(grain,p*vec2(.39,2.72)-age*.05,1.).r;
		float tinder=clamp(.42+1.13*(m-.49)+.52*(streak-.5),0.,1.);
		vec3 high=mix(ink,vec3(.106,.077,.07),tinder);
		vec3 low=line*(.58+.94*tinder);
		dye=mix(dye,mix(low,high,light),sky);
		veil=mix(veil,.938,sky);
	}
	if(z>.000001 && dist<27. && here.y>-.33 && here.y<.69){
		vec2 across=vec2(-along.y,along.x);
		float shadow=0.;
		float stain=0.;
		float rim=0.;
		vec2 noise=textureLod(grain,(here.xz-lead.xz)*.25,1.).rg-.5;
		float cut=textureLod(grain,here.xz*1.43,1.).r-.5;
		for(int i=0;i<5;i++){
			vec4 mark=bearers[i];
			if(mark.w>.001 && abs(here.y-mark.y)<.28){
				vec2 dx=here.xz-mark.xz;
				vec2 q=vec2(dot(dx,across),dot(dx,along));
				// Neither the widest ripple nor the longest stretched
				// silhouette reaches outside this strip.
				if(abs(q.x)>=1.52 || q.y< -1.86 || q.y>10.86){ continue; }
				float run=smoothstep(.04,1.,mark.w);
				if(abs(q.y)<1.6){
					float water=length(q*vec2(1.07,.9)+noise*.18)+.072*cut;
					float edge=.36+.37*(1.-run);
					stain=max(stain,(1.-smoothstep(.14,edge+.24,water))*mark.w);
					float ripple=max(0.,sin(water*31.-age*9.));
					ripple*=ripple;
					rim=max(rim,(1.-smoothstep(.24,edge+.53,water))*ripple*ripple*mark.w);
				}
				q.y/=1.04+1.42*run+1.16*dusk*(1.-silent);
				if(q.y>-.51 && q.y<3.){
					float s=shade(q,float(i)*1.42,noise.r)+.051*noise.g+.061*cut;
					shadow=max(shadow,(1.-smoothstep(-.023,.053,s))*mark.w);
				}
			}
		}
		float dark=max(shadow,stain);
		dye=mix(dye,ink,dark);
		dye+=rim*(.48+cut)*vec3(.116,.181,.148);
		veil=mix(veil,.93,dark);
	}
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(vec3(0.),dye),vec3(.51)) : dye;
	ALPHA=veil*power*local;
}
