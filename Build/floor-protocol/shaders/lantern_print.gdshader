shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Foot in paper UV; height in fractions of the paper's short side.
uniform vec3 walker = vec3(0.0);
uniform sampler2D guest : repeat_disable, filter_linear_mipmap;
uniform vec3 shore = vec3(0.);
uniform bool on_bridge = false;
uniform float shade = 0.0;
uniform float pool = 0.0;

float nib(float d, float blur) {
	return 1.0 - smoothstep(-blur, blur, d);
}

float stroke(vec2 p, vec2 a, vec2 b, float r) {
	vec2 g = b - a;
	vec2 v = p - a;
	return length(v - g * clamp(dot(g,v)/dot(g,g),0.0,1.0)) - r;
}

// One burgundy block and one blue-black block. The reflection uses the
// same registration with a broken stroke in each horizontal paving seam.
vec3 passer(vec2 uv, vec3 paper, float grit, float blur) {
	vec2 p = (uv - walker.xy) * vec2(2.598,-1.0) / walker.z;
	float a = clamp(blur/walker.z,0.002,0.083);
	float ink = 1.0;
	if (p.y < 0.0) {
		p.y *= -1.64;
		p.x += 0.014*sin(uv.y*371.0) + 0.032*sin(uv.y*1967.0);
		ink = 0.66 * (1.0 - smoothstep(0.08,1.0,p.y)) * smoothstep(-0.84,0.51,sin(uv.y*1600.0));
	}
	if (on_bridge) {
		ink *= smoothstep(0.10-a,0.12+a, (walker.y - uv.y)/walker.z);
	}
	vec3 lake = vec3(0.0072,0.032,0.035);
	float legs = min(stroke(p,vec2(0.043,0.21),vec2(0.014,0.016),0.019),
		stroke(p,vec2(-0.044,0.18),vec2(-0.071,0.031),0.017));
	float shoe = stroke(vec2(abs(p.x+0.026),p.y),vec2(0.034,0.014),vec2(0.066,0.014),0.012);
	vec2 q = p - vec2(0.035*(p.y-0.31),0.0);
	float hem = 0.163 + 0.048*q.x + 0.011*sin(q.x*70.0);
	float width = 0.068 + 0.098*smoothstep(0.0,0.32,0.53-q.y) + 0.025*nib(abs(q.y-0.654)-0.061,0.07);
	float dress = max(abs(q.x) - width, max(q.y-0.704,hem-q.y));
	float hair = length((q-vec2(0.0,0.756))*vec2(1.32,1.0))-0.094;
	float arm = stroke(q,vec2(-0.071,0.663),vec2(-0.093,0.479),0.033);
	arm = min(arm,stroke(q,vec2(0.078,0.651),vec2(0.105,0.438),0.027));
	float cane = stroke(p,vec2(-0.108,0.414),vec2(-0.023,0.985),0.008);
	float body = min(min(legs,shoe),min(arm,min(dress,min(cane,hair))));
	vec3 color = mix(paper,lake,nib(body,a));
	float pleat = nib(abs(sin((q.x+0.12)/(1.0-q.y*0.8)*88.0))-0.24,a*9.0);
	color = mix(color,vec3(0.115,0.19,0.172),pleat * nib(dress+0.016,a) * 0.57);
	color = mix(color,vec3(0.77,0.568,0.36),nib(stroke(q,vec2(-0.091,0.486),vec2(-0.057,0.56),0.014),a));
	vec2 lid = mat2(vec2(0.996,-0.084),vec2(0.084,0.996))*(p-vec2(-0.039,0.784));
	float top = 0.186 - 0.281*abs(lid.x) - 0.805*lid.x*lid.x;
	float scallop = 0.015*cos(lid.x*51.0);
	float canopy = max(abs(lid.x)-0.335,max(scallop-lid.y,lid.y-top));
	float tip = stroke(lid,vec2(0.0,0.187),vec2(0.0,0.209),0.009);
	color = mix(color,lake,nib(min(canopy-0.008,tip),a));
	float phi = atan(lid.x,0.198-lid.y);
	float ribs = nib(abs(sin(phi*13.0))-0.115,a*12.0);
	vec3 red = mix(vec3(0.442,0.018,0.008),vec3(0.90,0.074,0.023),clamp(0.69-lid.x*1.45 + lid.y,0.0,1.0));
	color = mix(color,red*(1.0-ribs*0.38),nib(canopy,a));
	return mix(paper,color,ink*(0.875+0.125*grit));
}

// The presses above the three houses are only a few millimetres wide.
// Work in original plate coordinates so the lamp stays under each lintel.
vec3 dormer(vec2 paper, vec2 centre, vec2 half_size, float radius, float pane, float pixel) {
	vec2 p = paper - centre;
	p.y += p.x * .086;
	vec2 uv = p / (half_size * 2.) + .5;
	float brush = max(.9, .43 * pixel);
	float edge = max(abs(p.x) - half_size.x, abs(p.y) - half_size.y);
	float body = nib(edge,brush);
	float blur = exp(-dot(p / radius,p / radius));
	float frontmost = 1.-step(.1,abs(shore.y-pane));
	float wick = step(pane,shore.y) * shore.x;
	float moving = frontmost * smoothstep(.0,.69,shore.z);
	vec2 at = uv*vec2(.874,.721)+vec2(.058,.013);
	at.x += (1.-moving) * .728;
	float cover = texture(guest,at).a * smoothstep(.0,.09,1.-at.x) * moving;
	float crossbeam = nib(abs(uv.y-.24)*2.*half_size.y-1.15,brush);
	float paperlight = body*(1.-.972*cover)*(1.-.83*crossbeam);
	vec3 amber = vec3(1.76,.666,.195)*(frontmost*.45+.77);
	return wick * amber * (paperlight+.09*blur);
}

void fragment() {
	vec3 paper = texture(sheet,UV).rgb;
	float blur = max(fwidth(UV.y), fwidth(UV.x)*2.598) * 0.59;
	if (walker.z > 0.0) {
		vec2 crop = (UV-walker.xy)*vec2(2.598,-1.0)/walker.z;
		if (abs(crop.x)<0.54 && crop.y>-0.69 && crop.y<1.15) {
			float grit = clamp((paper.r+paper.g)*1.38,0.0,1.0);
			paper = passer(UV,paper,grit,blur);
		}
	}
	float v = 1.0 - 0.27*pow(abs(2.0*UV.x-1.0),8.0) - 0.22*pow(abs(2.0*UV.y-1.0),12.0);
	float spot = exp(-2.7*UV.y - 5.1*pow(abs(UV.x-0.5),2.0));
	ALBEDO = paper * (v*1.1);
	ROUGHNESS = 0.81;
	SPECULAR = 0.24;
	EMISSION = paper * v * (shade + pool * spot * vec3(1.0,0.81,0.54));
	if (shore.x > .0 && UV.y < .72 && UV.x > .315) {
		vec2 px = UV * vec2(2021.,778.);
		float footprint = blur * 1318.;
		vec3 signal = dormer(px,vec2(903.,406.),vec2(12.,17.),35.,.0,footprint)
			+dormer(px,vec2(1282.,355.),vec2(18.,25.),47.,1.,footprint)
			+dormer(px,vec2(1707.,303.),vec2(26.,32.),61.,2.,footprint);
		EMISSION += OUTPUT_IS_SRGB ? pow(signal,vec3(.573)) : signal;
	}
}
