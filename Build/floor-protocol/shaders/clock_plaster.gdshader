shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
#include "res://shaders/clock_shadow.gdshaderinc"

// A second receiver behind the case. Coordinates are measured from the
// axle, NOT the camera. Penumbra sharpens as the fingers near the wall.
uniform vec3 touch;
uniform float pressure;
uniform bool on_rim=false;
varying vec2 wall;

void vertex() {
	wall=on_rim ? VERTEX.xz*vec2(1.,-1.) : VERTEX.xy+vec2(0.,.516);
}

void fragment() {
	vec2 p=(wall+vec2(-.018,.031)*float(!on_rim))/.228;
	vec2 q=p*vec2(touch.z,1.)-vec2(.29,1.18)*(1.-touch.x);
	float high=max(0.,q.y);
	float blur=.051+.066*high+.18*(1.-touch.x);
	float hand=reach(q,touch.y);
	// The arm disappears into a wide, uneven sleeve at the ceiling.
	vec2 elbow=vec2(-.97+.31*touch.y,3.27);
	float sleeve=taper(q,vec2(-.415,1.58),elbow,.226,.431);
	sleeve=min(sleeve,taper(q,elbow,vec2(-.56,6.14),.425,.881));
	sleeve+=.019*sin(q.y*37.+sin(q.y*13.)*2.7);
	float d=min(hand,sleeve);
	float umbra=1.-smoothstep(-blur,blur,d);
	float edge=(1.-smoothstep(.43,.532,abs(wall.x)))*(1.-smoothstep(1.16,1.21,wall.y));
	ALBEDO=OUTPUT_IS_SRGB ? vec3(.037,.058,.07) : vec3(.002,.004,.006);
	ALPHA=umbra*pressure*edge*(.762-.048*high);
}
