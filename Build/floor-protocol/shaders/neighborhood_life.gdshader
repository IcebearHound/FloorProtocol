shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// All the objects in one bay share a surface. Negative U is stock;
// otherwise the integer part selects the paper sheet or the enamel plates.
uniform sampler2D prints : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D enamel : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D labs : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D desk_art : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D keybed : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D forms : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 site;
varying vec3 face;

void vertex() {
	site=VERTEX;
	face=abs(NORMAL);
}

void fragment() {
	vec3 base=COLOR.rgb;
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	float rough=UV.y;
	bool sign_face=UV.x>1. && UV.x<3.;
	if(UV.x>=0.) {
		vec3 ink;
		if(UV.x>5.) ink=textureGrad(forms,UV-vec2(5.,0.),dx,dy).rgb;
		else if(UV.x>4.) ink=textureGrad(keybed,UV-vec2(4.,0.),dx,dy).rgb;
		else if(UV.x>3.) ink=textureGrad(desk_art,UV-vec2(3.,0.),dx,dy).rgb;
		else if(UV.x>2.) ink=textureGrad(labs,UV-vec2(2.,0.),dx,dy).rgb;
		else if(sign_face) ink=textureGrad(enamel,UV-vec2(1.,0.),dx,dy).rgb;
		else ink=textureGrad(prints,UV,dx,dy).rgb;
		if(OUTPUT_IS_SRGB) ink*=ink;
		// Pale reflective numerals still follow power and torch lighting.
		base*=sign_face ? min(vec3(1.),ink*1.28) : ink;
		rough=sign_face ? .34 : .76;
	}
	vec2 p=face.y>max(face.x,face.z) ? site.xz : vec2(face.x>face.z ? site.z : site.x,site.y);
	float detail=1.-smoothstep(3.,9.,length(VERTEX));
	float relief=(texture(grain,p*vec2(2.28,1.67)).g-.53)*detail;
	if(sign_face) relief*=.21;
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope*.00032,vec3(-.127),vec3(.127)));
	base*=1.+relief*(rough>.7 ? .46 : .23);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(base) : base;
	ROUGHNESS=clamp(rough+.22*relief,.21,.95);
	METALLIC=UV.x< -1.5 ? .62 : .015;
	SPECULAR=.33;
}
