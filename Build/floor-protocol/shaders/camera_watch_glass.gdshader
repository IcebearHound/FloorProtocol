shader_type canvas_item;
render_mode unshaded;
// Only the local live glass uses this pass. The unaltered camera is still
// what is recorded, sampled, and shown on the DVR timeline.
uniform sampler2D print_map : filter_linear, repeat_disable;
uniform sampler2D raincoat : filter_linear, repeat_disable;
uniform int act;
uniform float elapsed;
uniform float progress;
uniform bool reverse;
uniform bool uphill;
uniform int approach_side = -1;
uniform bool street;
uniform bool mirrored;
uniform bool shutter;
uniform bool shock;
uniform bool held;

float grain(vec2 p){
	return fract(52.982 * fract(dot(p,vec2(.06711,.0058371))));
}

float edge(vec2 st){
	return smoothstep(0.,.055,min(min(st.x,st.y),min(1.-st.x,1.-st.y)));
}

void fragment(){
	vec2 st=UV;
	float scan=floor(UV.y*264.);
	float grit=grain(vec2(floor(st.x*480.),scan)+floor(elapsed*12.));
	float band=grain(vec2(floor(st.y*31.),floor(elapsed*9.)));
	float strike=shock ? exp(-elapsed*1.7) : .0;
	float jolt=(band-.5)*(.018*step(.966,band)+strike*.14);
	st.x=clamp(st.x+jolt,.001,.999);
	vec2 point=st;
	if (mirrored) point.x=1.-point.x;
	// Beads with a narrow, bright head and long translucent tail. Direction
	// survives a low frame rate and remains visible over both sky and walls.
	vec2 bead=st;
	if (act==1 ? reverse : uphill) bead.y=1.-bead.y;
	float column=floor(st.x*19.);
	float seed=grain(vec2(column,5.71));
	bead.x=fract(st.x*19.)-.5+.23*sin(column*55.);
	bead.y=fract(bead.y*1.85-elapsed*(.32+.54*seed)+seed*7.)-.4;
	bead.x+=.036*sin(st.y*29.+seed*9.);
	float r=length(bead*vec2(1.,4.6))*(1.37-.65*seed);
	float shine=1.-smoothstep(.034,.083,r);
	float trail=(1.-smoothstep(.004,.047,abs(bead.x)))*smoothstep(-.19-seed*.14,0.,bead.y)*step(bead.y,.003);
	float rain=act==1 && !shock ? 1. : (act==2 && uphill && !shutter ? .36 : .08);
	point.xy+=bead*shine*.22*rain;
	vec3 raw=texture(TEXTURE,clamp(point,vec2(.001),vec2(.999))).rgb;
	float light=dot(raw,vec3(.299,.587,.114));
	vec3 color=mix(raw,vec3(.77,1.,.94)*(light*1.16+.053),.42);
	color*=1.-.39*smoothstep(.25,.78,length(st-.5));
	color*=1.-.065*mod(scan,2.);
	color+=(grit-.5)*.065;
	color=mix(color,vec3(.01,.025,.04),rain*.73*(1.-smoothstep(.076,.108,r)));
	color=mix(color,vec3(.86,1.,.99),rain*(.56*trail+.85*shine)*(.69+.31*seed));
	if (act==2 && street && !shutter && !shock) {
		// The umbrella appears from the near edge and advances in three cuts.
		float step_in=floor(progress*3.)*.098;
		vec2 q=floor(vec2(reverse ? 1.-st.x : st.x,st.y)*vec2(384.,216.))/vec2(384.,216.);
		vec2 body=(q-vec2(.185+step_in*.59,.52+sin(elapsed*1.8)*.008))/vec2(.284+step_in,.76+step_in*2.7)+.5;
		vec4 paint=texture(raincoat,body);
		float mask=edge(body)*smoothstep(.0,.31,elapsed)*paint.a;
		float red=max(paint.r-paint.g,0.);
		vec3 figure=paint.rgb*vec3(1.45,1.05,.95)+vec3(.23,.015,.009)*smoothstep(.03,.2,red);
		figure*=.90-.09*mod(scan,2.);
		figure+=(grit-.5)*.071;
		color=mix(color,figure,mask*.91);
	}
	if (shock || act==3 || (act==2 && !street && !shutter) || (act==1 && progress>.52)) {
		float center=act==3 || shock ? .5 : reverse ? .772 : .228;
		// The same print that was called out on this pane crosses the
		// contact as the siren starts. Always reach it before the first beat.
		if (act==3 && !shock && approach_side>=0) {
			center=mix(approach_side==0 ? .228 : .772,.5,smoothstep(.2,2.,elapsed));
		}
		float span=shock ? 1.85+strike*.75 : act==3 ? .53+.8*progress : .83+progress*.57;
		vec2 hand=(st-vec2(center,.48+sin(elapsed*1.8)*.012))/vec2(span*.375,span)+.5;
		if (act==3 ? approach_side==1 : reverse) hand.x=1.-hand.x;
		float mark=texture(print_map,hand).r*edge(hand);
		float fog=shock ? .98 : act==1 ? .22*smoothstep(.52,.74,progress) : smoothstep(0.,.32,elapsed);
		color*=1.-.33*fog;
		vec3 imprint=shock ? vec3(1.,.28,.18) : vec3(.80,1.,.94);
		color=mix(color,imprint,fog*smoothstep(.04,.59,mark));
	}
	if (shutter && !shock) {
		float gate=smoothstep(.3,.49,abs(st.x-.5));
		color=mix(color,vec3(.018,.044,.047)+.031*sin(st.y*120.),gate*.7);
	}
	if (held && !shock) color=mix(color,vec3(.012,.158,.144),.24);
	if (shock) color+=vec3(.33,.04,.0)*strike;
	COLOR=vec4(color,1.);
}
