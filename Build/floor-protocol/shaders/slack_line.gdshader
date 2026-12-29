shader_type spatial;
render_mode cull_disabled;

uniform vec3 toward;
uniform vec4 draw; // time, sag, tension, release
varying float u;
varying float wrap;

void vertex() {
	u=VERTEX.y+.5;
	float pulse=sin(u*3.14159265);
	float drift=draw.x*4.5;
	vec3 spine=mix(vec3(0.),toward,u);
	spine.y-=pulse*draw.y;
	spine.x+=pulse*.038*sin(u*13.+drift);
	spine.z+=pulse*.041*cos(u*15.-drift);
	vec3 ray=normalize(toward+vec3(.0,-draw.y*3.14159*cos(u*3.14159),.0));
	vec3 x=normalize(cross(ray,abs(ray.y)>.89?vec3(1.,0.,0.):vec3(0.,1.,0.)));
	vec3 z=normalize(cross(ray,x));
	vec3 width=x*VERTEX.x+z*VERTEX.z;
	float knot=.68*pow(abs(cos(41.*u+drift)),12.);
	float size=(1.+knot+.39*draw.z)*(1.-smoothstep(.0,1.,draw.w));
	VERTEX=spine+width*size;
	NORMAL=normalize(width);
	wrap=UV.x;
}

void fragment() {
	float turns=29.*u;
	float knots=smoothstep(.914,.952,cos(6.283*(turns-wrap*2.)));
	float ribbon=step(.9,fract(turns*.198));
	float spark=pow(max(0.,sin(u*18.-draw.x*8.7)),12.);
	vec3 stain=mix(vec3(.317,.012,.004),vec3(.91,.092,.032),knots);
	stain=mix(stain,vec3(.841,.463,.222),ribbon);
	ALBEDO=stain;
	ROUGHNESS=.31;
	EMISSION=stain*(.38+.42*spark);
}
