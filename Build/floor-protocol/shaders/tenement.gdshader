shader_type spatial;
render_mode specular_schlick_ggx;

// All 18 sealed blocks keep their source entrance, warm render or brick,
// and the same bay coordinates as their lit rooms and physical fittings.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D residents : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D clay : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pointing : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 wash : source_color;
uniform vec4 band : source_color;
uniform float height;
uniform float block;
uniform bool elbow;
uniform int frontage; // 0: concrete or lime, 1: fired brick, 2: vertical pilasters
uniform float wetness;
varying vec3 here;
varying vec3 bearing;
varying vec3 eye;

#include "res://shaders/tenement_bay.gdshaderinc"
#include "res://shaders/veranda_weave.gdshaderinc"

void vertex() {
	here=VERTEX;
	bearing=NORMAL;
	eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)-VERTEX;
}

float line_at(float d, float half_width, float pixel) {
	return (1.-smoothstep(half_width-pixel,half_width+pixel,abs(d)))*min(1.,1.26*half_width/pixel);
}

vec3 fittings(vec2 cell,vec2 at,vec2 dx,vec2 dy) {
	vec3 address=atlas_guard(at,abs(dx)+abs(dy),.012);
	vec2 uv=.25*(cell+address.xy);
	float rate=.25*address.z;
	vec3 sample_rgb=textureGrad(residents,uv,dx*rate,dy*rate).rgb;
	return OUTPUT_IS_SRGB ? sample_rgb*sample_rgb : sample_rgb;
}

// Register the two lights to the real steel mullion (+420 mm) and
// transom (+480 mm). Keep the parallax layer behind the photographed sash.
vec3 household_window(vec2 pane,vec2 half_glass,vec2 dx,vec2 dy,vec3 seed) {
	float pick=floor(seed.z*8.);
	vec2 cell=vec2(mod(pick,4.),floor(pick*.25));
	float rise=pick<4. ? .735 : .678;
	float x=pane.x-.42;
	float y=.48-pane.y;
	vec2 pitch=vec2(.325/(half_glass.x+(x<0. ? .42 : -.42)),y<0. ? .31 : (rise-.326)/1.42);
	vec2 uv=vec2(.5,.326)+vec2(x,y)*pitch;
	vec2 rate=pitch*vec2(1.,-1.);
	return fittings(cell,uv,dx*rate,dy*rate);
}

bool loggia(vec2 centre,bool side) {
	float choice=block+round(bearing.x+2.*bearing.z);
	if (!elbow) return side && abs(centre.y-(5.5+6.*mod(choice,2.)))<.1;
	if ((side && abs(centre.x-9.)<.2) || (!side && bearing.z<0.)) return false;
	float bay=side ? centre.y-(bearing.x>0. ? -7.5 : 4.5) : centre.x-1.5;
	return mod(round(bay/6.),3.)==mod(choice,3.);
}

// The recessed doors are on the west elevation, not at each end of a
// building. Preserve the atlas on the two jambs and the head as well.
vec3 entry(vec3 original,vec2 local,vec2 px,float half_w,float grain) {
	float edge=half_w-abs(local.x);
	float casing=1.-smoothstep(.048,.113,edge);
	float arch=1.-smoothstep(.006,.249,2.4-local.y);
	float seam=line_at(local.x,.011,px.x);
	float kick=1.-smoothstep(.074,.13,local.y);
	float plate=fill(local-vec2(.128,1.102),vec2(.043,.159),px);
	float handle=fill(local-vec2(.128,1.115),vec2(.019,.113),px);
	vec3 leaf=original*(.96+grain*.49);
	leaf=mix(leaf,vec3(.079,.093,.082),max(casing,kick)*.78);
	leaf*=1.-.52*arch-.29*seam;
	leaf=mix(leaf,vec3(.062,.067,.066),plate);
	return mix(leaf,vec3(.46,.318,.141),handle);
}

