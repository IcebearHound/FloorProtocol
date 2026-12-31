shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

// Light cast on a physical surface, never the pictogram itself. Progress
// arcs, travelling bars and the front of a pressure wave use room time.
uniform int form = 0;
uniform vec4 tint : source_color = vec4(.23,.78,1.,1.);
uniform float strength = .8;
uniform float progress = 1.;
uniform float clock_sec = 0.;

void fragment() {
	vec2 p = 2.*UV-1.;
	float x = abs(p.x);
	float y = abs(p.y);
	float ink = 0.;
	if (form==0 || form==1) {
		// Safe strips run longitudinally; an advancing comb crosses a
		// dangerous lane. No need to distinguish two hues to see the gap.
		float edge = smoothstep(.77,.91,x)*(1.-smoothstep(.91,.974,x));
		float centre = .17*(1.-smoothstep(.19,.86,x));
		float lead = fract(UV.y*11.+clock_sec*1.78);
		float stitch = smoothstep(.51,.58,lead)*(1.-smoothstep(.67,.84,lead));
		ink = edge*.81+centre+stitch*edge;
		if (form==1) {
			float teeth = fract(UV.y*16.-clock_sec*2.21+p.x*.79);
			ink = edge+.39*(1.-smoothstep(.77,.96,x))*(1.-smoothstep(.29,.38,teeth));
		}
		ink *= 1.-smoothstep(.91,1.,y);
	} else if (form==2) {
		float r = length(p);
		float a = atan(p.x+.00001,-p.y)/6.2831853;
		float tick = step(.344,fract(a*36.));
		float arc = 1.-step(progress,fract(a+1.));
		ink = .11*(1.-smoothstep(.54,1.,r));
		ink += (.18+arc*.77)*(1.-smoothstep(.017,.057,abs(r-.936)));
		ink += tick*(.11+arc*.61)*(1.-smoothstep(.016,.051,abs(r-.826)));
		ink += .291*(1.-smoothstep(.008,.029,abs(r-.611)));
	} else if (form==3) {
		// Vertical travelling shock front. Keep the middle almost clear.
		float ripples = sin(17.*p.x+clock_sec*6.3)*sin(7.*p.y+clock_sec*4.6);
		float r = length(p*vec2(1.51,1.12))+ripples*.041;
		float crest = pow(max(0.,cos(26.*r-clock_sec*8.1)),6.);
		ink = (.058+.31*crest+.36*smoothstep(.49,1.,r))*(1.-smoothstep(1.,1.17,r));
		ink += .74*(1.-smoothstep(.013,.064,abs(r-.918)));
		ink *= (1.-smoothstep(.81,.99,y));
	} else {
		// A ribbon of pouring bronze. The bright core and cooling shell
		// have different speeds; neither one intersects the playable deck.
		float t = UV.y*13.-clock_sec*4.;
		float core = abs(p.x+.13*sin(t*1.7)+.08*cos(t*3.7+p.x*4.1));
		ink = (1.-smoothstep(.08,.37,core))*(.63+.25*cos(t*2.+sin(p.x*14.)));
		ink += .19*(1.-smoothstep(.16,1.,core));
		ink *= 1.-smoothstep(.69,.99,y);
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(ink*strength,0.,1.);
}
