shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Inlaid stoneware, washed concrete, checker plate and parquet. One plan
// coordinate system over all sixty clipped floor polygons. The border goes
// round the jambs, not across the route to the next room.
uniform sampler2D floorplate : repeat_disable, filter_linear_mipmap;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bevel : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deposit : repeat_enable, filter_linear_mipmap;
uniform sampler2D existing : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_detail : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int family;
// The intake is a second slab, not another sample of the basement plan.
uniform bool concourse = false;
uniform vec2 slab_center;
varying vec2 plan;

void vertex(){
	plan=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

float filament(float d, float radius, float aa){
	return 1.-smoothstep(radius-aa,radius+aa,abs(d));
}

float edge_to(vec2 p,vec2 a,vec2 b){
	return length(p-clamp(p,a,b));
}

// The two sleeping wings flank the kitchen yard. The other two returns
// turn around the reception bays, never across a threshold or an aisle.
float hall_edge(vec2 local){
	vec2 p=vec2(abs(local.x),local.y);
	float wing=local.x<0. ? 3.55 : 4.;
	float outer=local.x<0. ? 17.55 : 15.6;
	float south=local.x<0. ? 11. : 7.27;
	float d=edge_to(p,vec2(wing,-10.),vec2(15.6,-10.));
	d=min(d,edge_to(p,vec2(15.6,-10.),vec2(15.6,-2.)));
	d=min(d,edge_to(p,vec2(0.,-8.),vec2(wing,-8.)));
	d=min(d,edge_to(p,vec2(wing,-10.),vec2(wing,-2.)));
	d=min(d,edge_to(p,vec2(10.89,-10.),vec2(10.89,-7.52)));
	d=min(d,edge_to(p,vec2(10.89,-5.84),vec2(10.89,-2.)));
	d=min(d,edge_to(p,vec2(wing,-2.),vec2(7.05,-2.)));
	d=min(d,edge_to(p,vec2(8.95,-2.),vec2(15.6,-2.)));
	d=min(d,edge_to(p,vec2(13.55,-2.),vec2(13.55,3.4)));
	d=min(d,edge_to(p,vec2(13.55,3.4),vec2(outer,3.4)));
	d=min(d,edge_to(p,vec2(outer,3.4),vec2(outer,7.82)));
	d=min(d,edge_to(p,vec2(south,7.82),vec2(outer,7.82)));
	d=min(d,edge_to(p,vec2(south,7.82),vec2(south,12.)));
	d=min(d,edge_to(p,vec2(0.,12.),vec2(south,12.)));
	vec2 bay=abs(p-vec2(7.22,1.847))-vec2(3.67,1.517);
	return min(d,abs(max(bay.x,bay.y)));
}

void fragment(){
	vec3 room=texture(floorplate,(plan+vec2(48.,68.))/96.).rgb;
	float border=room.r*1.82;
	if (concourse) {
		vec2 p=plan-MODEL_MATRIX[3].xz+slab_center;
		border=hall_edge(p);
		room.g=smoothstep(0.,.68,border);
		room.b=1.-smoothstep(.4,2.,min(abs(p.x),abs(p.y-5.45)));
	}
	float aa=clamp(.6*fwidth(border),.001,.054);
	float wall=smoothstep(.0,.276,border);
	float lip=smoothstep(.0,.051,border);
	float track=smoothstep(.008,.867,room.b);
	float weight=smoothstep(.0,.78,room.g);
	vec3 spots=texture(deposit,plan*.217).rgb;
	vec3 chips=texture(deposit,plan*.718+vec2(.06,.41)).rgb;
	float wet=spots.r+.29*(chips.g-.5)+.085*(chips.b-.45);
	float scuff=chips.g*.61+spots.g*.39;
	vec2 uv=plan/2.968;
	vec3 paving=texture(stone,uv).rgb;
	vec3 relief=texture(bevel,uv).rgb;
	float scale=family==3 ? .315 : family==2 ? .58 : .492;
	vec3 pad=texture(existing,plan*scale).rgb;
	vec2 grit=texture(normal_detail,plan*vec2(.743,.63)).rg*2.-1.;
	if (OUTPUT_IS_SRGB){ paving*=paving; pad*=pad; }
	float r=relief.b;
	vec2 slope=(relief.xy*2.-1.)*.77;
	vec3 base;
	if (family==0){
		base=vec3(.94,.875,.794)*dot(paving,vec3(.299,.587,.114));
		if (!concourse) {
			// Ground terrazzo in 600 mm modules. The dull separators
			// break up the wet reflections without another patterned rug.
			vec2 cell=plan/.6;
			vec2 dist=abs(fract(cell+.5)-.5)*.6;
			float width=clamp(.57*fwidth(plan.x)+.57*fwidth(plan.y),.0004,.035);
			float joint=filament(min(dist.x,dist.y),.0019,width);
			float speck=texture(deposit,plan*2.56).g;
			float pebble=texture(deposit,plan*1.32).r;
			float stonework=.39+.21*(spots.g-.5)+.11*(chips.r-.5)
				-.139*smoothstep(.59,.72,speck)+.092*smoothstep(.6,.71,pebble);
			base=vec3(1.045,1.,.968)*stonework;
			base=mix(base,vec3(.12,.121,.127),joint*.78);
			slope=grit*.067+.081*joint*sign(fract(cell)-.5);
			r=.342+.107*(speck-.5)+joint*.26;
		}
	}else if (family==1){
		vec2 joint=abs(fract(plan/1.2+.5)-.5)*1.2;
		float seam=filament(min(joint.x,joint.y),.0035,aa);
		base=vec3(.235,.229,.232)*(.83+.76*pad.r+.33*(chips.r-.5));
		base*=.67+.526*scuff-.42*seam;
		base+=.064*smoothstep(.59,.71,chips.g);
		slope=grit*.26;
		r=.438+.149*(1.-scuff)+.174*seam;
	}else if(family==2){
		base=vec3(.79,.807,.844)*dot(pad,vec3(.299,.587,.114))+vec3(.05,.05,.053);
		slope=grit*.11;
		vec2 texel=1./vec2(textureSize(existing,0));
		vec2 neighbour=vec2(texture(existing,plan*scale+vec2(texel.x,0.)).r,texture(existing,plan*scale+vec2(0.,texel.y)).r);
		if(OUTPUT_IS_SRGB) neighbour*=neighbour;
		slope-=clamp((neighbour-pad.rr)*1.85,vec2(-.19),vec2(.19));
		r=.428-.23*pad.r;
	}else{
		base=pad*vec3(.83,.65,.52)+vec3(.039,.021,.015);
		slope=grit*.26;
		r=.41+.102*scuff;
	}
	float erode=smoothstep(.19,.377,scuff*.81+.51*(spots.r-.4));
	float ribbon=filament(border-.258,.059,aa);
	float fine=filament(border-.362,.012,aa);
	float hair=filament(border-.168,.014,aa);
	if (!concourse) {
		fine=0.;
		hair=0.;
		ribbon*=family==2 ? 1. : .55;
	}
	float inlay=max(ribbon,max(fine,hair));
	vec3 line=family==2 ? vec3(.758,.398,.083) : family==3 ? vec3(.052,.025,.012) : vec3(.056,.076,.127);
	base=mix(base,line*(.46+.91*scuff),erode*inlay*.878);
	base=mix(base,vec3(.56,.323,.11),fine*erode*.74);
	float glaze=1.-smoothstep(.292,.548,wet+.062*wall-.048*track);
	if (family==3) glaze*=.26;
	float dirt=(1.-wall)*.39+.445*(1.-lip)+.643*(1.-weight);
	base*=clamp(1.-.625*dirt-.306*glaze+.208*(scuff-.5)+.54*(spots.r-.5),.22,1.34);
	slope+=grit*(.041+.053*track);
	slope*=1.-.59*glaze;
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(slope.x,1.,slope.y));
	ROUGHNESS=clamp(r+.066*track-.163*glaze+.195*dirt,.144,.92);
	METALLIC=family==2 ? .395 : .019;
	SPECULAR=.365+.19*glaze;
	AO=clamp(1.-.597*dirt,.29,1.);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(base,vec3(0.))) : base;
}
