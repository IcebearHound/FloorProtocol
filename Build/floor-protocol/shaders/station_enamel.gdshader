shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// All heights and coursing belong to the station, not to its imported
// mesh sections. Staggered ceramic returns stay plumb on both stairs.
uniform vec3 site_origin;
uniform vec3 gallery_frame = vec3(1.,0.,0.);
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D porcelain : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool ceiling = false;
varying vec3 metres;

void vertex() {
	metres = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - site_origin;
	metres.xz = metres.xz*gallery_frame.x + gallery_frame.yz;
}

float kiln(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// Return the floor datum at a wall. The platform, service gallery,
// intermediate hall and entrance have four different finished levels.
float wall_base(vec3 at) {
	// The east-west access gallery runs under the street, not up the
	// slope of the parallel service stairs 18.5 m to its south.
	if (at.z > -58.) return -9.305532;
	if (at.x < -13.65) {
		return -9.305532 + 3.419162*clamp((at.x+28.6)/12.,0.,1.);
	}
	if (at.x < -8.73) return -5.88637 + 5.72638*clamp((at.z+71.19)/9.507,0.,1.);
	if (at.z < -76.08 && at.x > 3.07) return -10.07639;
	return -10.07639 + 4.19002*clamp((9.96548-at.x)/6.893,0.,1.);
}

void fragment() {
	// A reflected import can flip or smooth the normals at a tile edge.
	// Project on the geometric plane, including on the cut return wall.
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 n = normalize(cross(dx,dy));
	if (dot(n,VIEW)<0.) n = -n;
	vec3 f = abs(cross(dFdx(metres),dFdy(metres)));
	bool lid = f.y>max(f.x,f.z);
	bool end = f.x>f.z;
	vec2 p = lid ? metres.xz : vec2(end ? metres.z : metres.x,metres.y);
	float aa = clamp(.37*length(fwidth(p)),.00045,.083);
	float patina = texture(wear,p*vec2(.207,.414)).g-.49;
	float drip = texture(wear,p*vec2(.67,.156)).g-.49;
	float h = metres.y-wall_base(metres);
	float metal = 0.;
	float relief;
	float sheen;
	vec3 col;
	if (ceiling || lid) {
		vec2 size = vec2(1.33,.305);
		vec2 grid = p/size;
		vec2 d = (.5-abs(fract(grid)-.5))*size;
		float joint = 1.-smoothstep(.005-aa,.005+aa,min(d.x,d.y));
		float lip = 1.-smoothstep(.014-aa,.014+aa,d.y);
		col = vec3(.114,.141,.133)*(.97+.09*kiln(floor(grid))-.17*lip-.53*joint);
		sheen = .71;
		relief = -.002*joint-.0008*lip;
	} else {
		vec2 pier = metres.xz-vec2(47.86645,-76.77357);
		bool column = max(abs(pier.x),abs(pier.y)) < .52;
		// Two whole pieces per column side; align the mitred brass beads.
		float width = column ? (end ? .38739 : .41196) : .39905;
		float u = column ? (end ? pier.y : pier.x) : p.x+(end ? 70.185 : -11.485);
		vec2 size = vec2(width,4.19002/21.);
		vec2 grid = vec2(u,metres.y+10.07639)/size;
		vec2 gx = dFdx(grid), gy = dFdy(grid);
		if (!column) grid.x += .5*mod(floor(grid.y),2.);
		vec2 tile = fract(grid);
		vec2 d = min(tile,1.-tile)*size;
		float dist = min(d.x,d.y);
		float seed = kiln(floor(grid)+vec2(end ? 41. : 1.,11.));
		float slot = floor(seed*8.);
		if (slot==2. && fract(seed*63.)<.958) slot=6.;
		bool green = h<1.098 || h>3.152;
		vec2 slot_xy = vec2(mod(slot,4.),floor(slot*.25)+(green ? 2. : 0.));
		vec2 flip = vec2(fract(seed*19.)<.5 ? 1. : -1.,-1.);
		vec2 inset = clamp(.53*(abs(gx)+abs(gy))+.006,vec2(.009),vec2(.24));
		vec2 uv = (slot_xy+.5+(clamp(tile,inset,1.-inset)-.5)*flip)*.25;
		vec3 fired = textureGrad(porcelain,uv,gx*flip*.25,gy*flip*.25).rgb;
		if (OUTPUT_IS_SRGB) fired *= fired;
		float detail = 1.-smoothstep(.017,.062,aa);
		vec3 jade = vec3(.021,.116,.098)*(.88+.18*fract(seed*7.1));
		vec3 ivory = vec3(.549,.51,.418)*(.94+.10*fract(seed*8.3));
		if (metres.z< -82.) ivory *= vec3(.443,.594,.626);
		float body = green ? .42+min(.99,6.45*fired.g) : .26+1.10*fired.g;
		col = (green ? jade : ivory)*mix(1.,body,.82*detail);
		float joint = (1.-smoothstep(.00165-aa,.00165+aa,dist))*min(1.,.005/aa);
		float rounding = (1.-smoothstep(.0007,.008+aa,dist))*detail;
		float damp = max(0.,drip-patina*.54)*(1.-smoothstep(.04,1.34,h));
		col = mix(col,vec3(.128,.131,.119),joint*.88);
		col *= (1.-.11*rounding)*(1.-.63*damp);
		float center = min(abs(h-1.098),abs(h-3.152));
		float trim = column ? 0. : 1.-smoothstep(.092-aa,.092+aa,center);
		float bead = (1.-smoothstep(.016-aa,.016+aa,center))*trim;
		float toe = 1.-smoothstep(.156-aa,.156+aa,h);
		col = mix(col,vec3(.011,.051,.043),trim);
		col = mix(col,vec3(.618,.326,.079),bead);
		col = mix(col,vec3(.025,.036,.034),toe);
		col *= (.42+.58*smoothstep(.0,.4,h))*(1.-.37*smoothstep(3.5,4.76,h));
		metal = .45*bead;
		sheen = clamp(.316+seed*.087+.31*joint+.105*toe-.062*bead+.19*damp,.245,.745);
		relief = (-.0013*rounding-.00046*joint)*(1.-max(trim,toe))+.0014*trim+.00068*bead;
	}
	vec3 s = cross(dy,n), t = cross(n,dx);
	float det = dot(dx,s);
	vec3 grad = sign(det)*(s*dFdx(relief)+t*dFdy(relief));
	NORMAL = normalize(n-grad/max(abs(det),.000001)*(1.-smoothstep(.009,.026,aa)));
	col *= clamp(1.+patina*.626+drip*.207,.76,1.1);
	float platform = smoothstep(4.,12.,metres.x);
	col *= mix(vec3(1.),lid ? vec3(.092,.158,.182) : vec3(.16,.265,.27),platform);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(col,vec3(0.))) : col;
	METALLIC = metal;
	SPECULAR = .33;
	ROUGHNESS = sheen;
	EMISSION = col*(ceiling ? .031 : .047);
}
