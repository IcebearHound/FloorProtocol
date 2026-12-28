shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 origin;
uniform vec3 bearing;
uniform float ascent;
uniform float strength;
uniform float pull;
uniform sampler2D exposed : filter_nearest,repeat_disable;
uniform bool roof_mask;
varying float opacity;
varying float ember;
void vertex(){
	vec4 seed=INSTANCE_CUSTOM;
	vec3 eye=CAMERA_POSITION_WORLD-origin;
	float progress=fract(seed.y+ascent*(.23+seed.w*.29));
	float tall=progress*(.76+.24*progress);
	vec2 radial=seed.xz*vec2(26.);
	radial+=bearing.xz*(3.8*tall*tall);
	vec2 span=mod(radial-eye.xz+13.,26.)-13.;
	vec3 center=vec3(span.x,tall*15.6+.12-eye.y,span.y);
	float distance_to_eye=length(center);
	float clear=1.;
	if(roof_mask) clear=step(.1,textureLod(exposed,(center.xz+eye.xz)/vec2(420.,300.)+.5,0.).r);
	opacity=clear*smoothstep(.69,1.88,distance_to_eye)*(1.-smoothstep(8.,13.,distance_to_eye));
	opacity*=strength*(.14+.34*seed.w+.17*pull);
	ember=step(.945,seed.x);
	vec3 rise=normalize(vec3(bearing.x*tall*.37,1.,bearing.z*tall*.37));
	float width=max(.006,distance_to_eye*.00285);
	vec3 corner=INV_VIEW_MATRIX[0].xyz*width*VERTEX.x;
	corner+=rise*(.18+.16*seed.w+.36*pull)*VERTEX.y;
	POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*(center+corner),1.);
	if(opacity<.01) POSITION=vec4(-2.,-2.,.0,1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	ALBEDO=mix(vec3(.59,.84,.81),vec3(.931,.253,.096),ember);
	ALPHA=opacity*(1.-abs(p.x))*(1.-p.y*p.y)*(.64-.42*p.y)*(OUTPUT_IS_SRGB ? 2. : 1.);
}
