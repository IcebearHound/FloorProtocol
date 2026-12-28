shader_type canvas_item;
render_mode unshaded;
// Condensation around a dry centre. Distort only the private image,
// never a teammate's HUD, camera feed, or the pause menu behind it.
uniform float age;
uniform float squeeze;
uniform float blood;
uniform float opacity=1.0;
float grit(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec2 p=UV*2.0-1.0;
	float k=dot(p,p);
	float r=length(p);
	float scratch=grit(vec2(floor(UV.x*683.0),floor(UV.y*4.7+age)));
	vec2 warped=UV-p*k*.016*squeeze;
	float ripple=sin(p.y*92.0+age*31.0)+sin(p.y*143.0-age*11.0);
	vec2 offset=p*(.00078+.0048*squeeze)*min(k,1.0);
	warped.x+=ripple*k*squeeze*.0006;
	vec3 rgb=texture(TEXTURE,warped).rgb;
	rgb.r=texture(TEXTURE,warped+offset).r;
	rgb.b=texture(TEXTURE,warped-offset).b;
	float grain=grit(floor(UV*vec2(1170.,725.))+floor(age*27.));
	rgb*=1.0-.92*smoothstep(.52,1.42,r);
	float edge=smoothstep(.57,1.44,r+scratch*.06);
	rgb+=blood*vec3(.29,.023,.012)*edge*(1.0-edge)*2.0;
	rgb+=(grain-.46)*(.02+.026*squeeze)+.009*scratch*edge;
	COLOR=vec4(rgb,opacity);
}
