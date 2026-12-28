shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float roll;
uniform float pull;

void fragment(){
	float y=fract(UV.y*1.61-roll);
	float x=UV.x;
	float tooth=floor(y*34.);
	float ink=step(.45,fract(sin(8.31*tooth)*313.44));
	float bleed=smoothstep(.012,.042,fwidth(UV.y));
	float barcode=mix(ink,.58,bleed);
	float stamp=1.-smoothstep(.12,.14,abs(y-.78));
	float border=step(.43,abs(x-.5));
	float type=step(.12,y)*step(y,.46)*step(abs(.55-x),.32)*barcode;
	type+=step(.52,y)*step(y,.92)*step(.09,fract(y*14.))*step(fract(y*14.),.36)*step(x,.61)*step(.19,x);
	float ring=length(vec2(x-.71,(y-.78)*4.6));
	float seal=1.-smoothstep(.018,.039,abs(ring-.19));
	vec3 label=mix(vec3(.61,.55,.414),vec3(.047,.025,.022),min(type,1.));
	vec3 print_ink=mix(vec3(.36,.017,.008),vec3(1.28,.054,.012),pull);
	label=mix(label,print_ink,clamp(stamp*seal+border,0.,1.));
	ALBEDO=label*(.46+.54*abs(dot(NORMAL,VIEW)));
}
