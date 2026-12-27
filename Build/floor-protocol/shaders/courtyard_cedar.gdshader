shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 foot;
uniform float meter;
uniform int cultivar = 0;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wash : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 pos;
varying vec3 facing;
varying vec3 needle;
varying vec3 normal;
varying float offset;

void vertex() {
	pos=(VERTEX-foot)/meter;
	facing=abs(NORMAL);
	if (cultivar==1) {
		pos=vec3(pos.x,pos.z,-pos.y);
		facing=facing.xzy;
	}
	offset=dot(MODEL_MATRIX[3].xz,vec2(.37,.219));
	float pulse=.69*sin(offset+TIME*1.318)+.31*sin(offset*1.89+TIME*3.29);
	float flutter=sin(dot(pos,vec3(-4.37,2.782,.08))+offset+TIME*4.3);
	float tip=COLOR.b;
	vec3 drift=meter*tip*(vec3(.046,0.,-.017)*pulse+vec3(.009,.005,.008)*tip*flutter);
	VERTEX+=cultivar==1 ? vec3(drift.x,-drift.z,drift.y) : drift;
	float summer=.5+.5*sin(2.57*offset);
	vec3 dark=mix(vec3(.014,.032,.023),vec3(.094,.156,.065),summer*.24);
	vec3 light=mix(vec3(.122,.224,.129),vec3(.218,.226,.076),COLOR.g*.59+summer*.31);
	needle=mix(dark,light,COLOR.r*COLOR.r);
	// Warm a few of last year's inner shoots without tinting the entire tree.
	needle=mix(needle,vec3(.176,.084,.033),smoothstep(.89,1.,COLOR.g)*(1.-COLOR.r));
	if (cultivar>0) {
		vec3 shade=vec3(.015,.029,.012);
		vec3 vivid=cultivar==1 ? vec3(.191,.235,.069) : (cultivar==2 ? vec3(.125,.203,.057) : vec3(.139,.196,.099));
		float season=COLOR.g*.54+summer*.46;
		vivid=mix(vivid,vec3(.316,.172,.049),.73*smoothstep(.72,.926,season));
		needle=mix(shade,vivid,COLOR.r*COLOR.r);
		if (COLOR.a>.52 && COLOR.a<.82) {
			needle=mix(vec3(.38,.297,.13),vec3(.91,.872,.715),COLOR.r);
		}
	}
	normal=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	float window=1.-smoothstep(.1,.94,fwidth(UV.x));
	vec3 paint;
	if (COLOR.a<.5) {
		vec3 w=pow(facing,vec3(4.));
		w/=max(dot(w,vec3(1.)),.0001);
		vec3 p=pos*vec3(1.34,.976,1.34)+fract(offset);
		vec3 wood=texture(bark,p.zy).rgb*w.x+texture(bark,p.xz).rgb*w.y+texture(bark,p.xy).rgb*w.z;
		vec2 joint=vec2(p.x+p.z,p.y);
		vec3 fibre=texture(grain,joint.yx*vec2(.47,2.7)).rgb;
		vec3 lime=texture(wash,joint*.953).rgb;
		if (OUTPUT_IS_SRGB) { wood*=wood; fibre*=fibre; lime*=lime; }
		float ridges=smoothstep(.044,.188,wood.g+fibre.r*.54);
		float collar=pos.y-.974-.082*sin(offset)-.012*sin(p.z*12.+p.x*21.)-.056*(ridges-.5);
		float edge=max(.014,fwidth(collar));
		float brush=1.-smoothstep(-edge,edge,collar);
		float moss=1.-smoothstep(.01,.37+fibre.r*.27,pos.y);
		vec3 trunk=wood*vec3(.83,.706,.66)*(.48+fibre.r*3.24);
		paint=mix(trunk,lime*(.26+wood.g+fibre.r*.86),brush*(.29+.69*ridges));
		paint=mix(paint,vec3(.028,.048,.021)*(.48+fibre.g),moss*.84);
	} else {
		float spine=1.-smoothstep(.014,.112,abs(UV.x));
		float veins=cultivar==0 ? 78. : (COLOR.a<.82 ? 4. : 31.);
		float vane=sin(UV.y*veins-abs(UV.x)*5.26);
		paint=needle*(1.+(.24*spine+.153*vane)*window);
	}
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	ALBEDO=OUTPUT_IS_SRGB ? .91*sqrt(paint) : paint;
	ROUGHNESS=mix(.86,.68,COLOR.a);
	SPECULAR=.27;
}
