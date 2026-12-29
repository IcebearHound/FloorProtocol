shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/salt_skin.gdshaderinc"
#include "res://shaders/thermal_print.gdshaderinc"

// Curl, splay, extended index and tremor time. Downward hands share the
// very same skin as the ones reaching upwards from a carton or a pane.
uniform vec4 flex=vec4(0.,1.,0.,0.);
uniform vec4 stain : source_color = vec4(1.);
uniform float ambient=.08;
uniform float cuff=-.31;
uniform bool downward=false;
uniform bool printed=false;
uniform float printing=0.;
varying vec3 rest;
varying float nail;

mat2 swing(float a) {
	float c=cos(a),s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	rest=VERTEX;
	nail=step(11.,UV2.y*32.);
	float joint_id=(UV2.x-.5)*16.;
	float digit=round(joint_id);
	vec2 pivot=(UV-vec2(.5))*.512;
	if (digit>.5) {
		float h=VERTEX.y-pivot.y;
		// The saddle between thumb and index shares skin with the palm.
		// Its falloff is painted in the fractional part of the binding.
		float near_web=clamp(1.+4.*(joint_id-digit),0.,1.);
		float point=digit==2. ? flex.z : 0.;
		float tremor=.043*sin(3.7*flex.w+digit*2.41)+.018*sin(11.*flex.w+digit*4.38);
		float hold=clamp(flex.x+tremor,-.19,1.05)*near_web*(1.-point);
		if (digit==1.) {
			mat2 cross_palm=swing(1.16*hold);
			VERTEX.xz=cross_palm*(VERTEX.xz-vec2(pivot.x,-.008))+vec2(pivot.x,-.008);
			NORMAL.xz=cross_palm*NORMAL.xz;
			mat2 end=swing(-.55*hold*smoothstep(.031,.054,h));
			VERTEX.yz=end*(VERTEX.yz-vec2(.082,-.016))+vec2(.082,-.016);
			NORMAL.yz=end*NORMAL.yz;
		} else {
			float length_mm=digit==2. ? .085 : digit==3. ? .098 : digit==4. ? .09 : .071;
			float base=digit==5. ? -.008 : .003;
			float t=h/length_mm;
			vec2 joint=vec2(pivot.y,base);
			vec2 middle=joint+vec2(length_mm*.42,.002);
			vec2 end=joint+vec2(length_mm*.712,-.001);
			mat2 bend=swing(-.71*hold*smoothstep(.63,.78,t));
			mat2 fold=swing(-1.27*hold*smoothstep(.338,.501,t));
			mat2 close_hand=swing(-1.13*hold);
			VERTEX.yz=bend*(VERTEX.yz-end)+end;
			VERTEX.yz=fold*(VERTEX.yz-middle)+middle;
			VERTEX.yz=close_hand*(VERTEX.yz-joint)+joint;
			NORMAL.yz=close_hand*fold*bend*NORMAL.yz;
		}
		float angle=(digit-3.5)*.16*(mix(flex.y,.41,point)-.68);
		mat2 fan=swing(-angle*near_web);
		VERTEX.xy=fan*(VERTEX.xy-pivot)+pivot;
		NORMAL.xy=fan*NORMAL.xy;
	}
	if (downward) {
		VERTEX.xy=-VERTEX.xy;
		NORMAL.xy=-NORMAL.xy;
	}
}

void fragment() {
	if (rest.y<cuff) { discard; }
	vec3 p=rest*1000.;
	float size=max(length(dFdx(p)),length(dFdy(p)));
	float detail=1.-smoothstep(.53,1.8,size);
	float pores=salt_cloud(p*1.44)*detail;
	float wear=salt_cloud(p*.144);
	vec2 relief=vec2(dFdx(pores),dFdy(pores));
	vec3 flesh=salt_tone(COLOR.rgb*stain.rgb,p,wear,pores,detail);
	if (printed) {
		thermal(vec3(-rest.xy,rest.z),1.,printing,ALBEDO,EMISSION,ROUGHNESS,SPECULAR);
	} else {
		ALBEDO=flesh;
		ROUGHNESS=.627+.168*pores+.134*wear-.268*nail;
		SPECULAR=.289+.133*nail;
		EMISSION=flesh*ambient;
	}
	NORMAL=normalize(NORMAL+vec3(relief*(.14-.07*nail),0.));
}
