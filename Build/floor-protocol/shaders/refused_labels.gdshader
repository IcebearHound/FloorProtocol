shader_type spatial;
render_mode cull_disabled;
uniform vec3 unpack;
varying vec3 pt;
varying vec3 sheet;

void vertex(){
	pt=VERTEX;
	sheet=COLOR.rgb;
	float t=unpack.x;
	float pull=unpack.y;
	float gasp=unpack.z;
	vec2 q=UV;
	float a=q.y*(.12+.08*sin(t*3.9+COLOR.r*37.))*(1.-pull*.55);
	VERTEX.x+=a*sin(VERTEX.z*9.+VERTEX.x*7.+t*.81)*.47;
	VERTEX.z+=a*cos(VERTEX.x*8.+t*2.7);
	VERTEX.y+=.06*gasp*abs(a)*sin(t*18.);
}

void fragment(){
	vec2 q=UV;
	float edge=min(1.-q.x,q.x);
	float line=min(abs(q.y-.1),abs(q.y-.84));
	float seam=min(abs(edge-.113),line);
	if (edge<.065 && (fract(q.y*14.)<.49)) discard;
	float band=1.-smoothstep(.01,.014,seam);
	float streak=sin(184.*q.y+sheet.g*24.)*sin(72.*q.y);
	vec3 ink=mix(vec3(.65,.116,.028),vec3(.074,.042,.018),step(.81,sheet.r));
	vec3 paper=mix(vec3(.27,.12,.04),vec3(.85,.714,.45),sheet.b)*(.92+.06*streak);
	vec2 cell=fract(vec2(q.x*36.,q.y*17.));
	float hair=step(.44,cell.x)*step(.16,q.y)*step(q.y,.32)*step(.18,edge);
	float paragraphs=step(.18,edge)*step(.46,q.y)*step(q.y,.78)*step(.77,cell.y);
	paper=mix(paper,ink,max(max(band,hair),paragraphs*.72));
	ALBEDO=OUTPUT_IS_SRGB?pow(paper,vec3(.59)):paper;
	ROUGHNESS=.68;
	SPECULAR=.29;
}
