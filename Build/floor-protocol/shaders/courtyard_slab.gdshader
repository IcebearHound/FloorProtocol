shader_type spatial;
#include "res://shaders/wet_walk.gdshaderinc"

// The pavement and the root contact sheet share the survey origin, not the
// camera's shifted origin. Texture gradients are taken before reindexing slabs.
uniform sampler2D source_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D quarry : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D windfall : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D shade : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
varying vec3 across;
varying vec3 along;
varying vec3 here;

void vertex(){
	here=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-map_origin;
	across = normalize(MODELVIEW_MATRIX[0].xyz);
	along = normalize(MODELVIEW_MATRIX[2].xyz);
}

vec3 paving_seed(vec2 id){
	vec3 n = fract(id.xyx * vec3(0.16731, 0.15747, 0.22101));
	n += dot(n,n.yzx+19.73);
	return fract((n.xxy+n.yzz)*n.zyx);
}

void fragment() {
	vec2 p=UV;
	vec2 g=p*vec2(1./3.,.333327);
	vec2 uv=vec2(g.x,.665663+clamp(fract(p.y),.004,.996)*.333327);
	vec3 base=textureGrad(source_texture,uv,dFdx(g),dFdy(g)).rgb;
	vec3 chalk=texture(quarry,p*.174).rgb;
	float ao=texture(shade,(p-region.xy)/region.zw).r;
	vec3 seed=paving_seed(floor(p));
	vec2 dx=dFdx(p), dy=dFdy(p);
	vec2 wid=abs(dx)+abs(dy);
	vec3 grit=textureGrad(aggregate,p*.522+.41*seed.xy,dx*.522,dy*.522).rgb;
	if (OUTPUT_IS_SRGB) { base*=base; chalk*=chalk; grit*=grit; }

	// Slightly different casts of the same washed aggregate. Silt settles
	// against the chamfers, leaving a polished narrow band on the walking face.
	vec2 frac=fract(p);
	vec2 gap=.5-abs(frac-.5);
	vec2 apron=1.-smoothstep(vec2(.003),.041+.051*chalk.r+wid,gap);
	float tide=max(apron.x,apron.y);
	float pit=clamp(.48-grit.r,0.,.36);
	float bevel=.008+.016*pit;
	vec2 joint=1.-smoothstep(vec2(.0015),.0034+.005*pit+wid*.41,gap);
	vec2 close=1.-smoothstep(vec2(.018),vec2(.067),wid);
	vec2 lip=(1.-smoothstep(vec2(.002),bevel+wid*.46,gap))*close*(1.-joint);
	vec2 slope=(2.*step(.5,frac)-1.)*lip;
	float groove=max(joint.x*close.x,joint.y*close.y);
	vec3 slab=(.34*base+.63*grit)*(.84+.23*seed.z);
	slab*=vec3(.93,.941,.973)+chalk*.18;
	slab*=mix(vec3(1.),vec3(.78,.754,.693),tide*(.33+pit*1.7));
	slab*=1.-.56*groove;
	slab*=mix(vec3(1.),vec3(.247,.259,.208),ao);

	// The wind leaves pockets of litter, not a repeating leaf carpet. Reuse
	// the same albedo and alpha for the leaf's lifted, soft contact edge.
	vec2 scatter=mat2(vec2(.7826,.6225),vec2(-.6225,.7826))*p*.742;
	vec3 roll=paving_seed(floor(scatter)+vec2(.33,8.2));
	vec2 leaf=fract(scatter)-.5;
	vec2 gx=dFdx(scatter), gy=dFdy(scatter);
	float coverage=0.;
	if (roll.z<.117+min(.49,ao*.96)) {
		if (roll.x>.5) {leaf=leaf.yx;gx=gx.yx;gy=gy.yx;}
		vec2 scale=vec2(roll.y>.5 ? 1.:-1.,fract(roll.x*2.)>.5 ? 1.:-1.)*(1.14+roll.y*.34);
		vec2 at=leaf*scale+.5;
		gx*=scale;
		gy*=scale;
		vec4 flake=textureGrad(windfall,at,gx,gy);
		float foot=textureGrad(windfall,at+vec2(.003,.004),gx*1.7,gy*1.7).a;
		if (OUTPUT_IS_SRGB) {flake.rgb*=flake.rgb;}
		coverage=flake.a;
		slab=mix(slab*(1.-foot*.64),flake.rgb*(.91-.56*ao),coverage);
	}
	vec2 flake_slope=.43*slope;
	float rough=mix(.74+.18*pit+.09*tide,.51,coverage);
	if (dressed) {
		vec2 cut=textureGrad(relief,uv,dFdx(g),dFdy(g)).rg*2.-1.;
		vec2 pores=textureGrad(mineral,uv,dFdx(g),dFdy(g)).rg;
		vec2 grain=texture(flecks,p*.632).rg-vec2(.608,.641);
		float bleed=texture(flecks,p.yx*vec2(.083,.071)).r-.608;
		// Cool repairs and yellowed older stone, green silt along the
		// joints. Let the leaf colour and the root shadows read through.
		vec3 cast=mix(vec3(.81,.94,1.),vec3(1.05,.99,.85),seed.x);
		cast*=clamp(1.+bleed*2.1+grain.x*.97,.58,1.29)*(.79+.21*pores.x);
		cast*=mix(vec3(1.),vec3(.48,.61,.39),tide*smoothstep(-.056,.063,bleed+grain.y*.41));
		slab*=mix(cast,vec3(1.),coverage);
		flake_slope+=cut*vec2(.34,-.34)+grain*.48;
		float level=bleed+grain.x*.31+.048*(seed.z-.5)+.052*tide;
		vec4 pools=rain_pool(here,CAMERA_POSITION_WORLD-map_origin,grain,level);
		float film=pools.a*(1.-coverage*.79);
		slab*=1.-film*.48;
		rough=mix(rough*.75+.23*pores.y,.195,film);
		flake_slope*=1.-film*.57;
		EMISSION=pools.rgb*(1.-coverage);
	}
	NORMAL=normalize(NORMAL+(across*flake_slope.x+along*flake_slope.y)*(1.-coverage));
	ALBEDO=OUTPUT_IS_SRGB ? .929*sqrt(slab) : slab;
	ROUGHNESS=rough;
	SPECULAR=.37;
}
