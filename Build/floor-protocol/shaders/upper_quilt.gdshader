shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D cotton : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weft : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 fabric : source_color;
uniform vec4 slumber; // shared clock, depth, head count, seconds under this bed
uniform vec2 span;
uniform vec2 stitch_0;
uniform vec2 stitch_1;
uniform vec2 stitch_2;
varying vec2 loom;
varying vec3 strain; // weight, pleat, binding
varying vec2 damp;

// Pack height and both partials together: no offset samples of an entire
// sleeper, no extra passes and no simulated cloth on the host. A smooth
// upper envelope lets overlapping limbs carry the same piece of cotton.
vec3 pad(vec2 p, vec2 radii, float height) {
	vec2 q=p/radii;
	float r=min(dot(q,q),1.);
	float w=height*(1.-r);
	return vec3(w*(1.-r*r),-2.*w*(1.+3.*r)*q/radii);
}

vec3 bone(vec2 p, vec2 a, vec2 b, float width, float height) {
	vec2 segment=b-a;
	float u=clamp(dot(p-a,segment)/dot(segment,segment),0.,1.);
	return pad(p-a-u*segment,vec2(width),height);
}

vec3 bridge(vec3 a, vec3 b, float softness) {
	float k=clamp(.5+.5*(b.x-a.x)/softness,0.,1.);
	return mix(a,b,k)+vec3(softness*k*(1.-k),0.,0.);
}

vec3 sleeper(vec2 p, float t, float side, float narrow) {
	p.y*=side*narrow;
	float breathe=sin(t*2.47+.31*sin(t*.69));
	float twist=sin(t*1.21);
	float raise=smoothstep(.16,.83,sin(t*.91+.47*twist));
	vec2 patella=vec2(.472-.16*raise,.109+.02*twist);
	vec2 ankle=vec2(.771-.211*raise,.125);
	// The cheek sinks into the bolster. A shoulder rises before the ribcage.
	vec3 head=pad(p+vec2(.716,.028-.046*twist),vec2(.252,.231),.205+.015*twist);
	vec3 back=pad(p+vec2(.319,.015),vec2(.458,.342),.222+.029*breathe);
	vec3 shoulder=pad(p+vec2(.467,.038),vec2(.257,.363),.197+.024*sin(t*2.47+.64));
	vec3 chest=bridge(bridge(head,shoulder,.128),back,.154);
	vec3 elbow=bone(p,vec2(-.347,.217),vec2(-.098,.153+.044*twist),.156,.132);
	chest=bridge(chest,elbow,.085);
	vec3 hip=pad(p-vec2(.041,-.013),vec2(.351,.316),.163);
	vec3 thigh=bone(p,vec2(.114,.058),patella,.192,.119+raise*.069);
	vec3 calf=bone(p,patella,ankle,.151,.104);
	vec3 knee=pad(p-patella,vec2(.247,.18),.16+raise*.197);
	vec3 sole=pad(p-ankle,vec2(.138,.119),.137+.031*twist);
	vec3 leg=bridge(bridge(thigh,calf,.122),bridge(knee,sole,.068),.105);
	vec3 shin=bone(p,vec2(.163,-.089),vec2(.701,-.109),.148,.114);
	vec3 heel=pad(p-vec2(.793,-.114),vec2(.144,.135),.155);
	leg=bridge(leg,bridge(shin,heel,.084),.101);
	vec3 mass=bridge(bridge(chest,hip,.168),leg,.138);
	mass.z*=side*narrow;
	return mass;
}

// Value and gradient of a smooth clamp at the hem.
vec3 tucked(vec2 p) {
	vec2 edge=(1.-abs(p))*span;
	float e=min(edge.x,edge.y);
	vec2 axis=edge.x<edge.y?vec2(1.,0.):vec2(0.,1.);
	float k=clamp(e/.133,0.,1.);
	return vec3(k*k*(3.-2.*k),-axis*sign(p)*span*(6.*k*(1.-k)/.133));
}

