shader_type spatial;
render_mode unshaded;

uniform sampler2D print_stock : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float elapsed = 0.;
const vec2 PAPER = vec2(1774.,887.);
const vec2 HORIZON = vec2(1077.,466.);

// Hold the words, steamer and parapets absolutely still. The umbrella and
// its owner take five increasingly large steps backwards down the jetty.
// The silhouette always covers the original figure; no clean plate or
// full-screen video decoder is needed.
float walker(vec2 q, vec3 dye, float aa) {
	float red = smoothstep(.06,.23,dye.r-max(dye.g,dye.b));
	// Keep the glint on the brass ferrule inside the red cloth mask.
	red = max(red,1.-smoothstep(6.,10.,length(q-vec2(1078.,432.))));
	float canopy = red * (1.-smoothstep(51.,54.,abs(q.x-1077.))) *
			smoothstep(404.,408.,q.y)*(1.-smoothstep(491.,494.,q.y));
	float waist = smoothstep(497.,508.,q.y);
	float half_width = mix(21.5,16.25,waist)-4.3*smoothstep(520.,585.,q.y);
	float body = (1.-smoothstep(half_width-aa,half_width+aa,abs(q.x-1077.6))) *
			smoothstep(471.,479.,q.y)*(1.-smoothstep(586.-aa,586.+aa,q.y));
	return max(canopy,body);
}

void fragment() {
	vec2 p = UV*PAPER;
	float t = elapsed;
	float stride = .109*smoothstep(.49,1.23,t) + .167*smoothstep(1.62,2.28,t)
			+ .256*smoothstep(2.93,3.64,t) + .342*smoothstep(4.14,4.87,t)
			+ .607*smoothstep(5.87,6.81,t);
	float scale = 1.+stride;
	vec2 q = (p-HORIZON)/scale+HORIZON;
	float aa = clamp(fwidth(q.x)*.58,.65,3.);
	vec3 actor = texture(print_stock,q/PAPER).rgb;
	float mask = walker(q,actor,aa);
	vec3 ink = texture(print_stock,UV).rgb;
	// Separate the little cast shadow from the fixed rail shadow. Let
	// the new one lead the feet, towards the *other* side of the pier.
	float under = smoothstep(1083.,1096.,p.x)*(1.-smoothstep(1140.,1146.,p.x))*
			(1.-smoothstep(4.,7.,abs(p.y-587.)));
	vec3 clean = texture(print_stock,(p+vec2(0.,11.))/PAPER).rgb;
	ink = mix(ink,clean,under*smoothstep(.0,.12,stride));
	vec2 shade = q-vec2(1077.,586.);
	shade.y += shade.x*.056;
	float heel = (1.-smoothstep(1.8,4.3,abs(shade.y)))*smoothstep(-48.,-35.,shade.x)*(1.-smoothstep(-5.,7.,shade.x));
	ink *= 1.-vec3(.55,.49,.36)*heel*smoothstep(.0,.19,stride);
	ink = mix(ink,actor,mask);
	vec2 frame = min(UV,1.-UV)*vec2(2.,1.);
	ALBEDO = ink*vec3(.978,1.045,1.052)*(.86+.14*smoothstep(0.,.039,min(frame.x,frame.y)));
}
