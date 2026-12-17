shader_type canvas_item;
render_mode unshaded;

uniform float frame = 0.;
uniform float cut = 0.;

float rand(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.103,.0973));
	q += dot(q,q.zyx + 31.32);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	vec2 uv = p * (1. + .035*dot(p,p)) * .479 + .5;
	float line = floor(UV.y*432.);
	float tear = smoothstep(.91,1.,rand(vec2(floor(line/19.),frame)));
	float snow = rand(floor(UV*vec2(512.,390.))+frame);
	uv.x += (.001+.019*cut) * (tear-.5) * sin(line*.52+frame);
	vec3 rgb = texture(TEXTURE,clamp(uv,vec2(.004),vec2(.996))).rgb;
	float y = dot(rgb, vec3(.246,.624,.13));
	float grain = (snow-.5)*(.061+.33*cut) - .014*mod(line,2.);
	float edge = 1.-.34*dot(p,p);
	vec3 tape = mix(rgb, vec3(y*.78, y*1.05, y*.97), .72);
	COLOR = vec4(max(vec3(.02,.034,.029),tape * (edge*1.18+.09)+grain),1.);
}
