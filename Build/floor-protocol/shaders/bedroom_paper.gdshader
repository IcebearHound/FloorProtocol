shader_type spatial;
render_mode specular_schlick_ggx;

// The second floor is a single mesh. Work in the surveyed coordinates
// of House A so a seam stays plumb on the slightly leaning west wall.
uniform mat4 to_house;
uniform mat3 normals;
uniform sampler2D chalk : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bloom : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D porcelain : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local;
varying vec3 surface;

void vertex() {
	local = (to_house * vec4(VERTEX,1.)).xyz;
	surface = normals * NORMAL;
	// The sheet is projected in house metres, not the imported UV islands.
	// Use its horizontal and vertical axes on both sides of the partition.
	vec3 across = cross(vec3(0.,1.,0.),surface);
	if (dot(across,across) > .000001) {
		TANGENT = normalize(transpose(normals)*across);
		BINORMAL = normalize(cross(NORMAL,TANGENT));
	}
}

float pinstripe(float d, float r, float aa) {
	return (1.-smoothstep(r-aa,r+aa,abs(d))) * min(1.,r*2./aa);
}

float contact(vec2 wall, vec2 centre, vec2 half_size, float reach) {
	return 1.-smoothstep(0.,reach,length(max(abs(wall-centre)-half_size,vec2(0.))));
}

