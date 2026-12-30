shader_type spatial;
render_mode specular_schlick_ggx;
// x = distance from the crown, y = arc length. Both continue around the
// corner; the headlamps are in the private world, not repeated per tile.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D binder : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 lamp;
uniform vec3 tube;
uniform vec3 flag;
uniform vec3 signal_at;
uniform vec3 crossing;
uniform vec2 turn_end; // From this block's origin to the next one, in xz.
uniform vec3 car;
uniform vec3 front;
uniform vec3 head_a;
uniform vec3 head_b;
uniform float power=1.;
uniform float stop_lit=0.;
uniform float passing=0.;
uniform bool moving=false;
varying vec3 local;
varying vec3 viewer;
varying vec3 world;

void vertex() {
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	viewer=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
}

// A light below the water plane meets the reflected eye ray here. Widen
// the footprint lengthwise into a broken streak on the rough aggregate.
float pool(vec3 source,vec2 at,vec2 ray,vec2 width) {
	vec2 miss=(at-source.xz+source.y*ray)/width;
	float d=dot(miss,miss);
	return 1./(1.+d*(1.+.042*d));
}

// The same light belongs to both sides of a joint. Evaluate a station
// in its straight's frame and a pipe bridge in its incoming bend's frame.
// Move between anchors only where their footprints have already died out.
vec3 trail(vec2 ray,vec2 ripple,float metres) {
	float hand=sign(turn_end.x);
	mat2 turn=mat2(vec2(0.,-hand),vec2(hand,0.));
	float straight=-turn_end.y-abs(turn_end.x);
	float stop=-tube.z;
	bool next=metres>straight;
	vec2 road=next ? turn*(local.xz-turn_end) : local.xz;
	vec2 bearing=(next ? turn*ray : ray)+ripple;
	float a=pool(lamp,road,bearing,vec2(.35,5.73));
	float b=pool(tube,road,bearing,vec2(.53,3.89));
	float red=pool(mix(flag,signal_at,stop_lit),road,bearing,vec2(.338,3.39));
	vec3 streak=vec3(1.26,.566,.129)*a+vec3(.194,.706,.658)*b+
		mix(vec3(.529,.294,.111),vec3(1.5,.049,.012),stop_lit)*red;
	streak*=smoothstep(0.,7.,abs(metres-straight));
	bool previous=metres<stop;
	vec2 under=previous ? turn*local.xz+turn_end*vec2(-1.,1.) : local.xz;
	vec3 bridge=previous ? crossing*vec3(-1.,1.,1.) : crossing;
	float arch=pool(bridge,under,(previous ? turn*ray : ray)+ripple,vec2(1.18,5.92));
	return (streak+vec3(.12,.368,.459)*arch*smoothstep(0.,7.,abs(metres-stop)))*power;
}

float head(vec3 source,vec2 ray,vec2 scatter) {
	vec2 delta=source.xz-world.xz;
	vec2 u=normalize(delta+ray*viewer.y+vec2(.00001));
	vec2 v=vec2(-u.y,u.x);
	vec2 miss=delta-source.y*(ray+scatter);
	vec2 d=vec2(dot(miss,u)*.31,dot(miss,v)*2.9);
	return 1./(1.+dot(d,d));
}

void fragment() {
	vec2 q=UV;
	vec2 st=vec2(q.x*.33,q.y*(10./32.));
	vec3 grain=texture(stone,st).rgb;
	if (OUTPUT_IS_SRGB) grain*=grain;
	vec3 sand=texture(binder,vec2(q.x*.273,q.y*.15625)).rgb;
	vec2 norm=texture(relief,st).rg*2.-1.;
	vec2 small=texture(relief,q*vec2(1.42,1.5)).rg*2.-1.;
	float tire=abs(abs(q.x)-.897);
	float rut=1.-smoothstep(.032,.317,tire+.18*(sand.x-.55));
	float gutter=smoothstep(1.64,2.16,abs(q.x));
	float crackle=clamp(.46+norm.x*.98+small.y*1.67,0.,1.);
	float stain=texture(binder,vec2(q.x*.754,q.y*.71875)).b;
	float film=smoothstep(.377,.719,sand.r+.56*(stain-.52)+.36*norm.x+.049*rut+.13*gutter);
	float depth=mix(.043,.964,film);
	float wear=clamp(1.18-.73*crackle-.31*sand.r-.23*stain,.036,.87);
	wear*=smoothstep(.1,.34,stain+.16*small.x);
	float aa=clamp(fwidth(q.x),.001,.078);
	float dash=1.-smoothstep(.048-aa,.048+aa,abs(q.x));
	dash*=1.-smoothstep(.71,.76,abs(mod(q.y+.18,4.)-2.));
	float edge=1.-smoothstep(.039-aa,.039+aa,abs(abs(q.x)-1.94));
	vec3 tar=grain*vec3(.21,.252,.316)*(.65+.64*crackle);
	tar=mix(tar,vec3(.71,.448,.115),dash*wear);
	tar=mix(tar,vec3(.62,.61,.486),edge*wear);
	tar*=1.-.25*rut-.21*gutter-.21*film;

	vec2 ray=(local.xz-viewer.xz)/max(viewer.y,.2);
	vec2 ripple=mix(.72,.16,film)*(norm+.58*small);
	vec3 streak=trail(ray,ripple,q.y);
	float shade=1.;
	if (moving) {
		vec2 offset=world.xz-car.xz;
		float width=abs(dot(offset,vec2(-front.z,front.x)));
		float lengthwise=abs(dot(offset,front.xz));
		shade=1.-(1.-smoothstep(.69,1.64,width))*(1.-smoothstep(4.26,5.54,lengthwise))*.947;
		vec2 light_ray=(world.xz-CAMERA_POSITION_WORLD.xz)/max(.2,CAMERA_POSITION_WORLD.y);
		float bus=head(head_a,light_ray,ripple)+head(head_b,light_ray,ripple);
		streak+=vec3(1.21,1.01,.69)*bus*passing;
	}
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 reflected=streak*depth*(.23+.91*crackle)+vec3(.019,.033,.042)*grazing*film;
	reflected*=shade;
	tar*=shade;
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tar) : tar;
	EMISSION=OUTPUT_IS_SRGB ? sqrt(reflected) : reflected;
	ROUGHNESS=mix(.71,.216,film)+.041*crackle;
	METALLIC=.075;
	SPECULAR=.31*shade;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(ripple.x,0.,ripple.y)*.47);
}
