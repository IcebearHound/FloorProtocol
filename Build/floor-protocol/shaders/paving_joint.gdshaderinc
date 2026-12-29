// Tile phase is unitless; widths and the footprint of a screen pixel
// are measured in metres on both sides of the entrance.
vec2 joint_profile(vec2 part, vec2 pixel, vec2 metres, out float seam, out float rim, out float wear) {
	// A narrow recessed bed with a light-catching arris on each side.
	// Fade the two directions independently when looking along a joint.
	vec2 gap=(.5-abs(part-.5))*metres;
	vec2 near_joint=1.-smoothstep(vec2(.006),vec2(.034),pixel);
	vec2 cut=(1.-smoothstep(vec2(.0006),.0038+pixel*.5,gap))*near_joint;
	vec2 lip=(1.-smoothstep(vec2(.002),.011+pixel*.45,gap))*near_joint*(1.-cut);
	seam=max(cut.x,cut.y);
	rim=max(lip.x,lip.y);
	vec2 edges=(1.-smoothstep(vec2(.004),vec2(.036),gap))*(1.-smoothstep(vec2(.018),vec2(.086),pixel));
	wear=max(edges.x,edges.y);
	return (2.*step(.5,part)-1.)*lip*.095;
}
