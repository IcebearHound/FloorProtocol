shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// The window tank and the flooded carriage are two views of the same
// water. Neither samples the screen (also used in the spectator viewport).
uniform float tide=0.;
uniform bool wall=false;
uniform vec2 wake=vec2(100.);
uniform vec2 impact=vec2(100.);
uniform float pressure=0.;
uniform float inversion=0.;
uniform sampler2D sediment : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec2 slope;
varying float level;

void vertex() {
	local=VERTEX;
	if (wall) {
		float crest=sin(tide*1.72+VERTEX.x*3.02)*.041+.017*sin(VERTEX.x*5.3-tide*2.86);
		VERTEX.y+=crest*(1.-UV.y);
		slope=vec2(0.);
	} else {
		// Aisle coordinates. The wave, the fish and the reflected roof
		// stay together as the level falls after each valve turns.
		local.xz+=MODEL_MATRIX[3].xz;
		float a=dot(local.xz,vec2(2.96,1.14))+tide*1.65;
		float b=dot(local.xz,vec2(-1.19,3.36))-tide*2.07;
		slope=.026*cos(a)*vec2(2.96,1.14)+.017*cos(b)*vec2(-1.19,3.36);
		float d=length((local.xz-wake)*vec2(.93,1.08));
		float rise=.047*(1.-smoothstep(.06,1.57,d))*sin(d*16.43-tide*6.11);
		float ring=length(local.xz-impact);
		float draw=pressure*(1.-smoothstep(.0,1.34,ring))*sin(ring*19.+tide*12.);
		VERTEX.y+=(.026*sin(a)+.017*sin(b)+rise+.085*draw)*(1.-2.*inversion);
	}
	local.y=VERTEX.y;
	level=mix(MODEL_MATRIX[3].y+VERTEX.y,3.14-MODEL_MATRIX[3].y-VERTEX.y,inversion);
}

// span.open_car: 3.436 m twin tubes in each 4 m bay. The stripped
// sides have one tall opening between ribs, with three horizontal bars.
// Trace in the reflected ray's direction, not in screen space. Break the
// highlights at the end caps, hand rails and the end of the flooded car.
vec3 return_light(vec2 p, vec3 ray) {
	float roof=max(.12,3.037-level)/max(.065,ray.y);
	vec2 hit=p+ray.xz*roof;
	float visible=smoothstep(.0,.23,ray.y)*(1.-smoothstep(10.15,10.51,abs(hit.y+8.5)));
	float bay=abs(mod(hit.y+2.,4.)-2.);
	float ballast=1.-smoothstep(1.57,1.81,bay);
	float dx=abs(abs(hit.x)-1.12);
	float bulb=(1.-smoothstep(.013,.067,abs(dx-.062)))*ballast;
	float glow=(1.-smoothstep(.082,.59,dx))*(.41+.59*ballast);
	float side=ray.x<0.?-1.:1.;
	float wall_t=(2.297-p.x*side)/max(.039,abs(ray.x));
	vec2 window=vec2(p.y,level)+ray.zy*wall_t;
	float rib=abs(mod(window.x+side*1.901+2.,4.)-2.);
	float pane=smoothstep(.07,.21,rib)*(1.-smoothstep(1.19,1.32,abs(window.y-1.57)));
	float bar=min(abs(window.y-.331),min(abs(window.y-.861),abs(window.y-2.586)));
	float rails=1.-smoothstep(.019,.079,min(rib,bar));
	vec3 flank=mix(vec3(.033,.056,.105),vec3(.005,.012,.032),pane);
	flank+=vec3(.115,.19,.285)*rails;
	vec3 radiance=vec3(.342,.517,.812)*bulb+vec3(.047,.119,.198)*glow+vec3(.013,.027,.049);
	return mix(flank,radiance*visible,smoothstep(-.17,.18,wall_t-roof));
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
		eye.y*=1.-2.*inversion;
		float grazing=1.-clamp(abs(dot(n,eye)),0.,1.);
		float fresnel=.12+.88*grazing*grazing*grazing;
		vec3 reflected=return_light(p,reflect(-eye,n));
		float deep=smoothstep(.13,1.68,level);
		vec3 bottom=mix(vec3(.006,.046,.091),vec3(.002,.011,.031),deep);
		float shadow=1.-smoothstep(.12,.39,radius);
		float foam=near_head*smoothstep(.67,.98,pulse)*(.22+.78*grains.x);
		water=bottom*(.79+.49*grains.g)*(1.-.75*shadow);
		water+=reflected*(.27+.87*fresnel)+vec3(.145,.248,.342)*foam;
		opacity=.46+.27*deep+.22*fresnel+.12*foam;
		// During lock-on the wake still travels, but these concentric
		// ripples and the broken foam seam stay at the committed strike.
		vec2 to_hit=p-impact;
		float ring=length(to_hit);
		float churn=smoothstep(.42,.99,sin(ring*19.+tide*12.+grains.g));
		float track=1.-smoothstep(.47,.79,abs(to_hit.x)+.11*grains.x);
		float boil=pressure*(churn*(1.-smoothstep(.21,1.4,ring))+
			track*grains.y*(1.-smoothstep(1.,3.4,abs(to_hit.y))));
		water+=vec3(.85,.175,.041)*boil;
		opacity+=boil*.18;
	}
	ALBEDO=OUTPUT_IS_SRGB?sqrt(max(water,vec3(.0))):water;
	ALPHA=min(.955,opacity);
}
