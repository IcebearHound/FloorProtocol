shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://shaders/veranda_weave.gdshaderinc"

// A01 is a cut shell, not one of the sealed T-blocks. The two facing
// returns, the stair and the gate below them use the same 3 m bay datum.
uniform mat4 block_from_skin;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness;
varying vec3 place;
varying vec3 bearing;

void vertex() {
	place = (block_from_skin*vec4(VERTEX,1.)).xyz;
	bearing = mat3(block_from_skin)*NORMAL;
}

float seam(float d, float w, float aa) {
	return (1.-smoothstep(w-aa,w+aa,abs(d)))*min(1.,w*1.35/aa);
}

// Distance to the outside corners of the seven castings, from the
// original wall datum. Keep their contact shade without a shadow pass.
float gallery_edge(vec3 p) {
	float delta=20.;
	if (p.z>13.44) delta=min(abs(p.x+7.5),abs(p.x-1.5));
	else if (p.x>10.44) delta=min(abs(p.z-7.5),abs(p.z+10.5));
	else if (p.z< -13.44) delta=abs(p.x-7.5);
	else if (p.x< -10.44) delta=min(abs(p.z-1.5),abs(p.z-10.5));
	return delta-2.53;
}

void fragment() {
	bool side = abs(bearing.x)>.7;
	bool cap = abs(bearing.y)>.7;
	vec2 p = cap ? place.xz : vec2(side ? place.z : place.x,place.y);
	vec2 px = max(fwidth(p)*.54,vec2(.00035));
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float d = length(VERTEX);
	float near_view = 1.-smoothstep(18.,56.,d);
	// One broad scan survives in the distance. Keep the concrete grain
	// and the small ceramic joints out of the skyline.
	vec3 paint = texture(lime,p*vec2(.133,.119)).rgb;
	if (OUTPUT_IS_SRGB) paint *= paint;
	float tone = paint.g-.49;
	float pore = 0.;
	float relief = 0.;
	if (near_view>0.) {
		vec3 tooth = textureGrad(zinc,p*.82,dx*.82,dy*.82).rgb;
		if (OUTPUT_IS_SRGB) tooth *= tooth;
		pore = (tooth.g-.374)*near_view;
		relief = pore*.0019;
	}
	float rough = .86;
	vec3 plaster = vec3(.558,.501,.401);
	vec3 colour = plaster;
	if (!cap) {
		float u = mod(p.x+1.5,3.)-1.5;
		float h = mod(p.y,4.);
		bool portal = place.z>13.45 && abs(p.x-6.)<1.5 && p.y<3.8;
		bool solid = portal || place.y>27.83;
		float front = place.z>13.45 ? abs(p.x-6.) : 99.;
		float stair = place.x>10.45 ? max(0.,abs(p.x+1.5)-1.5) : 99.;
		float spine = min(front,stair);
		float from_cap = 28.85-place.y;
		float jade = (1.-smoothstep(1.282-px.x,1.282+px.x,spine))
			*smoothstep(1.07,1.13,p.y)*smoothstep(.92,1.14,from_cap);
		float edge_of_cast=gallery_edge(place);
		float shade=1.-smoothstep(-.14,.234,edge_of_cast);
		float under=smoothstep(2.64,3.81,h)*shade;
		float enclosed=shade*smoothstep(3.53,3.86,p.y);
		float wear = 1.-smoothstep(1.08,3.91,p.y);
		float edge = abs(u);
		float apron = 1.-smoothstep(.71,.807,edge);
		// A lighter raised architrave, a dark return at the edge of the
		// real aperture, and a drip falling from each end of the sill.
		float contact = max(edge-.65,abs(h-2.23)-1.02);
		float reveal = solid ? 0. : 1.-smoothstep(.007,.153,contact);
		float shoulder = solid ? 0. : 1.-smoothstep(.113-px.x,.113+px.x,contact);
		float worn = .5+tone*2.2+pore;
		float runs = 1.-smoothstep(.014,.173,abs(edge-.712+.14*tone+.03*pore));
		float wash = smoothstep(.02,.91,h+.18*worn)*(1.-smoothstep(1.092,1.2,h));
		float sill = solid ? 0. : wash*(.075*apron+(.13+.21*worn)*runs);
		// One downpipe at the beginning of each run, turning the corner
		// with the same handedness as the six built lengths of ironwork.
		float start = side ? (bearing.x>0. ? 13.5 : (place.x< -7. ? -4.5 : -13.5))
			: (bearing.z>0. ? -10.5 : (place.z< -9. ? 10.5 : -1.5));
		float along = abs(p.x-start);
		float leader = 1.-smoothstep(.018,.199,abs(along-.356));
		float belt = abs(h-3.742);
		float lip = (1.-smoothstep(.01,.21,belt))*(1.-smoothstep(27.84,28.04,p.y));
		float tide = 1.-smoothstep(.12,1.12,from_cap+.26*tone);
		// Small horizontal ivory slips on the flats, petrol-green vertical
		// courses on the stair. Grimy render returns under each slab.
		float clay=smoothstep(1.01,1.17,p.y)*smoothstep(.11,.32,from_cap);
		vec3 tile=plaster;
		if (near_view>0. && jade<1. && clay>0.) {
			vec4 slips=fired_clay(p,dx,dy);
			tile=mix(tile,slips.rgb,near_view);
			relief-=.00145*slips.a*near_view*clay*(1.-jade)*(1.-shoulder);
		}
		colour=mix(vec3(.387,.373,.305),tile,clay);
		colour=mix(colour,vec3(.079,.194,.174),jade);
		colour=mix(colour,vec3(.572,.529,.435),shoulder*.8);
		float stripe=1.-smoothstep(.086-px.y,.086+px.y,abs(h-.999));
		colour=mix(colour,vec3(.201,.283,.244),stripe*clay*(1.-jade)*.68);
		if (near_view>0.) {
			vec2 pitch = vec2(.097,.196);
			vec2 gap = abs(fract((p-vec2(.0485,1.085))/pitch+.5)-.5)*pitch;
			float mortar = max(seam(gap.x,.002,px.x),seam(gap.y,.002,px.y));
			float joints = jade*(1.-shoulder)*near_view;
			colour += vec3(.055,.046,.031)*mortar*joints;
			relief -= .0016*mortar*joints;
			float cut = max(seam(edge-1.481,.006,px.x),seam(h-3.574,.006,px.y));
			colour *= 1.-.32*cut*near_view;
			relief -= .002*cut*near_view;
		}
		float border = seam(spine-1.304,.037,px.x)*smoothstep(1.1,1.32,p.y);
		float trace = (1.-smoothstep(.01,.263,abs(edge_of_cast-.062+tone*.171)))*smoothstep(1.56,3.82,h);
		colour=mix(colour,colour*vec3(.595,.409,.267),trace);
		colour*=1.-.38*border-.42*reveal;
		colour*=max(.37,1.-.28*lip-.31*tide-.27*leader-sill);
		colour*=(1.-.324*enclosed)*(1.-.451*under);
		colour *= mix(vec3(1.),vec3(.721,.775,.754),
			wetness*clamp(.34+.49*wear+.65*leader+.6*wash,0.,1.));
		colour *= 1.-.27*seam(from_cap-.154,.097,px.y);
		rough = mix(.803,.535,clay*(1.-shoulder))-.055*jade-.165*wetness+.12*pore;
	} else {
		colour = vec3(.247,.252,.23)*(1.-wetness*.24);
	}
	colour *= 1.+.85*tone+.61*pore;
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	vec3 slope = vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL = normalize(NORMAL-slope*(1.-smoothstep(.011,.047,max(px.x,px.y))));
	ROUGHNESS = clamp(rough,.31,.95);
	SPECULAR = .29;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(colour,vec3(.012))) : max(colour,vec3(.012));
}
