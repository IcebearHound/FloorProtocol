shader_type spatial;
render_mode specular_schlick_ggx;

// B01 uses the same local datum on all three decks. Project in metres so
// a return, a doorway head and the panels next to it always share a course.
uniform int floor_number;
uniform sampler2D calcite : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ash : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D river : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D levels : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 face;

void vertex() {
	at=VERTEX;
	face=NORMAL;
}

float seam(float d,float r,float px) {
	return (1.-smoothstep(r-px,r+px,d))*min(1.,r*1.36/px);
}

void fragment() {
	bool side=abs(face.x)>.7;
	vec2 p=abs(face.y)>.7 ? at.xz : vec2(side ? at.z : at.x,at.y);
	vec2 dx=dFdx(p),dy=dFdy(p);
	vec2 px=max(.53*(abs(dx)+abs(dy)),vec2(.00022));
	float span=max(px.x,px.y);
	float detail=(1.-smoothstep(.016,.062,span))*(1.-smoothstep(8.,22.,length(VERTEX)));
	float h=at.y;
	bool waiting=floor_number==0 && (at.z>9.84 || (abs(at.x)>11.84 && at.z>1.97));
	float fleck=0.;
	float tint=0.;
	if(detail>0.) {
		vec2 f=vec2(.91,1.17);
		vec3 grain_tex=textureGrad(grain,p*f,dx*f,dy*f).rgb;
		if(OUTPUT_IS_SRGB) grain_tex*=grain_tex;
		fleck=detail*(grain_tex.g-.374);
	}
	vec3 colour=COLOR.rgb*COLOR.rgb;
	float rough=.475;
	float occlusion=1.;
	float relief=.00056*fleck;
	float metal=.041;
	if(COLOR.a<.5) {
		bool hall=floor_number==0;
		bool labs=floor_number==1;
		metal=0.;
		vec2 f=vec2(.173,.207);
		vec3 wash=textureGrad(calcite,p*f,dx*f,dy*f).rgb;
		if(OUTPUT_IS_SRGB) wash*=wash;
		tint=wash.g-.61;
		// Chalky upper paint changes to a washable material at the chair
		// rail. The standing joints move to the back of the dado trim.
		vec3 upper=hall ? vec3(.846,.795,.694) : (labs ? vec3(.766,.806,.828) : vec3(.817,.767,.669));
		vec3 lower=hall ? vec3(.529,.689,.837) : (labs ? vec3(.373,.574,.781) : vec3(.644,.712,.779));
		vec3 border=hall ? vec3(.076,.201,.398) : (labs ? vec3(.063,.166,.316) : vec3(.165,.286,.456));
		// Cream glazed field behind the blue waiting benches and across
		// the street windows. Turn to porcelain blue at the aisle returns.
		if(waiting) lower=vec3(.834,.789,.678);
		float height=hall ? 1.2 : (labs ? 1.17 : 1.134);
		float dado=1.-smoothstep(height-px.y,height+px.y,h);
		colour=mix(upper,lower,dado);
		rough=mix(.84,hall ? .356 : .504,dado);
		if(detail>0.) {
			// 300 x 150 glazed tiles below; satin sheet with a fine
			// vertical weld in diagnostics; wider panels in the ward.
			vec2 pitch=vec2(hall ? .30 : (labs ? .60 : .90),.15);
			vec2 edge=abs(fract(p/pitch+.5)-.5)*pitch;
			float joint=seam(edge.x,hall ? .00142 : .00104,px.x);
			if(hall) joint=max(joint,seam(edge.y,.00142,px.y));
			joint*=detail*dado;
			if(hall && dado>0.) {
				// Small kiln variation follows the actual tile, not the
				// wash above. A rolled lip catches light beside the grout.
				vec2 cell=floor(p/pitch);
				float batch=fract(dot(cell,vec2(.618,.3819))+.173*cell.x*cell.y);
				float lip=seam(abs(min(edge.x,edge.y)-.0043),.0026,span)*detail;
				colour*=1.+(.057*batch-.028)*detail*dado;
				rough-=.058*lip;
				relief+=.00051*lip;
			}
			colour=mix(colour,hall ? vec3(.437,.454,.477) : lower*.652,joint*.84);
			relief-=joint*.00167;
			rough+=joint*.249;
		}
		colour=mix(colour,border,seam(abs(h-height+.020),.015,px.y));
		colour=mix(colour,border,seam(abs(h-height+.049),.003,px.y)*.74);
		float toe=1.-smoothstep(.137,.389,h+.156*tint);
		float ceiling=smoothstep(2.17,2.434,h);
		float rail=1.-smoothstep(.073,.156,abs(h-.981));
		float reveal=0.;
		if(side) {
			// Door rebates, not continuous vertical lines through the heads.
			float u=hall ? abs(p.x-1.) : (labs ? abs(p.x+(at.x<0. ? 3.85 : 4.965)) :
				abs(abs(p.x)-5.56));
			float mask=1.-smoothstep(.08,.11,abs(abs(at.x)-(hall ? 2. : (labs ? 4. : 5.1))));
			reveal=mask*(1.-smoothstep(.005,.18,abs(u-(hall ? .572 : 1.))))*(1.-smoothstep(2.04,2.27,h));
		} else if(hall && abs(at.z-1.97)<.08) {
			reveal=1.-smoothstep(.005,.16,abs(abs(abs(p.x)-(p.x<0. ? 9.45 : 8.7))-1.15));
		}
		occlusion-=.19*toe+.14*ceiling+.239*rail+.214*reveal;
		colour*=1.-.169*toe-.112*ceiling-.207*rail-.179*reveal;
		// The ends of trolleys strike the glaze just below the rail;
		// the chair backs leave a darker contact patch, not a full dado.
		if(detail>0. && dado>0. && abs(face.y)<.7) {
			float rub=1.-smoothstep(.016,.095,abs(h-.788-.068*tint));
			float scratch=seam(abs(h-.772-.022*tint),.0036,px.y);
			float chips=smoothstep(.066,.189,-fleck-.35*tint);
			float heel=toe*smoothstep(.049,.13,h);
			float scar=detail*chips*(.39*heel+.22*rub+.57*scratch);
			colour=mix(colour,vec3(.433,.388,.299),scar);
			rough+=.26*scar;
			relief-=.0014*scar;
			if(hall && side && abs(at.x)>11.87) {
				float centre=at.x>0. ? abs(p.x-4.44) : min(abs(p.x-6.11),abs(p.x-8.36));
				float seat=1.-smoothstep(.24,.411,min(centre,abs(centre-.655)));
				seat*=1.-smoothstep(.043,.294,abs(h-.74));
				occlusion-=.27*seat;
				colour*=1.-.162*seat;
			}
		}
		// Fired landscape on one face only, with individual square edges
		// in the glaze. All 144 tiles are in the same opaque wall draw.
		if(hall && face.z>.98 && abs(at.z-2.02)<.007 && abs(p.x-4.607)<2. && abs(h-1.76)<.5) {
			vec2 uv=vec2((p.x-2.607)*.25,2.26-h);
			// Crop the middle three quarters of the 3:1 original. Keep
			// the bridge and round arches undistorted on the 4:1 ceramic.
			vec2 uv_scale=vec2(.25,-.75);
			vec3 ink=textureGrad(river,vec2(uv.x,.125+.75*uv.y),dx*uv_scale,dy*uv_scale).rgb;
			if(OUTPUT_IS_SRGB) ink*=ink;
			vec2 edge=abs(fract(uv*vec2(24.,6.)+.5)-.5)/6.;
			float gap=detail*max(seam(edge.x,.00138,px.x),seam(edge.y,.00138,px.y));
			colour=mix(ink,vec3(.379,.395,.327),gap*.86);
			relief+=.00143*smoothstep(.0005,.008,min(edge.x,edge.y))*detail;
			rough=.304+.265*gap;
			tint*=.53;
		}
	} else if(COLOR.a<.79) {
		vec2 uv=vec2((float(floor_number)+.007+.986*COLOR.r)/3.,COLOR.g);
		colour=texture(levels,uv).rgb;
		if(OUTPUT_IS_SRGB) colour*=colour;
		rough=.348;
		metal=.093;
	} else {
		// Soft elastomer on the service side. The waiting bench rail
		// has a varnished ash cap, as does the quieter inpatient gallery.
		if(h>.91 && h<1.08) {
			if((floor_number==2 || waiting) && h>.969) {
				if(waiting) colour=vec3(.608,.352,.157);
				if(detail>0.) {
					vec2 f=vec2(.46,2.22);
					float wood=textureGrad(ash,p*f,dx*f,dy*f).g-.39;
					colour*=1.+.82*wood*detail;
					relief+=.00088*wood*detail;
				}
				rough=.417;
			} else {
				rough=.592;
			}
			// Repeated use burnishes the crown but leaves its underside dull.
			float grip=smoothstep(.975,1.022,h);
			grip*=clamp(.77+1.46*fleck,.14,1.);
			rough-=.175*grip;
			colour=mix(colour,vec3(.588,.53,.392),.127*grip);
			metal=0.;
		}
		if(h<.16) {
			occlusion-=.235*(1.-smoothstep(.006,.117,h));
			// The shoe's folded top is brushed aluminium, not painted PVC.
			if(h>.144) {
				metal=.486;
				rough=.34;
			}
		}
		if(face.z>.98 && abs(at.z-2.03)<.002 && h>1.21 && h<2.31) {
			metal=.61;
			rough=.319;
		}
	}
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope,vec3(-.193),vec3(.193)));
	colour=clamp(colour*(.98+.362*tint+.199*fleck),vec3(.012),vec3(.944));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(colour) : colour;
	ROUGHNESS=clamp(rough+.26*fleck+.15*tint,.26,.94);
	METALLIC=metal;
	SPECULAR=.31;
	AO=occlusion;
}
