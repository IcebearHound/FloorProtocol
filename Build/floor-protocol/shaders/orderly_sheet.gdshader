shader_type spatial;
render_mode cull_disabled, shadows_disabled;

// A continuous cloth, from the crown to a rectangular drop at the rails.
// All measurements are in the original (unscaled) B01 stretcher frame.
uniform sampler2D weave : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float seconds;
uniform float lift;
uniform float facing;
uniform float parted;
uniform float chill;
uniform float shut;
uniform float soaked;
varying vec2 face_uv;
varying vec2 linen_uv;
varying vec4 hollow;
varying float wet;

float mark(vec2 p,vec2 span) {
	vec2 n=p/span;
	return exp(-dot(n,n));
}

void vertex() {
	float t=seconds;
	float a=(UV.x-.5)*6.28318531;
	float h=UV.y;
	float turn=1.-smoothstep(.26,.89,h);
	float crest=sin(min(1.,h/.142)*1.5708);
	float breath=sin(t*2.71+.72*sin(t*1.6));
	float draw=lift;
	float stretch=sin(a*5.-h*3.5+breath*.29)*.5+sin(a*9.+h*5.8);
	float crease=.011*stretch+.0041*sin(a*21.+h*4.-breath*.57);
	float neck=smoothstep(.18,.274,h);
	float shoulder=smoothstep(.286,.431,h);
	float slump=smoothstep(.417,.817,h);
	float jolt=lift*parted;
	// The linen takes a brow, then the sockets and bridge. The mouth
	// pulling the warp inward has no model or occupant underneath it.
	vec2 mask=vec2(a+.137*(h-.19),h-.159);
	vec2 eye=vec2((abs(mask.x)-.481),mask.y+.012+.006*mask.x);
	float socket=mark(eye,vec2(.274,.036));
	float globe=mark(eye,vec2(.104,.0064*(1.-.84*shut)));
	float nose=mark(mask-vec2(0.,.027),vec2(.137,.039));
	float brow=mark(eye+vec2(0.,.023),vec2(.32,.022));
	vec2 lips=mask-vec2(.026,.067+.003*jolt+.018*cos(4.*mask.x));
	float mouth=length(lips/vec2(.53-.18*jolt,.012+.046*jolt));
	float maw=1.-smoothstep(.64,1.12,mouth);
	float lip=exp(-pow(abs(mouth-1.11)*3.4,2.));
	float relief=.038*nose+.022*brow-.042*socket+.017*globe-(.015+.059*jolt)*maw+.012*lip;
	float hand=0.;
	// Five spread impressions on each side, different heights.
	vec2 palm=vec2(abs(a)-.82,h-.471-.042*sign(a)-.016*breath);
	hand+=.051*mark(palm,vec2(.296,.078));
	for(int i=0;i<5;i++) {
		float n=float(i)-2.;
		vec2 finger=palm-vec2(.145*n*(1.-palm.y*2.86),-.072+n*n*.014);
		hand+=.043*mark(finger,vec2(.059,.079-.002*n*n));
	}
	vec2 arch=vec2(.143,.176)-neck*vec2(.052,.057)+shoulder*vec2(.207,.093)+slump*vec2(.195,.243);
	float fold=(.13+.87*smoothstep(.18,.46,h))*(1.-smoothstep(.82,1.,h));
	vec2 local=vec2(sin(a),cos(a))*(arch+vec2(1.63*crease*fold+relief+hand));
	float c=cos(facing*turn);
	float s=sin(facing*turn);
	vec2 contour=mat2(vec2(c,-s),vec2(s,c))*local*crest;
	vec2 offset=vec2(.031*sin(t*1.41),-.293+.026*breath);
	vec2 tilt=vec2(cos(facing),-sin(facing))*(.071*breath-.046)*turn;
	vec2 lurch=vec2(sin(facing),cos(facing))*(.062+.159*jolt);
	vec2 raised=contour+offset*(1.-slump)+lurch*turn+tilt;
	float ledge=smoothstep(.932,1.,h);
	float fall=smoothstep(.774,.939,h);
	// Preserve the gurney corners and all four rails while the crown turns.
	vec2 seam=vec2(sin(a),cos(a));
	vec2 v=abs(seam);
	float square=pow(pow(v.x,10.)+pow(v.y,10.),-.1);
	vec2 edge=seam*square*vec2(.609,1.457);
	vec2 laid=edge*min(1.,h/.937)+vec2(0.,-.33)*(1.-h)*(1.-h);
	vec2 xz=mix(laid,mix(raised,edge,fall),draw);
	float rim=.955+.018*cos(a*5.+h*15.)-.214*ledge;
	float pillow=.041*exp(-pow(abs(xz.y+1.15)*3.6,2.))*(1.-ledge);
	float base=rim+pillow+crease*(.2+.79*smoothstep(.45,.89,h));
	float tall=1.104+.161*cos(min(1.,h/.14)*1.5708);
	tall-=1.63*max(.0,min(h,.304)-.14);
	tall-=.839*smoothstep(.257,.903,h);
	tall+=.024*breath*(1.-slump)-.067*parted*turn;
	tall+=.027*stretch*shoulder*(1.-slump)-.099*shoulder*abs(sin(a))*(1.-slump);
	tall+=local.x*(.35*breath-.23)*(1.-smoothstep(.18,.36,h));
	VERTEX=vec3(xz.x,mix(base,.949+tall,draw*(1.-fall)),xz.y);
	face_uv=mask;
	linen_uv=vec2(UV.x*3.,h*2.8);
	hollow=vec4(socket,globe,maw,lip)*draw;
	float tear=exp(-abs(eye.x+.03*sin(68.*h))*11.)*smoothstep(.126,.18,h)*(1.-smoothstep(.17,.63,h));
	wet=draw*(.93*socket+.65*maw+.56*tear+.36*(1.-smoothstep(.095,.287,abs(a))))*(1.-smoothstep(.25,.61,h));
	wet+=draw*.32*smoothstep(.15,.89,shoulder)*fold*(.6+.23*stretch);
	wet+=.35*smoothstep(.945,1.,h);
}

