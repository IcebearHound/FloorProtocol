shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D transfer : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float weight = 0.;
uniform float inhale = 0.;
varying float hollow;

// Height and both partial derivatives of a point load. The hem stays
// put; the pillow goes DOWN and the fabric over the rib cage rises.
vec3 load_at(vec2 xz, vec2 at, vec2 widths, float dy) {
	vec2 q = (xz-at)/widths;
	return (dy*exp(-dot(q,q))) * vec3(1., -2.*q/widths);
}

void vertex() {
	hollow = 0.;
	if (weight>0.) {
		vec2 p = VERTEX.xz;
		vec3 fold = load_at(p,vec2(0.,-.273),vec2(.248,.268),.169 + .059*inhale)
			+ load_at(p,vec2(-.151,-.377),vec2(.139,.152),.101)
			+ load_at(p,vec2(.145,-.377),vec2(.139,.152),.107)
			+ load_at(p,vec2(.035,.024),vec2(.177,.396),.132 + .027*inhale)
			+ load_at(p,vec2(0.,.238),vec2(.243,.211),.079)
			+ load_at(p,vec2(-.093,.463),vec2(.104,.376),.137)
			+ load_at(p,vec2(.114,.564),vec2(.091,.328),.082)
			+ load_at(p,vec2(.076,.791),vec2(.133,.125),.074)
			+ load_at(p,vec2(0.,-.706),vec2(.177,.124),-.124);
		fold *= weight;
		VERTEX.y += fold.x;
		NORMAL = normalize(NORMAL-NORMAL.y*vec3(fold.y,0.,fold.z));
		hollow = clamp(-fold.x*5.1,0.,.66);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(1.),texture(transfer,UV).rgb,.43) * (1.-hollow);
	ROUGHNESS = .857;
	SPECULAR = .19;
	if (!FRONT_FACING) NORMAL=-NORMAL;
}
