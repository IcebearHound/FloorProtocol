shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never;

uniform sampler2D print_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D mist : filter_linear_mipmap;
uniform float pressure = 0.;
uniform float breath = 0.;

void fragment() {
	vec2 q=UV-.5;
	float dew=texture(mist,UV*.71).r;
	float cloud=1.-smoothstep(.185,.493,length(q)+.065*(dew-.35));
	float salt=texture(print_tex,q*1.66+.5).r;
	float trail=texture(print_tex,q*1.66+vec2(.50,.483)).r;
	float smudge=smoothstep(.035,.57,salt);
	float outside=smoothstep(.26,.305,max(abs(q.x),abs(q.y)));
	float mark=smudge*(1.-outside);
	float wet=max(0.,trail-salt)*(1.-outside);
	ALBEDO=mix(vec3(.12,.178,.153),vec3(.92,.969,.84),max(.35,mark));
	ALPHA=breath*max(cloud*(.135+dew*.27)*(1.-wet),mark*(.64+pressure*.33));
}
