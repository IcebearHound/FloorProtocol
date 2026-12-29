shader_type spatial;
render_mode specular_schlick_ggx;
// A mobile transfer on each face. Parameter order is rail face, reverse
// face. Local metres keep paint, punched letters and bolt holes registered.
uniform sampler2D stamps : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D transfers : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 front_crop;
uniform vec4 back_crop;
uniform sampler2D deposit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 route;
uniform vec3 paint : source_color;
uniform float half_width;
uniform float travel;
uniform float offset;
uniform bool vestibule;
varying vec3 here;
varying vec3 side;

void vertex(){
	here=VERTEX;
	side=NORMAL;
}

// Four measured rows on the second sheet: caution, onward, left, right.
vec3 transfer_at(vec2 uv, vec2 limits){
	vec2 pixel=vec2(5.0+1244.0*uv.x, mix(limits.x,limits.y,uv.y));
	vec3 dye=texture(transfers,pixel/1254.0).rgb;
	return OUTPUT_IS_SRGB ? dye*dye : dye;
}

float pin(float d,float w,float aa){
	return 1.-smoothstep(w-aa,w+aa,abs(d));
}

void fragment(){
	float reverse=step(side.x,0.);
	float slab=abs(side.x);
	float mirror=1.-2.*reverse;
	vec2 p=vec2(-mirror*here.z,here.y);
	float swing=-travel*mirror;
	float col=half_width-abs(p.x);
	float aa=clamp(max(fwidth(p.x),fwidth(p.y))*.57,.00039,.028);
	float return_band=1.-smoothstep(.059,.116,col);
	float top=1.28-abs(p.y);
	vec2 uv=p+vec2(offset,.0);
	vec3 shot=texture(grain,uv*vec2(1.,.974)).rgb;
	vec3 scuff=texture(metal,uv*.84).rgb;
	vec3 spots=texture(deposit,uv*.54).rgb;
	vec3 salt=texture(deposit,uv*vec2(.9,.73)).rgb;
	vec3 steel=paint;
	if (OUTPUT_IS_SRGB){scuff*=scuff;steel*=steel;}
	float lift=smoothstep(.3,.97,p.y+1.1+salt.g*.26);
	float rail=min(abs(col-.10),abs(top-.128));
	float pressed=1.-smoothstep(.011,.046,rail);
	float welt=pin(rail,.007,aa);
	float scratch=clamp(.81-spots.r+.37*(1.-lift)+.44*(salt.g-.5)+.42*return_band+.17*pressed,.02,1.01);
	float oxide=smoothstep(.77,.873,scratch-.352*(shot.r-.5));
	float rust=oxide*.74+.31*smoothstep(.63,.91,scratch);
	vec3 worn=vec3(.163,.068,.028)*(.52+scuff.g*2.3);
	float streak=spots.b*smoothstep(.41,.88,.56-spots.r+salt.b*.6);
	float band=1.-smoothstep(.138-aa,.138+aa,p.y);
	vec3 coat=mix(steel*1.68+vec3(.065,.06,.042),steel,band);
	coat*=clamp(.703+scuff.g*.69+.97*(salt.r-.49)+.897*(spots.g-.5)-.33*streak,.23,1.37);
	coat=mix(coat,vec3(.032,.041,.042),.65*pressed+.27*return_band);
	coat+=vec3(.183,.105,.042)*pin(p.y-.154,.009,aa);
	coat*=1.-.62*welt;
	float heel=1.-smoothstep(-1.004-aa,-1.004+aa,p.y);
	float trim=max(heel,return_band*.687);
	coat=mix(coat,vec3(.138,.132,.113)+.367*scuff,trim);
	coat=mix(coat,worn,rust);
	// Enamel lettering recessed just inside the bronze surround.
	vec2 plaque=p-vec2(.043*swing,.427);
	vec2 q=abs(plaque)-vec2(.52,.117);
	float d=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-.024;
	float plate=1.-smoothstep(-aa,aa,d);
	float slot=reverse>.5 ? route.y : route.x;
	vec2 coord=plaque*vec2(1./1.078,-1./.274)+.5;
	vec3 lume=vec3(0.);
	if(plate>0. && slab>.5 && slot>=0.){
		vec2 local_uv=clamp(coord,vec2(.002),vec2(.998));
		vec4 crop=reverse>.5 ? back_crop : front_crop;
		vec3 face=texture(stamps,(crop.xy+local_uv*crop.zw)/vec2(textureSize(stamps,0))).rgb;
		if(OUTPUT_IS_SRGB) face*=face;
		if(vestibule && swing>0.) face=transfer_at(local_uv,vec2(4.,308.));
		face*=clamp(.835+scuff.r*.38+.36*(salt.g-.5),.62,1.13);
		coat=mix(coat,face,plate);
		lume+=face*plate*.24;
	}
	vec2 onward=(plaque-vec2(.0,.244))*vec2(2.11,-8.44)+.5;
	if(reverse>.5 && slab>.5 && !vestibule && max(abs(onward.x-.5),abs(onward.y-.5))<.5){
		coat=transfer_at(onward,vec2(318.,621.));
		lume+=coat*.18;
	}
	// The pull's transfer follows the leaf stroke seen by this viewer;
	// neither the lettering nor the back face gets mirrored.
	vec2 grip=vec2(p.x+swing*(half_width-.495),p.y+.049);
	vec2 arrows=grip*vec2(1./.327,-1./.128)+.5;
	if(slab>.5 && max(abs(arrows.x-.5),abs(arrows.y-.5))<.5){
		vec2 bounds=swing>0. ? vec2(946.,1249.) : vec2(631.,936.);
		coat=transfer_at(arrows,bounds);
		lume+=coat*.136;
	}
	vec2 n=(shot.rg*2.-1.)*(.097+.201*oxide);
	n.x+=mirror*sign(here.z)*.18*pin(col-.117,.011,aa);
	vec3 normal=side+slab*vec3(0.,n.y,-mirror*n.x);
	NORMAL=normalize(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*normal);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(coat,vec3(0.))) : coat;
	METALLIC=clamp(.164+.323*trim-.127*plate,.0,.67);
	SPECULAR=.41;
	ROUGHNESS=clamp(.463+.316*rust+.274*(salt.g-.5)-.214*trim-.11*plate,.246,.87);
	EMISSION=lume;
}
