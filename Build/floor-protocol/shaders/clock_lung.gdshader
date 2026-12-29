shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

// The two cutouts under the counterweight breathe out of phase. Only
// the second one breaks its perforations and reaches through the dial.
uniform vec4 state;
uniform sampler2D mist : source_color, filter_linear_mipmap, repeat_enable;

float body(vec2 q,float t,float nearer) {
	q.x+=0.026*sin(t*2.0+q.y*2.0);
	q.y+=sin(t*3.2)*0.026;
	float dome=length((q-vec2(0.0,-0.167))*vec2(1.14,0.82))-0.118;
	float jaw=length((q-vec2(-0.009,-0.06))*vec2(1.56,1.02))-0.102;
	float neck=abs(q.x)-0.057;
	float shoulder=length((q-vec2(0.0,0.31))*vec2(0.86,1.))*0.98-0.224;
	float d=min(min(dome,jaw),min(max(neck,abs(q.y-.077)-.117),shoulder));
	float cut=1.0-smoothstep(-.012,.012,d);
	vec2 e=vec2(abs(q.x)-.05,(q.y+.134)*1.62);
	return cut*(1.-(1.-smoothstep(.004,.019,length(e)))*nearer);
}

void fragment() {
	float t=state.x;
	float pressure=state.y;
	float alarm=state.z;
	float released=state.w;
	vec2 p=UV*2.-1.;
	float r=length(p);
	if(r>.999) discard;
	float a=atan(p.y,p.x+.0001);
	float fibre=.019*sin(a*61.+r*5.)+.025*sin(a*32.+t*.66)+.014*cos(a*21.-t);
	float ring=r*(1.+fibre);
	float breath=.031*sin(t*3.03)+.05*sin(t*3.03+.2)*pressure;
	vec3 ink=vec3(.013,.009,.006);
	vec3 film=vec3(.068,.146,.144)*(1.-r*.55);
	float band=abs(fract(ring*7.23+.57*breath)-.5);
	film+=vec3(.087,.051,.012)*smoothstep(.27,.49,band);
	float mask=smoothstep(.56,.71,ring-breath);
	float opening=1.-smoothstep(.67,.7,ring-breath);
	vec3 wall=mix(vec3(.41,.178,.063),vec3(.95,.62,.25),.63-pressure*.41+.33*alarm);
	wall*=1.04-.42*ring+fibre*4.;
	wall=mix(wall,ink,body((p+vec2(.242,.087))*1.21+vec2(.0,0.82*released),t,0.));
	float near=pressure+alarm*.92;
	float shape=body((p-vec2(.22-.166*near,.117))/(.76+near*.84)+vec2(0.,.65*(1.-smoothstep(.16,.74,pressure))),t+1.46,1.);
	wall=mix(wall,ink,shape);
	float shadow=abs(sin(p.x*40.+.05*cos(p.y*8.)));
	wall*=.81+.19*shadow;
	vec3 col=mix(film,wall,opening);
	col+=vec3(.22,.067,.013)*mask*(1.-smoothstep(.0,.05,abs(ring-.69-breath)));
	// Curved inspection glass. The reflected bench lamp and the bright
	// lip turn across it when the player looks up from the handwheel.
	vec2 lens=p+vec2(.18*VIEW.x,-.13*VIEW.y);
	float frost=texture(mist,UV*.73+vec2(.14,.22)).g;
	if (OUTPUT_IS_SRGB) { frost*=frost; }
	float edge=smoothstep(.46,.99,r);
	col*=1.-edge*.42;
	col+=vec3(.057,.075,.068)*smoothstep(.019,.184,frost)*(.18+.82*edge);
	float shine=abs(length(lens+vec2(.068,.0))-.828);
	float arc=(1.-smoothstep(.013,.049,shine))*(1.-smoothstep(-.44,.03,lens.y));
	float hit=max(0.,1.-length((lens+vec2(.31,.51))*vec2(2.9,11.)));
	col+=vec3(.35,.345,.257)*(.31*arc+hit*hit);
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(col,vec3(.0))):col;
}