// Project just the contact, not a second image of the appliance. Use
// the same integer key, return exclusion and offsets as tenement_roof.
float contact_at(vec2 pane,vec2 px,bool side) {
	vec2 centre=here.xz-(side ? vec2(0.,pane.x) : vec2(pane.x,0.));
	if(elbow && abs(centre.x-9.)<1.6 && abs(centre.y)<1.6) return 0.;
	if(loggia(centre,side)) return .36*fill(pane+vec2(0.,.613),vec2(1.324,1.805),px+.216);
	float key=dot(centre,vec2(9.1,5.2))+block*18.13+floor(here.y*.25)*7.;
	float r=mod(floor(key+.5),17.);
	if(r<6.) {
		vec2 duct=pane-vec2(r<3. ? .28 : -.25,-1.625);
		return .39*fill(duct,vec2(.599,.414),px+.14);
	}
	if(r==6. || r==9. || r==10. || r==12.) {
		return .34*fill(pane-vec2(.037,1.047),vec2(1.114,.13),px+.11);
	}
	return 0.;
}

void fragment() {
	bool side=abs(bearing.x)>.7;
	bool facing=abs(bearing.y)<.1;
	float span=side ? here.z : here.x;
	vec2 wall=vec2(span,here.y);
	vec2 px=clamp(fwidth(wall)*.55,vec2(.001),vec2(.29));
	vec2 dx=dFdx(wall);
	vec2 dy=dFdy(wall);
	vec2 ux=dFdx(UV);
	vec2 uy=dFdy(UV);
	float d=length(VERTEX);
	float detail=1.-smoothstep(30.,69.,d);
	float close_up=(1.-smoothstep(12.,37.,d))*(1.-smoothstep(.025,.093,max(px.x,px.y)));
	float top=height-here.y;
	float h=mod(here.y,4.);
	float door_x=here.z-(elbow ? 7.5 : 8.5);
	float door_w=elbow ? 1.05 : .75;
	bool door=here.x<.13 && abs(door_x)<door_w+.002 && here.y<2.402;
	bool end_wall=!elbow && !side;
	vec3 seed;
	bool window;
	vec2 pane=locate_bay(here,bearing,elbow,block,seed,window);
	if(here.y<4. && (end_wall || (!elbow && here.x<.15 && abs(door_x)<1.5))) window=false;
	vec3 wall_tint=OUTPUT_IS_SRGB ? wash.rgb*wash.rgb : wash.rgb;
	vec3 trim=OUTPUT_IS_SRGB ? band.rgb*band.rgb : band.rgb;
	float washout=0.;
	float runoff=0.;
	float rough=.855;
	if (detail>0.) {
		vec2 scale=vec2(.153,-.098);
		vec3 surface=textureGrad(lime,(wall+block*3.2)*scale,dx*scale,dy*scale).rgb;
		if(OUTPUT_IS_SRGB) surface*=surface;
		washout=(surface.g-.49)*detail;
		if(close_up>0.) {
			scale=vec2(1.29,-.181);
			vec3 stain=textureGrad(lime,(wall+block)*scale,dx*scale,dy*scale).rgb;
			if(OUTPUT_IS_SRGB) stain*=stain;
			runoff=(stain.r-.424)*close_up;
		}
	}
	// The full-height stair jacket on a square return reads through the
	// haze. Vertical blocks keep their distinct tall, narrow piers.
	float w=elbow ? 1.02 : .83;
	float lower=1.-smoothstep(3.58,3.92,here.y);
	float jacket=end_wall ? 1.-smoothstep(1.49,1.66,abs(pane.x)) : 0.;
	float pier=frontage==2 ? 1.-smoothstep(1.312,1.427,abs(pane.x)) : 0.;
	float slab=1.-smoothstep(.097,.195,abs(h-3.812));
	float foot=1.-smoothstep(.736-px.y,.736+px.y,here.y);
	float splash=1.-smoothstep(.082,.62,here.y+.79*washout+runoff);
	float crown=1.-smoothstep(.222,.436,top);
	vec3 paint=wall_tint;
	if(frontage!=1 && facing && detail>0.) {
		float slips=max(lower,max(pier,jacket));
		if(slips>0.) paint*=mix(vec3(1.),fired_clay(wall,dx,dy).rgb*vec3(1.825,1.96,2.18),slips*detail*.88);
	}
	if(frontage==1) {
		vec3 brick=vec3(.286,.139,.085);
		if(detail>0.) {
			vec2 repeat_m=vec2(2.50,2.556);
			vec2 uv=wall/repeat_m+vec2(block*.31,0.);
			vec3 raw=textureGrad(clay,uv,dx/repeat_m,dy/repeat_m).rgb;
			if (OUTPUT_IS_SRGB) raw*=raw;
			brick=mix(brick,raw*vec3(.93,1.08,1.23)+.027,detail);
			if(close_up>0. && facing) {
				vec3 mortar=textureGrad(pointing,uv,dx/repeat_m,dy/repeat_m).rgb;
				vec3 along=side ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
				vec3 slope=along*(mortar.r*2.-1.)+vec3(0.,mortar.g*2.-1.,0.);
				float relief=close_up*(1.-max(max(foot,jacket),slab));
				if(window && abs(pane.x)<w+.106 && abs(pane.y)<1.107) relief=0.;
				if(door) relief=0.;
				NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*slope*.68*relief);
			}
		}
		paint=mix(brick,wall_tint,jacket*.89);
	}
	paint=mix(paint,trim,.44*pier+.26*jacket);
	paint=mix(paint,wall_tint*.73,lower*.28);
	paint=mix(paint,trim,max(.63*slab,crown));
	paint=mix(paint,trim*.72,foot);
	paint*=.964+.96*washout+.38*runoff;
	paint*=1.-.23*slab-.17*crown;
	if(close_up>0.) {
		// Bush-hammered plinth, top drip, lime panel returns. Don't
		// emboss every brick with an unrelated concrete joint grid.
		vec2 joint=abs(fract(wall/vec2(.84,.366)+.5)-.5)*vec2(.84,.366);
		float score=max(line_at(joint.x,.005,px.x),line_at(joint.y,.004,px.y));
		float coping=line_at(here.y-.761,.036,px.y);
		float groove=frontage==1 ? 0. : line_at(abs(pane.x)-(elbow ? 1.51 : 1.486),.008,px.x);
		paint*=1.-close_up*(.32*score*foot+.38*groove+.23*coping);
		paint+=vec3(.086,.078,.057)*line_at(here.y-.794,.009,px.y)*close_up;
	}
	float water=wetness*clamp(.52+.33*lower+.17*splash+washout+runoff,0.,1.);
	paint*=mix(vec3(1.),vec3(.55,.65,.58),splash);
	paint*=1.-.234*water;
	rough-=.198*water;
	if(!facing || door) {
		vec3 original=textureGrad(atlas,UV,ux,uy).rgb;
		if(OUTPUT_IS_SRGB) original*=original;
		if(door && bearing.x<-.7 && here.x>.071) {
			// The recessed leaf takes the enamel grille; retain the lintel,
			// real depth and returns cut into each of the original meshes.
			vec2 rate=vec2(.291/door_w,-.328);
			vec2 at=vec2(.5,.949)+vec2(door_x,here.y)*rate;
			original=mix(original,fittings(vec2(2.,3.),at,dx*rate,dy*rate),.92);
		}
		paint=door ? entry(original,vec2(door_x,here.y),px,door_w,washout+runoff) : original*.76;
		paint*=1.-.18*water;
	} else if(end_wall && !window && here.y>4. && top>.95) {
		// Small frosted bathroom vents and a continuous soil pipe at each
		// gable end. Keep the pavement and T18's actual service boxes clear.
		float offset=span<8.5 ? span-1.24 : 15.98-span;
		vec2 uv=vec2(.682-offset/3.73,1.-h*.25);
		vec2 rate=vec2((span<8.5 ? -1. : 1.)/3.73,-.25);
		float pipe=1.-smoothstep(.048,.076,abs(uv.x-.682));
		float vent=fill(uv-vec2(.394,.281),vec2(.214,.207),px*abs(rate)+.019);
		float shape=max(pipe,vent);
		if(shape>.001) {
			vec3 trim_vent=fittings(vec2(1.,3.),uv,dx*rate,dy*rate);
			paint=mix(paint,trim_vent*(1.-.209*water),shape);
		}
	} else if(window && top>.94) {
		// Shaded lintel, angled plaster cheek, steel bead. The actual sill
		// disappears into this projection when the viewer crosses the street.
		vec2 half_glass=vec2(w-.072,.94);
		float lip=fill(pane-vec2(.066,-.112),vec2(w+.178,1.195),px+.035);
		float rim=fill(pane,vec2(w+.106,1.106),px);
		float inset=fill(pane,vec2(w,1.018),px);
		float glass=fill(pane,half_glass,px);
		float under=fill(pane+vec2(0.,1.142),vec2(w+.149,.064),px);
		float tail=1.-smoothstep(.011,.119,abs(abs(pane.x)-w-.061+.16*runoff));
		float streak=tail*(1.-smoothstep(.0,1.29,abs(pane.y+1.19)))*step(pane.y,-1.12);
		paint*=1.-.41*lip-streak*(.071+.177*seed.z+.57*runoff)*detail;
		if(detail>0. && here.y>4. && abs(pane.y)>.87) paint*=1.-detail*contact_at(pane,px,side);
		vec3 frame=mix(vec3(.127,.157,.142),vec3(.337,.336,.282),seed.y);
		vec3 stone=vec3(.47,.431,.352)*(1.+washout-.172*water);
		paint=mix(paint,stone*(.83+.13*step(0.,pane.y)),max(rim,under));
		paint=mix(paint,vec3(.028,.042,.038),inset);
		if(glass>.001) {
			vec3 gaze=normalize(eye);
			float sky=smoothstep(-.085,.425,-gaze.y);
			float reflectance=1.-abs(dot(bearing,gaze));
			vec3 tint=mix(vec3(.028,.047,.059),vec3(.096,.155,.197),sky);
			vec3 room=tint*(.661+.641*seed.x);
			if(detail>0.) {
				bool reserved=block==8. && bearing.z<-.7 && here.z< -8. && abs(here.x-16.5)<1.4 && abs(here.y-10.38)<1.2;
				vec2 ray=room_ray(gaze,bearing,detail);
				vec2 inside=pane-ray*.165;
				float blind=drape(inside,seed);
				vec3 cloth=mix(vec3(.325,.231,.164),vec3(.24,.313,.336),seed.z);
				vec3 drapes=cloth*pleat_at(inside,px);
				float open=fill(pane-ray*.089,half_glass,px);
				vec3 chamber=mix(room*.66,drapes,blind*.74)*(.58+.42*smoothstep(-.97,.88,pane.y));
				if(!reserved) {
					vec3 lived=household_window(pane,half_glass,dx,dy,seed);
					chamber=mix(chamber,lived,.793-.197*blind);
				}
				chamber=mix(vec3(.098,.103,.093),chamber,open);
				vec3 reflection=tint*(1.02+.67*sky+.21*wetness);
				chamber=mix(chamber,reflection,.167+.5*reflectance*reflectance);
				room=mix(room,chamber,detail);
			}
			float divider=sash_at(pane,px);
			paint=mix(paint,mix(room,frame,divider),glass);
			rough=mix(rough,.31+.121*(1.-detail)-.065*wetness,glass*(1.-divider));
		}
	}
	if(block>17.5 && bearing.z<-.7 && here.z<.2 && here.y<4. && detail>0.) {
		// Contact below the actual discharge boxes and lines in the
		// service lane, rather than four new real-time shadow casters.
		vec2 vent=wall-(span<7. ? vec2(3.1,1.64) : vec2(11.19,1.82));
		float apron=fill(vent+vec2(0.,.063),vec2(.414,.592),px+.052);
		float vertical=min(min(abs(span-1.24),abs(span-8.73)),abs(span-15.98));
		float drop=1.-smoothstep(.036,.176,vertical);
		float conduit=fill(wall-vec2(9.44,2.98),vec2(3.81,.113),px+.073);
		float scale=step(.41,-vent.y)*(1.-smoothstep(.024,.108,abs(abs(vent.x)-.322)));
		paint*=1.-detail*(.53*apron+.31*drop+.26*conduit+.165*scale);
	}
	paint=clamp(paint,vec3(.009),vec3(.91));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(paint) : paint;
	ROUGHNESS=rough;
	SPECULAR=.285;
}
