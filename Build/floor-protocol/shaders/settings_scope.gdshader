shader_type canvas_item;
render_mode unshaded, blend_disabled;

// One photograph, sampled on a variable detail grid. Only the landing uses
// this material; the lettering, controls and calibration strip stay native.
uniform float elapsed = 0.0;
uniform vec3 grade = vec3(1.0); // brightness, contrast, saturation
uniform float render_scale = 1.0;
uniform float edge_filter = 0.0;
uniform float sharpen = 0.0;
uniform float floor_filter = 0.0;
uniform float far_detail = 1.0;
uniform vec3 shadow = vec3(1.0); // range, resolution, penumbra
uniform float occlusion = 1.0;
uniform float bounce = 0.0;
uniform float bloom = 1.0;
uniform float mist = 0.0;
uniform bool interference = true;

float spot(vec2 p, vec2 center, vec2 radius) {
	vec2 d = (p-center)/radius;
	return 1.0-smoothstep(0.0, 1.0, dot(d,d));
}

float dip(float t, float duration) {
	return smoothstep(0.0, 0.052, t) * (1.0-smoothstep(duration, duration+0.102, t));
}

// A loose contact, not a regular strobe. One sag per circuit, occasionally
// followed by a softer one. The indicator and green tubes have separate power.
float voltage(float t) {
	float cycle = floor(t/9.0);
	float seed = fract(sin(cycle*17.53)*427.34);
	float dt = mod(t,9.0)-3.1-seed*3.1;
	return 1.0-0.71*dip(dt,0.135+0.12*seed)
		-0.32*step(0.58,seed)*dip(dt-0.47,0.105);
}

// Interpolate neighbouring low-resolution samples instead of snapping UVs.
// This keeps the damp floor moving smoothly even at 60% render scale.
vec3 sample_plate(sampler2D plate, vec2 uv, vec2 cell) {
	vec2 grid = uv/cell-0.5;
	vec2 origin = (floor(grid)+0.5)*cell;
	vec2 w = fract(grid);
	vec3 a = mix(texture(plate,origin).rgb,texture(plate,origin+vec2(cell.x,0.0)).rgb,w.x);
	vec3 b = mix(texture(plate,origin+vec2(0.0,cell.y)).rgb,texture(plate,origin+cell).rgb,w.x);
	return mix(a,b,w.y);
}

void fragment() {
	vec2 p = UV;
	float t = elapsed;
	float power = interference ? voltage(t) : 1.0;
	float lamp = spot(p,vec2(0.486,0.091),vec2(0.036,0.075));
	float wall = spot(p,vec2(0.49,0.165),vec2(0.187,0.39));
	float hall = smoothstep(0.640,0.662,p.x)*(1.0-smoothstep(0.742,0.761,p.x));
	// Stop the water just inside the door jambs and before the metal sill.
	float inside = smoothstep(0.653,0.668,p.x)*(1.0-smoothstep(0.740,0.750,p.x));
	float corridor = inside*smoothstep(0.55,0.613,p.y)*(1.0-smoothstep(0.677,0.704,p.y));
	float wet = max(corridor,smoothstep(0.727,0.80,p.y));
	float pool = wet * smoothstep(0.23,0.47,p.x);
	float trail = spot(p,vec2(0.506,0.89),vec2(0.134,0.234));
	float canopy = spot(p,vec2(0.709,0.515),vec2(0.025,0.035));
	float echo = spot(p,vec2(0.709,0.583),vec2(0.023,0.053));
	float drift = sin(t*0.83)+0.32*sin(t*1.79);
	vec2 uv = p;
	// Pivot the canopy about the end of the handle. Feather before reaching
	// the door jamb. The reflection follows in X and reverses the bob in Y.
	uv.x -= drift*(0.00245*canopy+0.00195*echo);
	uv.y += (sin(t*1.12)*0.00135 + drift*(p.x-0.709)*0.076)*(canopy-echo);
	if (pool>0.0) {
		float wave = sin(p.y*358.0+t*1.95+5.0*sin(p.x*26.0+t*0.61));
		float ripples = wave+0.48*sin(p.y*611.0-p.x*85.0-t*2.75);
		uv += pool*vec2(0.00090*ripples,0.00039*wave);
	}

	// The controls drive this 2D analogue, while the actual viewport runs
	// the selected 3D upscaler. Keep supersampled edges and microdetail.
	vec2 px = fwidth(UV);
	float distant = hall*spot(p,vec2(0.705,0.464),vec2(0.092,0.22));
	float blur = (1.0-far_detail)*distant + (1.0-floor_filter)*pool;
	vec2 stride = px*(1.0+0.62*blur)/render_scale;
	vec3 base = texture(TEXTURE,uv).rgb;
	if (render_scale<0.995) {
		base = sample_plate(TEXTURE,uv,stride);
	}
	vec2 dx = vec2(stride.x,0.0);
	vec2 dy = vec2(0.0,stride.y);
	vec3 mean = (texture(TEXTURE,uv+dx).rgb+texture(TEXTURE,uv-dx).rgb+
		texture(TEXTURE,uv+dy).rgb+texture(TEXTURE,uv-dy).rgb)*0.25;
	vec3 detail = base-mean;
	float edge = smoothstep(0.048,0.24,length(detail));
	vec3 c = base + detail*(sharpen + 0.18*(render_scale-1.0) - 0.26*blur - edge*edge_filter);
	// Simulate contact shading in the recesses and the grille's cast shadow.
	float recess = max(0.0,dot(-detail,vec3(0.3,0.55,0.15)));
	c *= 1.0-occlusion*min(0.28,recess*1.85);
	float cast = spot(p,vec2(0.416,0.29),vec2(0.087,0.205));
	float pitch = 900.0*shadow.y;
	vec2 q = floor(p*pitch)/pitch;
	float slats = abs(fract((q.x-0.18*q.y)*38.0)-0.5);
	float shade = 1.0-smoothstep(0.055,0.082+shadow.z*0.18,slats);
	c *= 1.0 - 0.36*power*cast*shade*shadow.x;
	c += bounce*(vec3(0.0,0.084,0.079)*spot(p,vec2(0.648,0.59),vec2(0.10,0.24))
		+vec3(0.086,0.025,0.007)*wall*power);
	float haze = mist*distant*(0.68+0.22*sin(p.x*83.0+p.y*23.0+t*0.39));
	c = mix(c,vec3(0.51,0.74,0.71),0.19*haze);
	c += bloom*(vec3(0.086,0.015,0.008)*lamp*power+
		vec3(0.057,0.093,0.086)*spot(p,vec2(0.697,0.287),vec2(0.078,0.049)));
	float red = smoothstep(0.02,0.34,c.r-c.g);
	float light_mask = max(lamp,max(wall*(0.31+0.65*red),pool*trail*(0.25+0.72*red)));
	c *= 1.0-(1.0-power)*light_mask;
	c *= 1.0+pool*0.036*sin(p.y*207.0+t*2.25+sin(p.x*43.0));
	float luma = dot(c,vec3(0.2126,0.7152,0.0722));
	c = mix(vec3(luma),c,grade.z);
	c = max((c-0.18)*grade.y+0.18,vec3(0.0))*grade.x;
	// Preserve the existing floor vignette behind key prompts.
	c = mix(c,vec3(0.012,0.016,0.016),0.74*smoothstep(0.733,1.0,p.y));
	COLOR = vec4(c,1.0);
}
