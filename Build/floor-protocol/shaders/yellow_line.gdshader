shader_type spatial;
render_mode specular_schlick_ggx;

// Metres from the centre of the duty counter. Keep the stone and
// inlaid strip in one plane; no decals fighting the tiles at distance.
varying vec2 metres;
uniform float onward = 0.0;
uniform float wet = 0.0;
uniform float trail = 0.0;
uniform float caller = 0.0;
uniform float pulse = 0.0;
uniform float turn = 30.189;

void vertex() {
	metres = VERTEX.xz + vec2(17.0, -0.92);
}
float rand_at(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float band(float dist, float width, float aa) {
	return 1.0 - smoothstep(width-aa,width+aa,abs(dist));
}
float sole(vec2 p, float aa) {
	float toe = length((p-vec2(.0,.061))*vec2(1.5,1.0));
	float heel = length((p+vec2(.0,.087))*vec2(1.22,1.0));
	float lug = abs(fract((p.y-.63*abs(p.x))*47.)-.5);
	float tread = mix(.46,1.,smoothstep(.13,.24,lug));
	return (1.-smoothstep(-aa,aa,min(toe-.086,heel-.056)))*tread;
}
void fragment() {
	vec2 p = metres;
	float aa = clamp(length(fwidth(p))*.45,.001,.06);
	vec2 tile = p*1.6;
	vec2 grout = abs(fract(tile)-.5);
	float seam = smoothstep(.493-aa,.499+aa,max(grout.x,grout.y));
	float block = rand_at(floor(tile));
	float dust = (rand_at(floor(p*196.))-.5) * (1.-smoothstep(.002,.012,aa));
	float grit = rand_at(floor(p*48.));
	float fleck = (step(.94,grit)-step(grit,.09))*(1.-smoothstep(.009,.03,aa));
	float clean = .79+.27*block+.43*dust+.19*fleck-.48*seam;
	vec3 stone = vec3(.134,.157,.157)*clean;
	// Counter rubber, ribbed nosing, and a soft footprint beneath each post.
	vec2 edge = abs(p-vec2(0.,.08));
	float mat = 1.-smoothstep(-aa,aa,max(edge.x-2.19,edge.y-1.20));
	float ribs = .19*sin(212.*p.y)*(1.-smoothstep(.005,.022,aa));
	stone = mix(stone,vec3(.043,.079,.074)*(clean+ribs),mat);
	vec2 base = abs(p-vec2(0.,-.35))-vec2(1.20,0.);
	vec2 skirt = max(abs(base)-vec2(.64,.29),vec2(0.));
	stone *= 1.-.84*exp(-dot(skirt,skirt)*44.);
	vec2 feet = vec2(abs(p.x)-.39,p.y+.51)*vec2(3.6,3.18);
	vec2 shoes = vec2(abs(feet.x)-.385,feet.y)*vec2(2.85,1.93);
	stone *= (1.-.65*exp(-dot(feet,feet)))*(1.-.91*exp(-dot(shoes,shoes)));
	vec2 visitor = (p-vec2(-2.31,-1.12))*vec2(3.5,4.7);
	stone *= 1.-.89*exp(-dot(visitor,visitor))*caller;
	vec2 pillar = max(abs(p-vec2(27.865,-3.31))-vec2(.48,.45),vec2(0.));
	stone *= 1.-.77*exp(-dot(pillar,pillar)*5.);
	vec2 post = (abs(p-vec2(0.,2.21))-vec2(2.12,0.));
	stone *= 1.-.84*exp(-dot(post,post)*23.);
	float stop = band(p.y-2.21,.084,aa)*band(p.x,2.24,aa);
	float hash_mark = band(p.y-2.04,.048,aa)*band(p.x,2.24,aa)*band(fract(6.*(p.x+p.y))-.5,.27,aa*5.);
	// The raised strip leaves the desk, then turns towards the left leaf.
	float dx = p.x-turn;
	float dy = p.y+.52;
	bool bend = dx > dy;
	float across = bend ? dx : dy;
	float along = bend ? turn-dy : p.x;
	float guide = band(across,.157,aa)*smoothstep(2.42,2.49,along);
	float rim = band(abs(across)-.222,.014,aa)*smoothstep(2.42,2.49,along);
	float arrow = band(fract(along*.74+abs(across)*.64)-.5,.038,aa)*guide;
	float strip = max(max(stop,hash_mark),max(guide,rim));
	vec3 brass = vec3(.81,.435,.077)*(.92+.1*grit);
	float distal = 1.-.9*smoothstep(31.9,41.,p.x);
	vec3 col = mix(stone*distal,brass,clamp(strip*clean,0.,1.));
	col *= 1.-.61*arrow;
	// The caller leaves a pair on the staff side. Only an invitation
	// continues the same wet tread along the path to the train.
	vec2 pair = p-vec2(-1.16,1.48);
	float marks = wet*max(sole(pair-vec2(.116,.035),aa),sole(pair+vec2(.116,.035),aa));
	float step_id = floor(along/.63);
	vec2 path = vec2(across+.43+.106*mod(step_id,2.),mod(along,.63)-.31);
	marks = max(marks,sole(path,aa)*trail*step(2.72,along)*step(along,turn+3.97));
	col *= 1.-.84*marks;
	ALBEDO = col;
	ROUGHNESS = mix(.74+.14*dust-.26*strip,.13,marks);
	float chase = 1.-smoothstep(.0,1.85,abs(mod(along-pulse+3.6,7.2)-3.6));
	EMISSION = col*(.048+strip*.055)+vec3(.92,.48,.12)*onward*(arrow+rim)*(.17+.86*chase);
}
