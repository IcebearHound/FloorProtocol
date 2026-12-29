extends RefCounted
static var cached: Texture2D
static var cell_icon: Texture2D

static func cell() -> Texture2D:
	if cell_icon: return cell_icon
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="192" height="160" viewBox="0 0 192 160">
	<g transform="rotate(-12 96 80)" stroke-linejoin="round">
	<path d="M47 132 29 114V34L44 23H137L158 43V119L144 132Z" stroke="#121f2b" stroke-width="7" fill="#304855"/>
	<path d="M32 34 47 25H135L151 39 133 47H47Z" fill="#7c9ba8"/>
	<path d="M32 34 50 49V127L32 111Z" fill="#11202a"/>
	<path d="M49 46H144Q155 46 155 57V118Q155 130 144 130H51Z" fill="#263541" stroke="#a8bcc3" stroke-width="3"/>
	<rect x="58" y="55" width="88" height="65" rx="7" fill="#10232c"/>
	<path d="M89 63 70 89H84L77 109 103 81H89L98 63Z" fill="#67ffc1"/>
	<path d="M112 70h24m-24 11h24m-24 11h24m-24 11h24" stroke="#67ffc1" stroke-width="6"/>
	<path d="M61 32l9 7m7-7 9 7m7-7 9 7m7-7 9 7" stroke="#ffca62" stroke-width="6"/>
	</g></svg>"""
	var image=Image.new()
	image.load_svg_from_string(svg)
	cell_icon=ImageTexture.create_from_image(image)
	return cell_icon

static func texture() -> Texture2D:
	if cached: return cached
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="192" height="160" viewBox="0 0 192 160">
	<g stroke="#142326" stroke-width="16" stroke-linecap="round"><path d="M41 38L151 122M41 122L151 38"/></g>
	<path d="M41 38L151 122M41 122L151 38" stroke="#81abae" stroke-width="7"/>"""
	for x in [41,151]:
		for y in [38,122]:
			svg+='<g transform="translate(%d %d)"><circle r="32" fill="#75adc5" fill-opacity=".13" stroke="#6b8e91" stroke-width="3"/>'%[x,y]
			svg+='<path d="M-30 13L-25 4L30 -13L24 -3Z" fill="#dee7db"/><circle r="9" fill="#243137"/><circle r="6" fill="%s"/></g>'%("#ff714c" if x==41 else "#65ffd4")
	svg+="""<rect x="70" y="34" rx="12" width="52" height="92" fill="#203139" stroke="#b5cfca" stroke-width="3"/>
	<rect x="76" y="44" rx="5" width="40" height="46" fill="#eaa43c"/><path stroke="#784a26" stroke-width="6" d="M76 55H116 M76 78H116"/>
	<circle cx="96" cy="108" r="11" fill="#15242e" stroke="#758b90" stroke-width="3"/><circle cx="93" cy="105" r="4" fill="#87ebfc"/></svg>"""
	var image=Image.new()
	image.load_svg_from_string(svg)
	cached=ImageTexture.create_from_image(image)
	return cached
