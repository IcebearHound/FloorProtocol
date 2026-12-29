shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

// The two cutouts under the counterweight breathe out of phase. Only
// the second one breaks its perforations and reaches through the dial.
uniform vec4 state;

float grain(vec2 p) {
	vec3 v=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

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
	vec3 film=vec3(.078,.146,.143)*(1.-r*.6);
	float band=abs(fract(ring*7.23-t*.135)-.5);
	film+=vec3(.081,.026,.012)*smoothstep(.27,.49,band);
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
	col+=grain(floor(UV*vec2(237.,221.)))*.045;
	col+=vec3(.18,.21,.17)*max(0.,1.-length((p+vec2(.31,.52))*vec2(3.,9.)));
	ALBEDO=col;
}