float firing(vec2 cell) {
	vec3 a = fract(cell.xyx * vec3(.1031,.1030,.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	vec3 face = normalize(surface);
	vec3 room = local + face*.022;
	bool west = room.z > -1.842 && (room.x < -2.524 || (room.x < -.886 && room.z < -.621));
	bool south = room.x > -.732 && (room.z < -2.105 || (room.x > 2.39 && room.z < -1.302));
	bool north = room.x > -.402 && room.z > 2.234 && (room.x < 2.288 || room.z > 2.766);
	bool landing = room.x > -2.41 && room.x < 2.292 && room.z >= -1.991 && room.z < 2.096;
	bool wet = (room.x > 2.393 && room.z > -1.074 && room.z < 2.661) ||
		(room.x > -3.896 && room.x < -.883 && room.z < -1.954 && room.z > -4.47);
	bool side = abs(face.x) > abs(face.z);
	vec2 wall = vec2(side ? -local.z*sign(face.x) : local.x*sign(face.z), local.y-3.796);
	float h = wall.y;
	float aa = clamp(.54*fwidth(h),.0003,.025);
	vec2 tile = (wall+vec2(.013,.036))/.171;
	vec2 dx = dFdx(tile);
	vec2 dy = dFdy(tile);
	vec2 width = clamp(fwidth(tile),vec2(.0006),vec2(.18));

	// Offset the roll at each end wall; the selvages run behind the rail.
	vec2 roll = vec2(wall.x*.61 + .21,1.-(h-.765)*.522);
	vec2 roll_dx = dFdx(roll), roll_dy = dFdy(roll);
	vec3 plaster = texture(chalk,UV).rgb;
	if (OUTPUT_IS_SRGB) { plaster *= plaster; }
	float old = texture(bloom,wall*vec2(.392,.358)).r-.684;
	float fibre = texture(bloom,wall*vec2(1.42,.28)).g-.729;
	float tide = old*.81 + fibre*.26;
	float dirt = 1.-smoothstep(.12,.44,h+.35*old+.109*fibre);
	vec3 wash = plaster * vec3(.99,.953,.866) * (1.+.49*tide);
	vec3 finish = wash;
	float gloss = .143;
	float rough = .914;
	float relief = .166;
	vec2 grain_uv = wall*vec2(1.03,1.1);
	vec2 bevel = vec2(0.);
	float occlusion = 1.;

	if (abs(face.y)<.14 && (west || south || north || landing)) {
		// One field of paper per room, not a uniform wrap. The west
		// window, the two single beds and the landing have distinct dyes.
		bool field = (west && face.x>.94 && local.x < -7.) ||
			(south && face.x<-.94 && local.x>3.9) ||
			(north && face.x>.94 && local.x<-.37);
		vec3 stain = north ? vec3(.212,.362,.472) : south ? vec3(.578,.31,.178) :
			west ? vec3(.193,.371,.313) : vec3(.116,.284,.238);
		vec3 size_tint = north ? vec3(.82,.972,1.087) : south ? vec3(1.031,.958,.862) :
			west ? vec3(.934,.982,.956) : vec3(1.);
		finish = wash*size_tint;
		if (field) {
			vec3 print_ink = textureGrad(paper,roll,roll_dx,roll_dy).rgb;
			if (OUTPUT_IS_SRGB) { print_ink *= print_ink; }
			float fade = clamp(.14+tide*.54,.06,.34);
			finish = mix(print_ink*vec3(.85,.889,.936)*size_tint,finish,fade);
			finish *= 1.+tide*.33;
			relief = .112;
			rough = .82;
			// A lifted edge catches raking bedside light. Each hanging
			// drop fades at a slightly different rate behind the bed.
			float joint=abs(fract(roll.x+.5)-.5)/.61;
			float crease=pinstripe(joint,.0019,max(.0003,.093*width.x));
			float age=firing(vec2(floor(roll.x),stain.g))-.5;
			finish*=1.+.066*age-.128*crease;
			rough+=.065*crease;
		}
		// Hand-painted distemper, scuffed by the bed frames. The narrow
		// shadow beneath the full relief oak rail survives diffuse light.
		float join = landing ? .753 : .769;
		float stripe = join-h;
		float damage = .62*smoothstep(.123,.208,-tide+dirt*.071);
		vec3 paint = wash * mix(stain,vec3(.748,.623,.48),damage);
		paint *= 1.-.22*dirt;
		float line = max(pinstripe(stripe-.061,.0024,aa),pinstripe(stripe-.072,.0016,aa));
		paint = mix(paint,wash*.893,line*.77);
		float under = smoothstep(-aa,aa,stripe+.012*tide);
		finish = mix(finish,paint,under);
		finish *= 1.-(1.-smoothstep(.011,.063,abs(stripe)))*(.106+.247*under);
		finish *= mix(.62,1.,smoothstep(.068,.167,h));
		// Block part of the sky return at the ceiling and under the rail;
		// a direct beam can still reveal the pattern in both places.
		occlusion -= .26*smoothstep(2.69,3.14,h);
		occlusion -= .24*under*(1.-smoothstep(.012,.114,stripe));
		if (west) {
			float shade=0.;
			if (field) {
				shade=contact(wall,vec2(-.905,2.017),vec2(.884,.417),.088);
				shade=max(shade,.84*contact(wall,vec2(-.915,.802),vec2(.966,.431),.19));
			} else if (face.z>.94 && abs(local.z+1.828)<.058) {
				shade=contact(wall,vec2(-5.398,1.744),vec2(.196,.279),.05);
				shade=max(shade,contact(wall,vec2(-5.392,1.053),vec2(.179,.173),.084));
			}
			occlusion-=.331*shade;
			finish*=1.-.218*shade;
		}
		rough = mix(rough,.53+.24*tide,under);
		gloss += .19*under;
		relief += .09*under;
	} else if (wet && abs(face.y)<.16) {
		// Glazed squares above the old tub. Derivatives are from the
		// continuous wall, not the discontinuous atlas cells.
		float seed = firing(floor(tile));
		float slot = floor(seed*8.);
		if (slot==2. && fract(seed*54.)<.93) {slot=3.;}
		vec2 sections = vec2(mod(slot,4.),floor(slot*.25)+2.*step(h,.991));
		vec2 p = fract(tile);
		vec2 edge = min(p,1.-p);
		vec2 inset = .54*width+.003;
		vec2 sample_at = (sections+clamp(p,inset,1.-inset))*.25;
		vec3 glaze = textureGrad(porcelain,sample_at,dx*.25,dy*.25).rgb;
		if (OUTPUT_IS_SRGB) {glaze *= glaze;}
		vec2 seam = 1.-smoothstep(.007-width*.47,.007+width*.47,edge);
		float joint = max(seam.x,seam.y);
		float convex = smoothstep(.004,.073,min(edge.x,edge.y));
		float cap = pinstripe(h-.99,.015,aa);
		finish = mix(glaze*(.842+.139*convex+.11*tide),vec3(.29,.253,.193)*(.801+old),joint*.78);
		finish = mix(finish,vec3(.048,.116,.096)*(1.+tide),cap);
		finish = mix(finish,wash,smoothstep(1.842-aa,1.842+aa,h));
		finish *= mix(.67,1.,smoothstep(0.,.195,h));
		if (h < 1.842) {
			// Roll the glaze into the grout. Fade before the shoulder is
			// narrower than a pixel; no sparkle down the corridor.
			vec2 lip = (1.-smoothstep(vec2(.009),vec2(.046),edge))*(1.-seam);
			bevel = sign(p-.5)*lip*.22*(1.-smoothstep(vec2(.015),vec2(.072),width));
			occlusion -= .26*joint;
			rough = .253+.49*joint+.076*old+.048*(seed-.5);
			gloss = .47-.29*joint;
			relief = .053;
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(finish,vec3(0.))) : finish;
	vec2 pores = texture(grain,grain_uv).rg*2.-1.;
	NORMAL_MAP = vec3(.5+.5*(pores*relief+bevel),1.);
	AO = occlusion;
	SPECULAR = gloss;
	ROUGHNESS = rough;
}
