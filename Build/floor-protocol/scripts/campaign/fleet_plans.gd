extends RefCounted
## Matching orthographic instrument plates for the community fleet.
const FRAME="""<svg xmlns="http://www.w3.org/2000/svg" width="520" height="420" viewBox="-260 -210 520 420">
<g fill="none" stroke="#548690" stroke-width="1">
<circle r="167" stroke-dasharray="3 9"/><circle r="182" opacity=".38"/>
<path d="M-250 0h500 M0-200v400 M-224-175h12 M-218-181v12 M224-175h-12 M218-181v12 M-224 175h12 M-218 181v-12 M224 175h-12 M218 181v-12"/>
</g>"""
const DRAWINGS={
	"board":"""<g stroke-linejoin="round" stroke-linecap="round" stroke-width="2" stroke="#94bac9" fill="#263f4e">
<path d="M-184 -18h368v36h-368z" fill="#0d1c28"/>
<path d="M-186 -60H-28Q0 -60 0 -27V27Q0 60 -28 60H-186Z M186 -60H28Q0 -60 0 -27V27Q0 60 28 60H186Z"/>
<path d="M-161 -52H-33Q-10 -52 -10 -29V29Q-10 52 -33 52H-161Z M161 -52H33Q10 -52 10 -29V29Q10 52 33 52H161Z" fill="#101f2b" stroke="#50828c"/>
<path d="M-166 -60H-40 M166 -60H40" stroke="#62f6cd" stroke-width="4"/>
<path d="M-133 60H-69M133 60H69" stroke="#ff9855" stroke-width="4"/>
<path d="M-213 -75h36q15 0 15 15V60q0 15 -15 15h-36q-15 0 -15 -15V-60q0 -15 15 -15ZM213 -75h-36q-15 0 -15 15V60q0 15 15 15h36q15 0 15 -15V-60q0 -15 -15 -15Z" fill="#0d1d27" stroke="#557786"/>
<path d="M-216 -57q22 -13 44 -2V59q-22 11 -44 -2Z M216 -57q-22 -13 -44 -2V59q22 11 44 -2Z" stroke="#8eafba" fill="#325864"/>
<path d="M-208 -42v84M208 -42v84" stroke="#ffbf66" stroke-width="4"/>
<g fill="none" stroke="#517987" stroke-width="3">
<path d="M-139 -30l39 -6h51l15 6 M-139 -15l39 -6h51l15 6 M-139 0l39 -6h51l15 6 M-139 15l39 -6h51l15 6 M-139 30l39 -6h51l15 6 M139 -30l-39 -6h-51l-15 6 M139 -15l-39 -6h-51l-15 6 M139 0l-39 -6h-51l-15 6 M139 15l-39 -6h-51l-15 6 M139 30l-39 -6h-51l-15 6"/>
</g>
<circle r="21" fill="#112934" stroke="#668791"/>
<path d="M3 -12L-8 2h7l-2 11L9 -2H1Z" fill="#61f2c1" stroke="none"/>
<path d="M-50 87Q0 122 50 87M-60 103Q0 142 60 103M-70 119Q0 163 70 119" fill="none" stroke="#61f2c1" opacity=".68"/>
<path d="M-14 -92L0 -108 14 -92 0 -98Z" fill="#61f2c1" stroke="none"/>
</g>""",
	"spiderbot":"""<g stroke-width="2" stroke-linejoin="round" stroke-linecap="round" stroke="#89afc1">
<path d="M-118 -91h236 M-118 88h236" stroke="#101f2c" stroke-width="33"/>
<path d="M-118 -91h236 M-118 88h236" stroke="#618693" stroke-width="10"/>
<path d="M-114 -91l-19 86 14 93M114 -91l19 86 -14 93" fill="none" stroke="#142631" stroke-width="45"/>
<path d="M-114 -91l-19 86 14 93M114 -91l19 86 -14 93" fill="none" stroke="#7197a4" stroke-width="30"/>
<path d="M-114 -91l-19 86 14 93M114 -91l19 86 -14 93" fill="none" stroke="#243e4c" stroke-width="24"/>
<g fill="#10232f">
<circle cx="-115" cy="-93" r="29"/><circle cx="115" cy="-93" r="29"/>
<circle cx="-118" cy="90" r="29"/><circle cx="118" cy="90" r="29"/>
<circle cx="-115" cy="-93" r="14" fill="#375362"/><circle cx="115" cy="-93" r="14" fill="#375362"/>
<circle cx="-118" cy="90" r="14" fill="#375362"/><circle cx="118" cy="90" r="14" fill="#375362"/>
</g>
<path d="M-115 -93l-31 -43 M115 -93l31 -43M-118 90l-31 43 M118 90l31 43" stroke="#6b95a4" stroke-width="13"/>
<path d="M-115 -93l-31 -43 M115 -93l31 -43M-118 90l-31 43 M118 90l31 43" stroke="#14242e" stroke-width="8"/>
<g fill="#142832">
<circle cx="-146" cy="-136" r="12"/><circle cx="146" cy="-136" r="12"/>
<circle cx="-149" cy="133" r="12"/><circle cx="149" cy="133" r="12"/>
</g>
<path d="M-70 -103L-54 -129H54L70 -103V103L46 129H-46L-70 103Z" fill="#2e4857"/>
<path d="M-56 -71L-39 -89H39L56 -71V85L39 107H-39L-56 85Z" fill="#162c37" stroke="#5d8c98"/>
<rect x="-49" y="-156" width="98" height="58" rx="17" fill="#152733"/>
<rect x="-38" y="-147" width="76" height="29" rx="12" stroke="#446271" fill="#0a1620"/>
<path d="M-27 -133h13 M14 -133h13" stroke="#61f2c1" stroke-width="6"/>
<circle cy="-133" r="6" stroke="#779ba4" fill="#122f3b"/>
<path d="M-23 -76H23M-28 -64H28M-32 -52H32 M-23 111H23" stroke="#59818e" stroke-width="4"/>
<rect x="-46" y="-29" width="92" height="102" rx="11" stroke="#608892" fill="#294854"/>
<path d="M-34 -11H34V52H-34Z" fill="#112832" stroke="#6da5ac"/>
<path d="M-34 1H34M-34 38H34M-20 12h40M-20 25h40" stroke="#567b87"/>
<path d="M-50 -13V2 M50 -13V2 M-50 42V57 M50 42V57" stroke="#ffa659" stroke-width="5"/>
<path d="M-17 90H17" stroke="#61f2c1" stroke-width="4"/>
</g>""",
	"motorcycle":"""<g stroke-linejoin="round" stroke-linecap="round" stroke-width="2" stroke="#92b4bf" fill="#253e4d">
<g fill="#101e2a">
<circle cx="-143" cy="49" r="64"/><circle cx="143" cy="49" r="64"/>
<circle cx="-143" cy="49" r="42" fill="#203b4a"/><circle cx="143" cy="49" r="42" fill="#203b4a"/>
<path d="M-185 49h84M-143 7v84M-173 19l60 60M-173 79l60 -60 M101 49h84M143 7v84M113 19l60 60M113 79l60 -60" stroke="#639098" stroke-width="3"/>
<circle cx="-143" cy="49" r="21"/><circle cx="143" cy="49" r="21"/>
<circle cx="-143" cy="49" r="10" fill="#426570"/><circle cx="143" cy="49" r="10" fill="#426570"/>
</g>
<path d="M-211 18Q-166 -63 -84 1L-93 13Q-154 -41 -203 22Z M93 0Q144 -49 200 5L197 12Q145 -27 101 9Z" fill="#375563"/>
<path d="M-145 50L-41 6 -101 -45L-15 -20 80 -63 50 45 -145 50" stroke="#6994a3" stroke-width="10" fill="none"/>
<path d="M-145 50L-41 6 -101 -45L-15 -20 80 -63 50 45 -145 50" stroke="#142933" stroke-width="6" fill="none"/>
<path d="M33 -37L69 -16 48 42 -20 51 -34 -1 -9 -25Z" fill="#152a38"/>
<path d="M-11 30L-31 -18 -4 -26 11 13 27 -28 55 -19 34 30Z" fill="#294858"/>
<path d="M-22 -11l21 -7M-19 -4l21 -7M-16 3L5 -4M-13 10L8 3M26 -19l20 7M23 -12l20 7M20 -5l20 7M17 2l20 7" stroke="#6f959e" stroke-width="3"/>
<circle cx="11" cy="35" r="27" fill="#0f222d"/><circle cx="11" cy="35" r="18" fill="#3b5966" stroke="#66919c"/>
<path d="M38 7Q84 28 42 66L-59 75 -180 50" fill="none" stroke="#60838d" stroke-width="10"/>
<path d="M-53 61l-118 -29 -12 20 117 32Z" fill="#233b47"/>
<path d="M-160 44l90 24" stroke="#62949f" stroke-width="3"/>
<path d="M-172 -50l45 -12 32 4 32 15H-5L8 -24H-72L-120 -38H-172Z" fill="#172833"/>
<path d="M-165 -43h26" stroke="#ff9158" stroke-width="6"/>
<path d="M-3 -43Q14 -87 56 -77L78 -67Q84 -51 63 -42L29 -29Q-2 -22 -3 -43Z" fill="#396474"/>
<path d="M15 -58L40 -67H62M15 -49L36 -56" stroke="#61f2c1" stroke-width="4"/>
<path d="M143 49L82 -87" stroke="#8aa9b1" stroke-width="12"/>
<path d="M143 49L82 -87" stroke="#2e4a58" stroke-width="6"/>
<path d="M83 -85L71 -113 49 -113 M91 -65L112 -75 131 -63" fill="none" stroke="#90abb7" stroke-width="7"/>
<path d="M93 -79L107 -90 131 -80 133 -59 111 -54Z" fill="#1a2b39"/>
<path d="M131 -78L133 -60" stroke="#53edc0" stroke-width="6"/>
<path d="M62 -113L54 -134 41 -139" fill="none" stroke="#85a5b1" stroke-width="3"/>
<rect x="25" y="-144" width="24" height="12" rx="6" fill="#325565"/>
<circle cx="126" cy="48" r="4" fill="#ffbf6a" stroke="none"/>
</g>"""
}
static var textures={}

static func blueprint(model: String) -> Texture2D:
	if not textures.has(model):
		var raster=Image.new()
		raster.load_svg_from_string(FRAME+DRAWINGS[model]+"</svg>",1.5)
		textures[model]=ImageTexture.create_from_image(raster)
	return textures[model]
