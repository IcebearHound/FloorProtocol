shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;
#include "res://shaders/behind_glass.gdshaderinc"
#include "res://shaders/salt_skin.gdshaderinc"

uniform vec2 extent;
uniform vec4 call;

void vertex() {
	vec3 eye=transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
	eye.y+=extent.y;
	finish_id=round(UV2.y*32.);
	vec3 form=VERTEX;
	millimetres=form*1000.;
	float t=call.x;
	float near_face=1.-smoothstep(.19,4.,call.z);
	float lift=.236+.137*sin(t*2.74)+.36*call.w+.213*near_face;
	vec3 travel=(vec3(UV,UV2.x)-vec3(.5))*.512;
	form+=travel*lift;
	float nod=smoothstep(1.384,1.587,form.y);
	form.x+=sin(t*1.69)*.025+nod*(sin(t*2.2)*.012+call.w*.018);
	form.y+=nod*.009*cos(t*2.08);
	form.z+=.012*sin(t*2.38)*smoothstep(.121,1.181,form.y);
	modelling_normal=NORMAL;
	float thickness=.026+.079*clamp(form.z,-.25,.263);
	form.z=min(-.023,form.z-call.z);
	pane_observer=eye;
	glance=eye-form;
	crossing=intercept(form,eye);
	VERTEX=through_pane(crossing,eye,thickness);
	VERTEX.y-=extent.y;
}

void fragment() {
	vec2 centre=crossing-vec2(.0,extent.y);
	vec2 rim=extent-abs(centre);
	float reveal=call.y*1.061-max(abs(centre.x/extent.x),abs(centre.y/extent.y));
	if (pane_observer.z<.02 || min(rim.x,rim.y)<.0 || reveal<.0) { discard; }
	float px=max(length(dFdx(millimetres)),length(dFdy(millimetres)));
	float small=1.-smoothstep(.618,3.2,px);
	float dust=salt_cloud(millimetres*.111);
	float pore=small*salt_cloud(millimetres*1.32);
	vec3 ink=COLOR.rgb;
	if (finish_id<.5) { ink=salt_tone(ink,millimetres,dust,pore,small); }
	vec3 lamp=normalize(vec3(.57+.16*call.w,.55,.714));
	vec3 colour=wax_light(ink,lamp,vec3(.993,.463,.157),dust+pore);
	colour*=vec3(1.,.868,.715)*(.915+.069*sin(call.x*16.)+.169*call.w);
	colour+=ink*.143*(1.-smoothstep(.3,2.7,call.z));
	colour=mix(colour,vec3(.119,.017,.008),smoothstep(1.,14.,call.z)*.37);
	colour*=smoothstep(.0,.018,min(rim.x,rim.y))*smoothstep(.0,.035,reveal);
	ALBEDO=OUTPUT_IS_SRGB?pow(max(colour,vec3(0.)),vec3(.52)):colour;
}
