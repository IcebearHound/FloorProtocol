shader_type spatial;
render_mode unshaded, fog_disabled, cull_front;
#include "res://shaders/seventh_fold.gdshaderinc"

varying vec3 sight;
uniform sampler2D plaster : filter_linear_mipmap, repeat_enable;
uniform float loose = 0.;

void vertex() {
	sight = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 d = normalize(sight);
	// Sample the same direction on every face. No cube seams as the roof
	// comes apart, including if the resident watches the last ridge go up.
	vec2 slide = vec2(seconds*.012,seconds*.006);
	vec2 smoke = vec2(d.x*.83+.41*d.z,d.y+.24*d.z);
	vec3 cloud = texture(plaster,smoke*.61+slide).rgb;
	float haze = texture(plaster,d.zy*1.67-d.xy*.81-slide*1.24).g;
	float loom = .74+.48*haze+.33*cloud.g;
	float height = max(0.,1.-abs(d.y)*1.29);
	vec3 sky = vapour()*(.09+.76*height*height)*loom;
	vec3 star = normalize(vec3(.39,.43,-1.));
	if (night==3) { star = normalize(vec3(-.57,.42,-1.)); }
	if (night==4) { star = normalize(vec3(.18,1.,-.34)); }
	float r = length(d-star);
	float edge = max(fwidth(r),.001);
	float disk = 1.-smoothstep(.157-edge,.157+edge,r);
	float halo = exp(-4.4*r);
	vec3 moon = night==3 ? vec3(.79,.943,1.) : lantern_fire();
	sky += moon*halo*(.36+.17*haze);
	sky = mix(sky,moon*(.64+.49*cloud.r+.09*haze),disk);
	// What looked like the lamp over the stage is the mouth of a well.
	if (night==4) {
		float shadow = 1.-smoothstep(.125-edge,.125+edge,length(d-star+vec3(.047*(1.-loose),0.,0.)));
		sky *= 1.-shadow*.958;
	}
	float seam = sin(d.x*137.+d.z*83.+sin(d.x*19.));
	sky += moon*.074*max(0.,seam)*halo*smoothstep(.1,.8,d.y);
	sky *= .67+.33*opening+.39*shock;
	ALBEDO = OUTPUT_IS_SRGB ? sky : pow(max(sky,vec3(.0)),vec3(2.2));
}
