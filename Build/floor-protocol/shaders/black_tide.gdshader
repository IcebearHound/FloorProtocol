shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// The window tank and the flooded carriage are two views of the same
// water. Neither samples the screen (also used in the spectator viewport).
uniform float tide=0.;
uniform bool wall=false;
uniform vec2 wake=vec2(100.);
uniform sampler2D sediment : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec2 slope;
varying float level;

void vertex() {
	float a=dot(VERTEX.xz,vec2(2.96,1.14))+tide*1.65;
	float b=dot(VERTEX.xz,vec2(-1.19,3.36))-tide*2.07;
	slope=.026*cos(a)*vec2(2.96,1.14)+.017*cos(b)*vec2(-1.19,3.36);
	if (wall) {
		float crest=sin(tide*1.72+VERTEX.x*3.02)*.041+.017*sin(VERTEX.x*5.3-tide*2.86);
		VERTEX.y+=crest*(1.-UV.y);
	} else {
		VERTEX.y+=.026*sin(a)+.017*sin(b);
	}
	local=VERTEX;
	level=MODEL_MATRIX[3].y+VERTEX.y;
}

// NightScenery's two fluorescent diffusers are centred at +/-1.2 m.
// Clip them to the real 19 m aisle. Reflections move *across* the surface
// as the viewer walks, and break behind the two rows of grab poles.
vec3 return_light(vec2 p, vec3 ray) {
	float roof=max(.12,2.80-level)/max(.065,ray.y);
	vec2 hit=p+ray.xz*roof;
	float visible=smoothstep(.0,.23,ray.y)*(1.-smoothstep(10.15,10.56,abs(hit.y)));
	float dx=abs(abs(hit.x)-1.2);
	float bulb=1.-smoothstep(.027,.173,dx);
	float glow=1.-smoothstep(.082,.59,dx);
	float side=ray.x<0.?-1.:1.;
	float wall_t=(2.29-p.x*side)/max(.039,abs(ray.x));
	vec2 window=vec2(p.y,level)+ray.zy*wall_t;
	float frame=abs(mod(window.x-8.99+1.34,2.68)-1.34);
	float pane=(1.-smoothstep(.964,1.17,frame))*(1.-smoothstep(.39,.509,abs(window.y-1.71)));
	float rails=1.-smoothstep(.016,.071,abs(frame-1.23));
	vec3 flank=mix(vec3(.039,.077,.082),vec3(.005,.014,.021),pane);
	flank+=vec3(.126,.195,.187)*rails;
	vec3 light=vec3(.427,.551,.419)*bulb+vec3(.067,.122,.14)*glow+vec3(.016,.029,.034);
	return mix(flank,light*visible,smoothstep(-.17,.18,wall_t-roof));
}

void fragment() {
	vec2 p=wall?local.xy:local.xz;
	vec2 swirls=texture(sediment,p*vec2(.46,.79)+tide*vec2(.021,-.048)).rg;
	vec2 film=texture(sediment,p.yx*vec2(1.33,.59)+vec2(.171,tide*.049)).gr;
	if (OUTPUT_IS_SRGB) { swirls*=swirls; film*=film; }
	vec2 grains=clamp((swirls+film)*2.37,vec2(0.),vec2(1.));
	vec3 water;
	float opacity;
	if (wall) {
		// A narrow double waterline and strands of trapped air on the
		// inside of the glass, not a solid sheet of luminous turquoise.
		float below=UV.y*1.48;
		float edge=below+.008*(grains.x-.5);
		float bead=1.-smoothstep(.001,.013,abs(edge-.017));
		float fold=1.-smoothstep(.003,.031,abs(edge-.043));
		float air=smoothstep(.243,.61,film.g)*smoothstep(.026,.093,swirls.g);
		float head=1.-smoothstep(.02,1.48,below);
		float streak=abs(sin(local.x*2.82+swirls.x*2.37+.13*sin(p.y*9.+tide)));
		float pane=1.-smoothstep(.08,.32,streak);
		water=mix(vec3(.002,.012,.019),vec3(.017,.099,.117),head*.85+grains.x*.15);
		water*=1.-.56*fold;
		water+=vec3(.255,.417,.369)*(bead*(.73+grains.g*.27)+air*.73+pane*head*.19);
		opacity=.47+.31*smoothstep(.04,1.41,below)+bead*.38;
	} else {
		// Broad displaced swells, shorter wind ripples and the head's
		// travelling pressure wake disturb the same reflection normal.
		vec2 delta=(p-wake)*vec2(.93,1.08);
		float radius=length(delta);
		float near_head=1.-smoothstep(.18,1.96,radius);
		float pulse=sin(radius*21.4-tide*7.75+.71*grains.x);
		vec2 push=delta/max(.051,radius)*(near_head*pulse*.119);
		vec2 capillary=sin(vec2(16.2*p.x+8.24*p.y+tide*3.3,21.19*p.y-2.9*p.x-tide*2.8)+swirls*4.);
		vec2 tilt=slope+push+capillary*.016+(grains-.34)*.031;
		vec3 n=normalize(vec3(-tilt.x,1.,-tilt.y));
		vec3 eye=mat3(INV_VIEW_MATRIX)*VIEW;
		float grazing=1.-clamp(abs(dot(n,eye)),0.,1.);
		float fresnel=.12+.88*grazing*grazing*grazing;
		vec3 reflected=return_light(p,reflect(-eye,n));
		float deep=smoothstep(.13,1.68,level);
		vec3 bottom=mix(vec3(.007,.055,.061),vec3(.002,.013,.021),deep);
		float shadow=1.-smoothstep(.12,.39,radius);
		float foam=near_head*smoothstep(.67,.98,pulse)*(.22+.78*grains.x);
		water=bottom*(.79+.49*grains.g)*(1.-.75*shadow);
		water+=reflected*(.27+.87*fresnel)+vec3(.147,.251,.23)*foam;
		opacity=.46+.27*deep+.22*fresnel+.12*foam;
	}
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(water,vec3(.0))):water;
	ALPHA=min(.955,opacity);
}
