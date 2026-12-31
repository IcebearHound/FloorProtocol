shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/commute_window.gdshaderinc"
#include "res://shaders/behind_glass.gdshaderinc"
#include "res://shaders/salt_skin.gdshaderinc"

varying float blink;

mat2 cant(float angle) {
	float c=cos(angle),s=sin(angle);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	// Every transform in this batch is identity. The same placement on
	// the carriage must be visible in the phone and the player's camera.
	vec3 eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
	float slot=INSTANCE_CUSTOM.x*20.;
	float seed=INSTANCE_CUSTOM.y;
	float sway=INSTANCE_CUSTOM.z-.5;
	float beat=INSTANCE_CUSTOM.w*6.283185;
	float t=carriage.x;
	float press=smoothstep(.27,.98,carriage.w);
	float nod=smoothstep(-.243,-.122,VERTEX.y);
	float movement=sin(beat+t*1.69);
	float angle=nod*(.46*sway+.133*movement-.117*press);
	float turn=nod*(.79*sway*(1.-.81*press)+.093*sin(beat*3.+t*1.34));
	float intake=.061+press*(.391+.242*sin(beat+t*2.31)+.15*seed);
	vec3 form=VERTEX+(vec3(UV,UV2.x)-vec3(.5))*.512*intake;
	millimetres=VERTEX*1000.;
	finish_id=round(UV2.y*32.);
	blink=smoothstep(.921,.995,sin(t*4.61+27.*seed));
	if (finish_id==6. || finish_id==7.) {
		vec2 centre=vec2(sign(form.x)*.038,.0659);
		form.xz=centre+cant(.123*cos(beat+t*1.46))*(form.xz-centre);
		form.y=mix(form.y,.024,blink*.91);
	} else if (finish_id==0.) {
		// Pull both edges of the lid over the cornea, leaving the
		// spectacles, nose and hair outside the fold.
		vec2 lid=(vec2(abs(form.x),form.y)-vec2(.038,.0252))/vec2(.02,.016);
		float close=blink*(1.-smoothstep(.73,1.56,length(lid)))*smoothstep(.045,.067,form.z);
		form.y=mix(form.y,.024,close);
		form.z+=.004*close;
	}
	form.x*=.92+.127*seed;
	form.xz=cant(turn)*form.xz;
	form.xy=cant(angle)*form.xy;
	vec3 normal=NORMAL;
	normal.xz=cant(turn)*normal.xz;
	normal.xy=cant(angle)*normal.xy;
	modelling_normal=normal;
	form.x+=mod(carriage.y+(slot-10.)/3.+3.5,7.)-3.5+.031*movement+.017*cos(beat);
	form.y+=1.593-.271*seed+vibration()+.014*sin(t*2.3+beat);
	form.z=min(-.015,form.z-.345+press*.198-.03*seed);
	pane_observer=eye;
	crossing=intercept(form,eye);
	glance=eye-form;
	// The projecting rim of a hat is still behind the physical door seal.
	float relief=.0018+.004*clamp(1.+form.z*1.61,.0,1.);
	VERTEX=through_pane(crossing,eye,relief);
}

void fragment() {
	vec2 p=crossing;
	if (pane_observer.z<.02 || abs(p.x)>3.01 || p.y<.0 || p.y>min(2.31,tide_line(p)-.17)) { discard; }
	float joint_mask=grout(p);
	if (joint_mask>.57) { discard; }
	vec2 q,glass,pane_size;
	float hole,seam;
	parting(p,q,glass,pane_size,hole,seam);
	if (max(hole,enamel(glass,pane_size,.066))<.5) { discard; }
	if (abs(seam)<.016 && carriage.w>.77) { discard; }
	float t=carriage.x;
	float press=smoothstep(.27,.98,carriage.w);
	float mottling=salt_cloud(millimetres*.071);
	vec3 lamp=normalize(vec3(.29+.36*cos(t*2.8),.61,.79));
	vec3 tint=wax_light(COLOR.rgb,lamp,vec3(.39,.82,.74),mottling);
	if (finish_id==6. || finish_id==7.) { tint*=1.-.923*blink; }
	vec3 dye=vec3(.66,.782,.726)*(.78+.053*aperture.z+.219*hole);
	vec3 shadow=vec3(.006,.014,.017)+.079*tint;
	vec3 car=mix(shadow,tint*dye,press);
	vec4 dew=condensate(q,t);
	float flow=(1.-hole)*(dew.w+.41*(dew.x-.4));
	vec2 slant=clamp((p-pane_observer.xy)/max(.35,pane_observer.z),vec2(-3.),vec2(3.));
	car=condensation(car,p,glass,pane_size,slant,hole,dew,flow);
	car*=smoothstep(.0,.42,p.y)*(.86+aperture.z*.137);
	car*=.94+.06*sin(t*5.1+floor(p.x*2.));
	car*=1.-.64*joint_mask;
	ALBEDO=OUTPUT_IS_SRGB?pow(max(car,vec3(0.)),vec3(.52)):car;
}
