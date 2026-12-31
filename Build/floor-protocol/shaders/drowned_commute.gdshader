shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
#include "res://shaders/commute_window.gdshaderinc"
uniform sampler2D oxidation : source_color, repeat_enable, filter_linear_mipmap;

// In metres, behind the flood mark on the flank of the footbridge.
// Two distant ranks and the far windows. The nearest passengers are meshes.
// Only drawn on the two faces of the old conduit.
varying vec3 camera;
varying vec3 face;
uniform vec3 wall_origin;

float salt(vec2 s) {
	vec3 p=fract(s.xyx*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
vec3 silhouettes(vec2 p,float size,float variation,float t,vec3 light) {
	vec2 q=p/size;
	q.x+=.041*sin(t*1.7+variation*54.);
	q.y+=.095*variation+.017*sin(t*2.3+variation*11.);
	float width=.31+.064*variation;
	float place=floor(q.x/width+.5);
	float id=salt(vec2(place,variation));
	q.x-=place*width;
	q.y-=1.54-.31*id+variation*.193;
	q.y+=.013*sin(t*1.7+id*16.);
	float incline=(id-.5)*.67+.123*sin(id*22.+t);
	q.x+=incline*max(q.y,-.01)*.54;
	float chin=oval(q+vec2(.003,.044),vec2(.082,.107));
	float neck=stroke(q.x,.054)*stroke(q.y+.168,.117);
	float head=oval(q,vec2(.104+id*.016,.139));
	float dome=max(head,chin);
	float shoulder=oval(q+vec2(0.,.44),vec2(.206,.245));
	float shade=max(max(neck,dome),max(shoulder,step(q.y,-.39)));
	light=mix(light,vec3(.007,.014,.016)+vec3(.031,.055,.053)*variation,shade);
	return light;
}
void vertex() {
	vec3 axes=vec3(inward,1.,inward);
	camera=(CAMERA_POSITION_WORLD-wall_origin)*axes;
	face=((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-wall_origin)*axes;
}
void fragment() {
	vec2 p=face.xy;
	if (abs(face.z)>.008 || camera.z<.01 || abs(p.x)>4.4 || p.y>2.45 || p.y<.19) { discard; }
	float t=carriage.x;
	float joint_mask=grout(p);
	float seep=texture(oxidation,p*vec2(.357,.226)).g;
	float tide=tide_line(p)+.29*(seep-.4);
	float fog=1.-smoothstep(2.47,3.99,abs(p.x)+.65*(seep-.45));
	fog*=smoothstep(.0,.47,tide-p.y)*smoothstep(.19,.93,p.y);
	if (fog<.003) { discard; }
	vec2 d=p-camera.xy;
	vec2 slant=clamp(d/max(.35,abs(camera.z)),vec2(-3.),vec2(3.));
	vec2 q,glass,pane_size;
	float hole,seam;
	parting(p,q,glass,pane_size,hole,seam);
	float half_panel=pane_size.x+.099;
	float seal=enamel(glass,pane_size+vec2(.042),.094);
	float window=enamel(glass,pane_size,.066);
	float side=abs(glass.x);
	float joint=stroke(side-half_panel,.009);
	float step_lip=stroke(side-half_panel+.012,.003);
	float border=stroke(p.y-1.98,.007);
	float trim=stroke(p.y-.74,.009);
	float roof=smoothstep(2.018,2.179,p.y);
	float age=texture(oxidation,q*vec2(.487,.625)).g;
	if (!OUTPUT_IS_SRGB) { age=sqrt(max(age,.0)); }
	float light=.68+.17*cos(p.x*1.93+carriage.y*.31)+.15*clamp(age*1.57,0.,1.);
	vec3 midnight=vec3(.008,.014,.016);
	vec3 paint=mix(vec3(.023,.046,.085),vec3(.31,.285,.204),smoothstep(.71,.72,q.y));
	paint=mix(paint,vec3(.34,.077,.024),stroke(q.y-.63,.036));
	paint+=vec3(.33,.205,.081)*stroke(q.y-.568,.008);
	paint=mix(paint,vec3(.049,.068,.096),roof*.91);
	paint*=light*(.72+.433*age);
	paint*=1.-.29*smoothstep(.42,.78,1.-age)*(1.-smoothstep(.29,.89,p.y));
	// Corrugated lower kick plates, their bevels and flat steel screws.
	float kick=smoothstep(.247,.28,p.y)*(1.-smoothstep(.455,.481,p.y));
	float flute=fract((p.y-.253)*14.);
	paint*=1.-.45*kick*stroke(flute-.391,.17);
	paint+=vec3(.069,.072,.057)*kick*stroke(flute-.672,.051);
	paint=mix(paint,midnight,joint);
	paint+=vec3(.072,.085,.074)*(border+trim+step_lip);
	paint=mix(paint,midnight,seal);
	float edging=enamel(glass,pane_size+vec2(.028),.082)-enamel(glass,pane_size+vec2(.017),.073);
	paint+=vec3(.179,.142,.091)*max(.0,edging)*(.68-.59*glass.y);
	float rivets=oval(vec2(mod(q.x,.175)-.0875,p.y-.512),vec2(.008,.008));
	paint*=1.-rivets*.73;
	if(window>.0 || hole>0.) {
		vec4 dew=condensate(q,t);
		float flow=(1.-hole)*(dew.w+.41*(dew.x-.4));
		// The leaves slide to the sides, but the people behind the
		// opening must not split in half and travel with them.
		vec2 along=p-vec2(carriage.y,vibration())+vec2(.006*flow,.002*(dew.x-.42)*(1.-hole));
		vec2 far_wall=along+slant*1.72;
		float light_box=enamel(vec2(mod(far_wall.x,1.4)-.7,far_wall.y-1.44),vec2(.602,.64),.04);
		vec3 car=mix(vec3(.029,.058,.111),vec3(.381,.211,.092),.52+.21*sin(t*1.13+floor(q.x)*.424));
		car*=.55+light_box*.49;
		float strip_y=along.y+slant.y*.46-1.934;
		float tube=stroke(strip_y,.017)*(1.-stroke(mod(along.x+slant.x*.46,1.952)-.976,.067));
		car+=vec3(.67,.573,.382)*tube+vec3(.129,.096,.071)/(1.+strip_y*strip_y*54.);
		car=silhouettes(along+.69*slant,.92,.84,t,car);
		car=silhouettes(along+.27*slant,1.0,.59,t+.77,car);
		float bar=mod(along.x+slant.x*.136,.85)-.425;
		car=mix(car,vec3(.17,.15,.087),stroke(bar,.017));
		car+=vec3(.38,.26,.12)*stroke(bar-.011,.002);
		car=condensation(car,p,glass,pane_size,slant,hole,dew,flow);
		paint=mix(paint,car,max(hole,window));
	}
	float dot_x=mod(q.x+.15,3.5)-1.75;
	float sign_light=enamel(vec2(dot_x,q.y-2.061),vec2(.23,.043),.018);
	paint+=vec3(.985,.32,.056)*sign_light*(.64+.24*cos(q.x*314.));
	paint=mix(paint,midnight,stroke(seam,.017)*smoothstep(.61,.97,carriage.w));
	paint+=vec3(.28,.15,.068)*stroke(seam-.027,.006)*carriage.w;
	paint*=smoothstep(.0,.42,p.y)*(.86+aperture.z*.137);
	paint*=.94+.06*sin(t*5.1+floor(p.x*2.));
	paint=mix(paint,vec3(.003,.007,.009),smoothstep(2.149,2.31,p.y));
	ALPHA=fog*(.68+.23*max(window,hole))*(1.-.86*joint_mask);
	ALBEDO=OUTPUT_IS_SRGB?pow(max(paint,vec3(0.)),vec3(.52)):paint;
}
