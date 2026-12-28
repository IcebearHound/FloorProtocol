shader_type spatial;
render_mode unshaded, cull_back;
// A convex, partially flooded lens. The raw multi-mesh channels carry
// horizontal/vertical gaze, eyelid aperture and pressure, all local to a pane.
uniform float clock;
varying vec4 nerve;

void vertex() {
	nerve = INSTANCE_CUSTOM;
	float radius = min(1.0,length(VERTEX.xy));
	VERTEX.z += (1.-radius*radius) * (.121 + .29*nerve.a);
}

float salt(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.0973,.1157));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
void fragment() {
	vec2 p=2.*UV-1.;
	float r=length(p);
	if (r>.994) discard;
	vec2 look=(nerve.rg-.5)*vec2(.78,-.55);
	vec2 eye=p-look;
	float d=length(eye);
	float arc=atan(eye.y,eye.x);
	float brush=sin(arc*62.+sin(arc*23.+d*26.)+sin(arc*91.)*.22);
	float tissue=salt(floor(p*145.+.5));
	float wave=sin(arc*17.+sin(d*24.0)*.7+sin(d*49.-clock*1.3)*.2);
	float vein=smoothstep(.965,1.,wave)*smoothstep(.51,.93,d)*(.4+.6*brush);
	float aperture=nerve.b*sqrt(max(0.,1.-p.x*p.x));
	float lid=abs(p.y+.032*sin(7.*p.x+1.8))-.88*aperture;
	vec3 white=mix(vec3(.37,.40,.317),vec3(.14,.031,.021),smoothstep(.58,1.05,r));
	white*=.89+.11*tissue-.37*vein;
	white*=.64+.36*smoothstep(-.53,.07,p.y);
	vec3 iris=mix(vec3(.124,.087,.041),vec3(.063,.096,.078),smoothstep(.26,.54,d));
	iris*=.9+.54*brush+.27*sin(arc*155.+d*14.)+.11*tissue;
	vec3 col=mix(vec3(.003,.004,.005),iris,smoothstep(.19,.245,d-.056*nerve.a));
	col*=1.-.88*smoothstep(.402,.52,d);
	col=mix(col,white,smoothstep(.50,.543,d+.009*brush));
	col*=.45+.55*smoothstep(.0,.21,-lid);
	vec3 shut=mix(vec3(.014,.018,.018),vec3(.089,.045,.025),exp(-abs(lid)*16.));
	shut*=.66+.38*tissue+.13*sin(lid*89.);
	col=mix(col,shut,smoothstep(-.022,.009,lid));
	float spec=length((p-look*.5-vec2(-.17,-.159))*vec2(.77,1.23));
	col+=vec3(.74,.91,.96)*(1.-smoothstep(.035,.058,spec))*(1.-smoothstep(-.068,-.02,lid));
	vec2 strip=p*vec2(1.,1.0);
	strip.y+=.49-.29*p.x*p.x+.16*p.x;
	float tube=(1.-smoothstep(.017,.044,abs(strip.y)))*(1.-smoothstep(.25,.48,abs(strip.x+.16)));
	col+=vec3(.29,.36,.37)*tube*(.69+.3*sin(p.x*71.));
	col+=vec3(.115,.14,.154)*(1.-smoothstep(.0,.04,abs(r-.91)));
	col*=1.-.68*smoothstep(.69,1.,r);
	ALBEDO=col;
}
