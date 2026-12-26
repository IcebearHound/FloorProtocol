shader_type canvas_item;
render_mode unshaded;

// A narrow, uneven gap between two lids. Only paints the occluded pixels;
// no screen read or downsample pass in either renderer.
uniform float opening = 1.;
uniform float warmth = 0.;
uniform float touch = 0.;

// A blurred shadow through the tissue, approaching from the brow.
float fingertip(vec2 p, float x, float y, float slope) {
	vec2 d=p-vec2(x,y);
	d.x+=slope*min(0.,d.y);
	d.y=max(0.,d.y)*.64;
	return smoothstep(.021,.087,length(d));
}

void fragment() {
	vec2 p=UV-vec2(.5,.506);
	float span=.68*opening-.051;
	float curve=p.x*p.x;
	float up=p.y+span*(1.04-.67*curve)+.022*p.x;
	float down=span*(.96-.41*curve)-p.y-.028*p.x;
	float edge=min(up,down);
	float soft=.029+.031*opening;
	float lid=1.-smoothstep(-soft,soft,edge);
	float blood=warmth*exp(-abs(edge+.032)*17.);
	vec3 dark=vec3(.003,.004,.008)+vec3(.061,.009,.006)*blood;
	if (touch>.01 && opening<.28) {
		vec2 q=p+vec2(.11*(1.-touch),.38*(1.-touch)-.21*p.x);
		float pads=fingertip(q,-.226,.001,-.24)*fingertip(q,-.066,.164,-.02)
			*fingertip(q,.106,.109,.17)*fingertip(q,.249,-.035,.3);
		float through=touch*(1.-smoothstep(.03,.27,opening));
		float halo=exp(-dot(p*p,vec2(8.,13.)));
		dark+=through*vec3(.227,.044,.024)*halo*(.19+.81*pads);
		dark*=1.-through*(1.-pads)*.69;
	}
	float falloff=smoothstep(.2,.692,length(p*vec2(1.16,1.)))*.68*warmth;
	COLOR=vec4(dark,max(lid,falloff));
}