void fragment() {
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	NORMAL=dot(n,VIEW)<0.?-n:n;
	vec3 textile=texture(weave,linen_uv).rgb;
	float grit=dot(textile,vec3(.45,.42,.13));
	vec3 cloth=mix(vec3(.64,.617,.522),vec3(.32,.389,.353),chill*.94);
	cloth*=.51+.87*grit;
	// A blue hospital selvedge and a rust thread across the mouth.
	float hem=1.-smoothstep(.0011,.0038,abs(fract((UV.y-.933)*49.)-.52)*.0204);
	cloth=mix(cloth,vec3(.041,.171,.197),.71*hem*smoothstep(.926,.931,UV.y)*step(UV.y,.971));
	float stain=clamp(wet*(.81+.61*soaked)+.23*hollow.x,0.,1.);
	cloth=mix(cloth,vec3(.033,.046,.049),stain);
	float y=face_uv.y-.067-.003*parted-.018*cos(4.*face_uv.x);
	float seam=step(abs(y),.009+.045*parted)*step(abs(face_uv.x),.435);
	float stitch=1.-smoothstep(.074,.123,abs(fract(face_uv.x*9.3+y*.71)-.5));
	float thread=seam*stitch*lift*(1.-smoothstep(.67,1.,parted));
	cloth=mix(cloth,vec3(.069,.014,.017),.89*clamp(hollow.w+thread,0.,1.));
	cloth=mix(cloth,vec3(.003,.001,.001),hollow.z*(1.-thread));
	cloth=mix(cloth,vec3(.046,.012,.009),thread);
	float glimpse=hollow.y*(1.-shut);
	ALBEDO=cloth;
	ROUGHNESS=.94-.23*stain;
	EMISSION=cloth*(.094+.089*lift)+vec3(.62,.79,.74)*glimpse*glimpse;
}
