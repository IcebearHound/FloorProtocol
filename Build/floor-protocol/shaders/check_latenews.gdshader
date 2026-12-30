shader_type spatial;
render_mode specular_schlick_ggx;
// Two fields of a tape shot from the aerial. One field contains the reader,
// the other the room. No render loop back into the security subviewport.
uniform sampler2D occupied : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D empty_room : source_color, filter_linear_mipmap, repeat_disable;
uniform float slip = -1.0;
uniform float field_time = 0.0;

float snow(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031, .103, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y)*p.z);
}

void fragment() {
	vec2 centered = UV*2.0 - 1.0;
	vec2 curve = centered * (1.0+.052*dot(centered, centered));
	// Both negatives were exposed at 16:9 through the TV aerial.
	// Crop horizontally for the curved 4:3 tube.
	vec2 px = .5 + vec2(.35, .47)*curve;
	float envelope = smoothstep(.71, .94, slip) - smoothstep(1.04, 1.38, slip);
	float raster = floor(field_time*23.976);
	vec2 block = floor(px * vec2(367., 244.));
	float grain = snow(block + vec2(raster, -raster));
	float drag = snow(vec2(block.y, raster)) - .5;
	float band = smoothstep(-.076, .0, -.5*abs(px.y-fract(field_time*.188)));
	px.x += drag * (.0011+.008*band+envelope*.13);
	px.y = fract(px.y+envelope*.29*sin(field_time*12.));
	vec3 tube = mix(texture(occupied, px).rgb, texture(empty_room, px).rgb,step(.983, slip));
	tube = mix(tube, vec3(dot(tube, vec3(.26,.542,.198))), .642);
	float fine = 1.-smoothstep(.001, .006, fwidth(px.y));
	float line = 1.0-.195*fine*(.5+.5*cos(px.y*878.));
	float rim = 1.-smoothstep(.849, 1.035, max(abs(curve.x), abs(curve.y)));
	tube = tube * vec3(.772,.896,1.139) + vec3(.022,.029,.055);
	tube = mix(tube, vec3(grain*.53), envelope*.883);
	vec3 luminous = (tube + grain * (.017+band*.081)) * rim * line;
	ALBEDO = vec3(.019,.021,.037);
	ROUGHNESS = .209;
	METALLIC = .155;
	EMISSION = luminous * (OUTPUT_IS_SRGB ? .94 : 1.42);
}