vec2 wick(vec2 p, vec2 pin, float offset) {
	vec2 d=(p-pin)*span;
	float r=length(d);
	// The long drops in oil_leak travel on this same .70 Hz clock. A
	// darker capillary front spreads out after each impact and dries back.
	float after=fract(.7*slumber.w+offset+.082);
	float expansion=smoothstep(0.,.63,after);
	float strength=(1.-smoothstep(.39,1.,after))*smoothstep(.0,.07,after);
	float bloom=1.-smoothstep(.025,.123+expansion*.056,r);
	float pulse=1.-smoothstep(.0,.025,abs(r-.114*expansion));
	return vec2(bloom*(.47+.53*strength),pulse*strength);
}

void vertex() {
	vec2 p=VERTEX.xy;
	float t=slumber.x;
	float lift=slumber.y;
	float count=slumber.z;
	vec3 mass=vec3(0.);
	if (lift>.001) {
		if (count<1.5) {
			mass=sleeper(p-vec2(0.,.104*sin(t*.77)),t,1.,.91);
		} else if (count<2.5) {
			mass=sleeper(p+vec2(.025,.299),t,1.,1.03);
			mass=bridge(mass,sleeper(p-vec2(.031,.286),t+2.12,-1.,1.07),.094);
		} else {
			mass=sleeper(p+vec2(.032,.521),t,-1.,1.27);
			mass=bridge(mass,sleeper(p-vec2(.047,.505),t+1.47,1.,1.33),.083);
			mass=bridge(mass,sleeper(p,t+3.17,-1.,1.19),.102);
		}
	}
	// Oblique tension lines turn with the silhouette. Short cross folds
	// remain attached to the print, including when the torch flattens it.
	float warp=3.3*p.y+1.24*p.x;
	float a=19.*p.x+3.9*sin(warp)+6.*mass.x*lift;
	vec2 da=vec2(19.,0.)+3.9*cos(warp)*vec2(1.24,3.3)+6.*lift*mass.yz;
	float b=33.*p.y-12.*p.x+1.26*sin(a);
	float c=46.*p.x+13.*p.y+1.81*sin(8.*p.y);
	float folds=.011*sin(a)+.0065*sin(b)+.0039*cos(c);
	vec2 slope=.011*cos(a)*da+.0065*cos(b)*(vec2(-12.,33.)+1.26*cos(a)*da)
		-.0039*sin(c)*vec2(46.,13.+14.48*cos(8.*p.y));
	vec3 tuck=tucked(p);
	float loft=.096+lift*mass.x+folds;
	slope=tuck.x*(slope+lift*mass.yz)+loft*tuck.yz;
	slope/=span;
	VERTEX=vec3(p*span,tuck.x*loft-.049);
	NORMAL=normalize(vec3(-slope,1.));
	TANGENT=normalize(vec3(1.,0.,slope.x));
	BINORMAL=normalize(cross(TANGENT,NORMAL));
	loom=p;
	strain=vec3(mass.x*lift,folds,tuck.x);
	damp=max(wick(p,stitch_0,0.),max(wick(p,stitch_1,.29),wick(p,stitch_2,.58)));
}

void fragment() {
	vec2 meters=loom*span;
	vec2 weave_uv=vec2(meters.x,-meters.y);
	vec3 dye=texture(cotton,vec2(.554,.56)+weave_uv*.475).rgb;
	vec3 fibre=texture(weft,weave_uv*2.08).rgb;
	vec2 edge=span-abs(meters);
	float e=min(edge.x,edge.y);
	float width=clamp(fwidth(e),.00055,.028);
	float inner=e-.084;
	float facing=1.-smoothstep(-width,width,inner);
	float piping=1.-smoothstep(.0014,.0027+width,abs(abs(inner)-.006));
	piping*=min(1.,.004/width);
	float wet=clamp(damp.x*(.85+fibre.x*.3),0.,1.);
	vec3 tint=mix(dye,dye*fabric,.115+.62*facing);
	tint=mix(tint,fabric*.52,piping*.78);
	tint*=.78+.21*strain.z+strain.y*3.4;
	tint*=mix(vec3(1.),vec3(.46,.62,.65),wet);
	ALBEDO=tint;
	NORMAL_MAP=fibre;
	NORMAL_MAP_DEPTH=.235-.116*wet;
	ROUGHNESS=.918-.49*wet-.142*damp.y;
	SPECULAR=.19+.31*wet;
	// Just enough sky return for the breathing contour with the torch off.
	float rim=1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.);
	EMISSION=tint*(.075+.12*strain.x+.097*rim*rim)+vec3(.039,.052,.055)*damp.y;
}
