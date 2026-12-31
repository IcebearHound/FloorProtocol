shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// One 600 mm grid across all four slabs, both landings and the stair treads.
// Nothing hovers over the original floor or fights its depth at grazing angles.
uniform vec3 site_origin;
uniform vec3 gallery_frame = vec3(1.,0.,0.);
uniform sampler2D wear : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 desk = vec2(19.68,-71.95);
uniform float aisle = -75.05;
uniform float turn = 50.623;
uniform float door_pitch = 7.;
uniform float doorway = 0.0;
uniform float staffed = 0.0;
uniform bool inspection = false;
uniform float onward = 0.0;
uniform float wet = 0.0;
uniform float trail = 0.0;
uniform float caller = 0.0;
uniform float pulse = 0.0;
varying vec3 metres;

void vertex() {
	metres = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - site_origin;
	metres.xz = metres.xz*gallery_frame.x + gallery_frame.yz;
}
float rand_at(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float band(float dist, float width, float px) {
	return 1.0 - smoothstep(width-px,width+px,abs(dist));
}
float sole(vec2 p, float px) {
	float toe = length((p-vec2(.0,.061))*vec2(1.5,1.0));
	float heel = length((p+vec2(.0,.087))*vec2(1.22,1.0));
	float lug = abs(fract((p.y-.63*abs(p.x))*47.)-.5);
	float tread = mix(.46,1.,smoothstep(.13,.24,lug));
	return (1.-smoothstep(-px,px,min(toe-.086,heel-.056)))*tread;
}

// Baked-contact equivalents for platform furniture. Screen-space AO
// cannot see the bases outside the frame or underneath closed cabinets.
float contact(vec2 offset, vec2 half_size, float rate) {
	vec2 d = max(abs(offset)-half_size,vec2(0.));
	return exp(-dot(d,d)*rate);
}

// Solid direction stencil in metres. The point faces +Y in stamp space.
float arrow_cut(vec2 p) {
	float shaft = max(abs(p.x)-.065,abs(p.y+.133)-.201);
	float head = max(.014-p.y,abs(p.x)+.674*p.y-.21);
	return min(shaft,head);
}

// Mirrored boarding queues flank a clear exit. All colours, chips and
// joints are in the original slab, including where the source meshes meet.
vec3 queue_paint(vec3 floor_ink, vec2 q, float px, float deposit, bool tactile) {
	vec2 d = q-vec2(1.188,.568);
	float entry = arrow_cut(vec2(.8*d.x-.6*d.y,-.6*d.x-.8*d.y));
	float exit_lane = tactile ? 1. : arrow_cut(q-vec2(0.,.692));
	float outer = band(q.x-1.72,.024,px)*band(q.y-.771,.65,px);
	float bar = band(q.x-1.226,.518,px)*band(q.y-.143,.026,px);
	float divider = band(q.x-.734,.025,px)*band(q.y-.764,.621,px);
	divider *= band(fract((q.y-.13)/.32)-.32,.309,px/.32);
	float white = max(max(outer,bar),max(divider,1.-smoothstep(-px,px,min(exit_lane,entry-.022))));
	vec3 pigment = mix(vec3(.922,.899,.739),vec3(.014,.233,.146),1.-smoothstep(-px,px,entry));
	return mix(floor_ink,pigment,white*deposit);
}

void fragment() {
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 n = normalize(cross(dx,dy));
	if (dot(n,VIEW)<0.) n = -n;
	vec3 axis = abs(cross(dFdx(metres),dFdy(metres)));
	bool top = axis.y>max(axis.x,axis.z);
	vec2 p = top ? metres.xz : vec2(axis.x>axis.z ? metres.z : metres.x,metres.y);
	float px = clamp(.36*length(fwidth(p)),.00042,.062);
	// A continuous 600 mm bond, starting at the warning course. Sample
	// actual cut marble at its own scale; sand never becomes screen noise.
	vec2 plan = p-vec2(11.485,-77.7661);
	vec2 cell = plan/.6;
	vec2 edges = min(fract(cell),1.-fract(cell))*.6;
	float joint = min(edges.x,edges.y);
	float block = rand_at(floor(cell));
	float wear1 = texture(wear,p*vec2(.67,1.34)).g-.49;
	float wear2 = texture(wear,p.yx*vec2(.174,.348)).g-.49;
	vec3 aggregate = texture(stone,plan/1.2).rgb;
	if (OUTPUT_IS_SRGB) aggregate *= aggregate;
	float detail = 1.-smoothstep(.006,.031,px);
	float polished = clamp(.972+.076*block+.42*wear1+.46*wear2,.71,1.173);
	float seam = (1.-smoothstep(.0021-px,.0021+px,joint))*min(1.,.0065/px);
	float bevel = 1.-smoothstep(.001,.008+px,joint);
	vec3 terrazzo = vec3(.391,.452,.415)*mix(vec3(.418),aggregate,.851);
	vec3 col = terrazzo*polished*(1.-.084*bevel);
	col = mix(col,vec3(.043,.056,.055),seam*.813);
	float strip = 0.;
	float light_track = 0.;
	float diagram_glow = 0.;
	float marks = 0.;
	float metal = 0.;
	float relief = -.0019*bevel-.00067*seam;
	float slip = .434+wear1*.24+wear2*.27+.043*block+.17*seam;
	// A strip of darker stone meets each wall. The narrow metal
	// divider is set into the floor, never floating on a second mesh.
	if (top && abs(metres.y+10.07639)<.042 && p.x>6.22 && p.x<70.79) {
		vec2 q = desk-p;
		float wall = max(0.,-p.y-70.185);
		if (p.y > -76.28) wall=min(wall,abs(p.x-70.681));
		if (p.x<11.484 && p.y< -77.) wall=min(wall,abs(p.y+77.047));
		float skirt = 1.-smoothstep(.378-px,.382+px,wall);
		float bead = band(wall-.38,.008,px)*min(1.,.014/px);
		col *= 1.-skirt*.46;
		col = mix(col,vec3(.369,.248,.107),bead);
		metal = bead*.48;
		col *= .459+.541*smoothstep(.0,.52,wall);
		// The coping is separate from the warning blocks. The latter
		// have their own joints and eight stagger-free rows of domes.
		float approach = max(0.,-p.y-77.7661);
		float coping = smoothstep(.761-px,.764+px,approach);
		float hazard = band(approach-.4,.294,px);
		float safety = band(p.y+77.8081,.039,px);
		vec2 studs = vec2(p.x-.005,approach-.10);
		float press = length((fract(studs/.075)-.5)*.075);
		float dots = (1.-smoothstep(.009-px,.016+px,press))*hazard*min(1.,.021/px);
		float notch = (1.-smoothstep(.002-px,.002+px,abs(fract(studs.x/.3+.5)-.5)*.3))*hazard;
		float grout = min(notch*min(1.,.005/px),1.);
		vec3 amber = vec3(.732,.399,.073)*polished*(.861+.37*aggregate.g);
		col = mix(col,terrazzo*vec3(.48,.51,.519)*polished,max(smoothstep(.064,.108,approach),coping));
		col = mix(col,amber*(.803+.206*dots-.39*grout),hazard);
		col = mix(col,amber,safety);
		// The short first pocket is behind the stair return. Keep its
		// service lane and the transverse isolation line clear of queue paint.
		if (p.y > -77.75 && p.y < -76.24 && p.x > 11.5 && p.x < 68.) {
			float bay = abs(mod(p.x-turn+.5*door_pitch,door_pitch)-.5*door_pitch);
			float binder = clamp(.79+.98*wear1+.62*wear2,.48,.94);
			col = queue_paint(col,vec2(bay,p.y+77.7661),px,binder*(1.-.71*seam),abs(p.x-turn)<1.8);
		}
		float groove = band(approach-.728,.011,px)+band(approach-.775,.006,px);
		col *= 1.-.594*groove;
		relief = mix(relief,.0038*dots-.001*grout-.0014*groove,smoothstep(.07,.106,approach));
		// Ground contact stays with the installed furniture, not the camera.
		col *= 1.-.77*contact(p-vec2(47.866,-76.774),vec2(.485,.451),6.);
		col *= 1.-.73*contact(p-vec2(23.914,-71.323),vec2(.721,.362),10.);
		col *= 1.-.67*contact(p-vec2(34.905,-71.27),vec2(.348,.33),11.);
		col *= 1.-.61*contact(p-vec2(40.914,-71.154),vec2(1.09,.279),6.);
		col *= 1.-.87*contact(q-vec2(0.,-.76),vec2(2.621,.924),13.)*staffed;
		col *= 1.-.72*contact(p-vec2(26.87,-70.77),vec2(1.317,.3),8.)*staffed;
		col *= 1.-.53*contact(vec2(abs(q.x)-2.13,q.y-2.21),vec2(.11,.194),268.)*staffed;
		col *= 1.-.79*contact(q-vec2(-2.32,.78),vec2(.066,.089),17.)*caller*staffed;
		float screens = band(p.x-37.89,31.43,px);
		float sill = 1.-smoothstep(.074,.425,abs(p.y+78.68));
		col *= 1.-.57*sill*screens*(1.-band(p.x-turn,doorway,px));
		// A broad, view-dependent reflection of the lightboxes in worn
		// terrazzo. Project to the case height, not a fixed mark on the slab.
		if (p.y < -72.5 && p.y > -77.77) {
			vec3 eye = CAMERA_POSITION_WORLD-site_origin-metres;
			vec2 hit = p-eye.xz*(2.934/max(eye.y,.25));
			float panel = abs(mod(hit.x-turn+.5*door_pitch,door_pitch)-.5*door_pitch);
			float glass = 1.-smoothstep(.9,2.63,panel);
			float distance_z = abs(hit.y+78.415+wear1*.49);
			float soft = 1.-smoothstep(.0,1.14+.28*length(eye.xz),distance_z);
			diagram_glow = soft*glass*band(hit.x-turn+2.*door_pitch,30.,.62);
			diagram_glow *= .023*(1.-seam)*(1.-smoothstep(.26,.65,slip));
		}
		float stop = band(q.y-2.21,.081,px)*band(q.x,2.158,px);
		float hash_mark = band(q.y-2.055,.044,px)*band(q.x,2.119,px)*band(fract(6.*(q.x+q.y))-.5,.257,px*5.);
		float across_turn=p.x-turn;
		float across_aisle=p.y-aisle;
		bool bend = across_turn>across_aisle;
		float across = bend ? across_turn : across_aisle;
		float along = bend ? turn-across_aisle : p.x;
		float run = smoothstep(11.71-px,11.72+px,along)*(1.-smoothstep(turn+2.61-px,turn+2.62+px,along));
		// On the wrong broadcast the tactile route stops at the white
		// marks instead of leading anyone through the locked grille.
		if (inspection) run *= 1.-smoothstep(27.53-px,27.53+px,p.x);
		float guide = band(across,.147,px)*run;
		float rim = band(abs(across)-.192,.011,px)*run;
		float flutes = band(abs(fract(across/.073)-.5)*.073,.015,px)*guide;
		float arrow = band(fract(along*.735+abs(across)*.615)-.5,.035,px)*guide;
		strip = max(max(stop,hash_mark)*staffed,max(guide,rim));
		col = mix(col,amber*vec3(1.178,1.301,1.12)*(.918+.08*flutes),strip*(.966-.258*seam));
		col *= 1.-.534*arrow;
		relief += .0026*flutes+.00057*strip;
		if (inspection) {
			// Nine worn inlays on the same joints as the adjacent tiles.
			float row = p.y+73.415;
			float dash = band(abs(fract(row/.59+.5)-.5)*.59,.215,px);
			float chalk = band(p.x-27.96,.07,px)*band(row,2.65,px)*dash;
			col = mix(col,vec3(.804,.801,.717)*polished, chalk*(.997-.56*seam));
			col *= 1.-.29*smoothstep(29.,34.,p.x);
			strip = max(strip,chalk);
		}
		// Only inviting the caller continues his tread down the aisle.
		vec2 pair = q-vec2(-1.16,1.48);
		marks = wet*max(sole(pair-vec2(.116,.035),px),sole(pair+vec2(.116,.035),px));
		float idx = floor(along/.63);
		vec2 path = vec2(across+.43+.106*mod(idx,2.),mod(along,.63)-.31);
		marks = max(marks,sole(path,px)*trail*step(desk.x+1.4,along)*step(along,turn+3.97))*staffed;
		col *= 1.-.84*marks;
		float chase = 1.-smoothstep(.0,1.85,abs(mod(along-pulse+3.6,7.2)-3.6));
		light_track = onward*staffed*(arrow+rim)*(.17+.86*chase)*step(desk.x,along);
		// The dead circuits leave long damp intervals between pools.
		float bay = abs(mod(p.x-17.2+8.,16.)-8.);
		float pool = 1.-smoothstep(.3,5.,bay);
		float worn = clamp(.32+wear1*.78+wear2*.38,.08,.61);
		col *= mix(vec3(.064,.125,.148)+pool*vec3(.12,.19,.18),vec3(.86),max(strip,hazard*.65));
		slip = mix(mix(.225,.46,worn),.496,max(strip,hazard));
	} else if (!top) {
		// Vertical faces are solid honed stone, not another floor UV.
		col = terrazzo*.64*polished;
		relief = 0.;
		slip = .65;
	}
	vec3 s = cross(dy,n), t = cross(n,dx);
	float det = dot(dx,s);
	vec3 grad = sign(det)*(s*dFdx(relief)+t*dFdy(relief));
	NORMAL = normalize(n-grad/max(abs(det),.000001)*detail);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(col,vec3(0.))) : col;
	METALLIC = metal;
	SPECULAR = .319;
	ROUGHNESS = mix(clamp(slip,.35,.737),.187,marks);
	EMISSION = col*(.039+strip*.155)+vec3(.92,.48,.12)*light_track;
	EMISSION += vec3(.956,1.,.914)*diagram_glow*(1.-max(strip,marks));
}
