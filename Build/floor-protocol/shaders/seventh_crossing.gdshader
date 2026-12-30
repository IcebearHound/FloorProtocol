shader_type canvas_item;
render_mode unshaded;

uniform float travel = 0.;
uniform int night = 2;
uniform bool going_home = false;

void fragment() {
	vec2 p=UV-.5;
	float side=sign(p.x);
	float fold=smoothstep(.0,.72,travel);
	float pull=fold*(.58+.04*sin(p.y*7.+2.8*travel));
	float fray=fract(72.83*fract(floor(FRAGCOORD.y*.5)*.7154));
	float curve=(.026*sin(p.y*21.+travel*4.)+.038*(fray-.5))*fold;
	float seam=abs(p.x)-pull-curve;
	float u=seam*2.;
	float v=p.y+.09*fold*side;
	float angle=atan(v,u+.001);
	float r=length(vec2(u,v));
	float silk=.64+.24*cos(u*31.+v*3.)+.104*sin(66.*u+v*7.);
	float weave=cos(FRAGCOORD.y*2.2)*cos(FRAGCOORD.x*1.41);
	float border=min(abs(u-.046),abs(u-.058));
	vec3 cloth=vec3(.38,.037,.027);
	vec3 edge=vec3(.95,.597,.22);
	if (night==3 || (night==2 && going_home)) {
		cloth=vec3(.39,.475,.47);
		edge=vec3(.076,.084,.103);
	}
	if (night==4) {
		cloth=vec3(.221,.052,.078);
		edge=vec3(.881,.393,.144);
	}
	float flower=abs(fract(8.*r+.224*sin(9.*angle))-.5);
	float stitch=1.-smoothstep(.016,.055,flower);
	float hem=1.-smoothstep(.0001,.006,border);
	vec3 ink=cloth*silk*(.9+.07*weave)+edge*silk*(.54*hem+.165*stitch);
	ink+=edge*.56*(1.-smoothstep(.0,.018,abs(seam)));
	float cover=smoothstep(-.011,.0,seam)*(1.-smoothstep(.39,.77,travel));
	COLOR=vec4(ink,cover);
}
