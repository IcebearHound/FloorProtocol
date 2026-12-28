shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D marks : source_color, repeat_enable, filter_linear_mipmap;
uniform float wetness;
varying vec3 pos;
varying vec3 face0;
varying vec3 face1;

void vertex(){
	pos=VERTEX;
	vec4 sides=COLOR*2.-1.;
	face0=mat3(MODELVIEW_MATRIX)*vec3(sides.x,0.,sides.y);
	face1=mat3(MODELVIEW_MATRIX)*vec3(sides.z,0.,sides.w);
}

void fragment(){
	float top=UV2.x;
	float height=.406623-pos.y;
	// Continue the aggregate all the way around the arris. Neither
	// side of a stone should have a different joint from its cap.
	float course=.1*UV.y+mix(-height,height,UV.y);
	vec2 cut=vec2(UV.x,course);
	vec2 grain=vec2(cut.x,cut.y+.413)*1.76;
	vec3 stone=texture(lime,grain).rgb;
	vec3 pores=texture(marks,cut*vec2(3.73,2.67)).rgb;
	vec3 rust=texture(marks,vec2(UV.x*.773,pos.y*.297+.456)).rgb;
	if(OUTPUT_IS_SRGB){
		stone*=stone; pores*=pores; rust*=rust;
	}
	float value=dot(stone,vec3(.32,.54,.14));
	float broad=smoothstep(.228,.456,rust.r);
	float ribs=1.-smoothstep(.21,.367,pores.r);
	float age=fract(sin((floor(UV.x)+.51)*9.17)*722.31);
	float tooth=abs(fract(UV.x+.5)-.5);
	float fw=max(fwidth(UV.x),.00001);
	float radius=.0023+.0021*ribs+.0016*(1.-broad);
	float mortar=1.-smoothstep(max(.0,radius-fw*.45),radius+fw,tooth);
	float notch=1.-smoothstep(.0,.017+fw,tooth);
	float seen=1.-smoothstep(.014,.079,fw);
	float distance_edge=mix(height,min(UV.y,1.-UV.y)*.1,top);
	float rim=.0062+.004*ribs;
	float band=1.-smoothstep(.0008,rim,distance_edge);
	vec3 facing=mix(face0,face1,step(.5,UV.y));
	vec3 zenith=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	vec3 round_normal=normalize(facing+zenith);
	float spall=(1.-smoothstep(.156,.221,value))*(.31+.69*ribs);
	float damp=(1.-smoothstep(.147,.299+.061*broad,pos.y));
	float moss=clamp(damp*(.48+1.14*ribs)*(1.-.67*broad),0.,1.);
	float chalk=smoothstep(.41,.54,pores.g)*broad;
	vec3 base=stone*vec3(.579,.606,.667)*(.826+age*.312);
	base*=clamp(.69+pores.g,.78,1.25);
	base*=.722+.374*broad;
	base*=mix(vec3(1.),vec3(.62,.63,.55),damp);
	base=mix(base,vec3(.048,.055,.028),moss*.84);
	base=mix(base,vec3(.342,.335,.304),chalk*.24);
	base*=1.-.46*spall;
	base*=1.-seen*(.23*notch+.515*mortar);
	base*=1.+band*(.124-.19*ribs);
	float puddle=wetness*(.64+top*.21+.28*(1.-broad));
	base*=1.-puddle*.37;
	ALBEDO=OUTPUT_IS_SRGB ? .805*sqrt(max(vec3(0.),base)) : base;
	float relief=value*.0054+.0016*pores.r-.0031*spall-.0038*notch-.0029*mortar;
	vec3 dx=dFdx(VERTEX);
	vec3 dy=dFdy(VERTEX);
	vec3 n=cross(dy,NORMAL);
	vec3 m=cross(NORMAL,dx);
	float d=dot(dx,n);
	vec3 slope=(n*dFdx(relief)+m*dFdy(relief))/max(abs(d),.00000073);
	float near=1.-smoothstep(.004,.019,max(length(dx),length(dy)));
	NORMAL=normalize(mix(NORMAL,round_normal,band)-sign(d)*near*slope*(1.-.76*band));
	ROUGHNESS=clamp(.927-.175*value-.476*puddle+.07*spall,.33,.942);
	SPECULAR=.199+.164*puddle;
}
