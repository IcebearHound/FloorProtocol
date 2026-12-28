shader_type spatial;
render_mode unshaded, fog_disabled;

// A little tower game on the handset glass. Keep the moving floor and
// the collision sample on the same clock, including on a paused host.
uniform vec2 courses[7];
uniform int rows = 1;
uniform vec2 moving = vec2(.5, .51);
uniform float flash = 0.;
uniform float drop = 0.;
uniform bool missed = false;
uniform float charge = 1.;

float box(vec2 p, vec2 extent) {
	vec2 d = abs(p) - extent;
	return 1. - smoothstep(-.002, .002, max(d.x, d.y));
}

float seed(float n) {
	return fract(sin(n*743.53 + .71)*539.6);
}

vec3 floor_ink(vec3 sky, vec2 p, vec2 span, float y, vec3 wall, float index) {
	vec2 d = p - vec2(span.x,y);
	float face = box(d, vec2(span.y*.5, .049));
	vec3 ink = mix(wall, wall*.53, smoothstep(-.039,.048,d.y));
	ink = mix(ink, vec3(.016,.034,.061), box(d-vec2(0.,-.038),vec2(.6,.007)));
	float cell = floor((d.x+.031)/.063);
	float lit = box(vec2(d.x-cell*.063,d.y-.008),vec2(.016,.024));
	ink = mix(ink, mix(vec3(.055,.085,.11),vec3(1.,.764,.401),step(.49,seed(cell+index*29.))),lit);
	return mix(sky,ink,face);
}

void fragment() {
	vec2 p = UV*vec2(1.,1.632);
	vec2 corner = max(abs(p-vec2(.5,.816))-vec2(.41,.726),vec2(0.));
	if (length(corner)>.09) discard;
	vec3 mint = vec3(.58,.96,.84);
	vec3 sky = mix(vec3(.008,.024,.068),vec3(.16,.35,.385),smoothstep(.03,1.48,p.y));
	vec2 grid = floor(p*vec2(11.,12.));
	float star = seed(grid.x*77.+grid.y);
	sky += mint*step(.8,star)*box(fract(p*vec2(11.,12.))-vec2(star*.55,.68),vec2(.058));
	vec2 moon = p - vec2(.223,.324);
	sky = mix(sky,vec3(1.,.88,.61),(1.-smoothstep(.071,.076,length(moon)))*smoothstep(.064,.069,length(moon-vec2(.033,-.032))));
	float lot = floor(p.x*8.);
	float roof = 1.01+seed(lot)*.31;
	if (p.y>roof) {
		sky = mix(sky,vec3(.026,.083,.119),.85);
		vec2 pane = p*vec2(24.,16.);
		sky += vec3(.41,.26,.087)*box(fract(pane)-.5,vec2(.16,.22))*step(.71,seed(floor(pane.x)+floor(pane.y)*12.));
	}
	if (p.y>1.455) sky = vec3(.013,.034,.06);
	for (int i=0; i<7; i++) {
		if (i>=rows) break;
		vec2 span=courses[i];
		float n=float(i);
		vec3 wall=mix(vec3(.18,.54,.57),vec3(.42,.84,.73),.11*n);
		if (i==rows-1) wall+=vec3(.5,.4,.17)*flash;
		sky=floor_ink(sky,p,span,1.39-n*.099,wall,n);
	}
	vec2 top=courses[rows-1];
	float line=1.32-float(rows-1)*.099;
	float guide=box(vec2(abs(p.x-top.x)-top.y*.5,p.y-line+.090),vec2(.003,.086));
	sky+=mint*guide*.64;
	sky=floor_ink(sky,p,moving,line-.216+drop,missed?vec3(.94,.21,.13):vec3(1.,.56,.19),11.);
	sky+=mint*box(p-vec2(.5,1.577),vec2(.113,.007));
	sky+=.86*mint*box(p-vec2(.805,.101),vec2(.072,.024));
	sky*=1.-.91*box(p-vec2(.805,.101),vec2(.064,.017));
	sky+=mint*box(p-vec2(.746+.059*charge,.101),vec2(.059*charge,.012));
	sky+=vec3(.27,.03,.01)*(missed ? flash : 0.);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(sky) : sky;
}
