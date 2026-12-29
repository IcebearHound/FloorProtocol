extends RefCounted
## Stroke icons are rasterized once, in white, so selected states only tint them.
const PATHS={
	"phone":"M15 4h18q4 0 4 4v32q0 4-4 4H15q-4 0-4-4V8q0-4 4-4Z M20 38h8 M20 5h8",
	"timer":"M43 25a19 19 0 1 1-38 0a19 19 0 1 1 38 0 M24 13v12l9 5",
	"bolt":"M29 3 9 28h13l-3 17 20-26H26Z",
	"cell":"M7 13h32v22H7q-3 0-3-3V16q0-3 3-3Z M44 20v8 M23 18l-5 6h7l-5 6",
	"dock":"M4 33 11 20h5 M32 20h5l7 13v6H4Z M5 33h38 M18 5v20M30 5v20 M18 15h12",
	"rth":"M9 20v-9H1 M9 11l9 9 M13 38a18 18 0 1 0-4-27 M24 15v18 M17 22l7-7 7 7",
	"manual":"M9 33 6 20q-1-5 3-5t7 8V8q0-5 5-4t3 6 M24 20V7q1-5 5-4t3 6v13 M32 23V13q1-5 5-4t3 6v14q-1 8-7 14H19Z",
	"next":"M19 9 34 24 19 39",
	"back":"M29 9 14 24 29 39",
	"close":"M12 12 36 36 M36 12 12 36",
	"help":"M44 24A20 20 0 1 1 4 24A20 20 0 1 1 44 24 M17 18a7 7 0 1 1 10 6q-3 2-3 4 M24 34v1",
	"quad":"M10 10 38 38 M10 38 38 10 M16 10a6 6 0 1 1-12 0a6 6 0 1 1 12 0 M44 10a6 6 0 1 1-12 0a6 6 0 1 1 12 0 M16 38a6 6 0 1 1-12 0a6 6 0 1 1 12 0 M44 38a6 6 0 1 1-12 0a6 6 0 1 1 12 0",
	"launch":"M6 36v5h36v-5 M24 32V6 M13 17 24 6 35 17",
	"cargo":"M5 14 24 4 43 14 43 34 24 44 5 34Z M5 14 24 24 43 14 M24 24v20 M15 9l19 10v8",
	"pack":"M4 22 24 5 44 22 M10 18v23h28V18 M24 18v15 M17 26l7 7 7-7",
	"gimbal":"M4 19V6h13 M31 6h13v13 M44 29v13H31 M17 42H4V29 M24 14v20 M16 26l8 8 8-8",
	"level":"M4 19V6h13 M31 6h13v13 M44 29v13H31 M17 42H4V29 M6 24h12 M30 24h12 M24 21v6",
	"grid":"M5 6H43V42H5Z M18 7v34 M30 7v34 M6 18h36 M6 30h36",
	"more":"M11 18 24 31 37 18",
	"radio":"M4 21a20 20 0 0 1 40 0 M11 21a13 13 0 0 1 26 0 M20 21a4 4 0 1 1 8 0 4 4 0 1 1-8 0 M22 25l-5 17 M26 25l5 17 M19 36h10",
	"down":"M6 38h36 M24 4v26 M14 20l10 10 10-10",
	"mode":"M5 36a21 21 0 1 1 38 0 M24 30l10-13 M27 30a3 3 0 1 0-6 0 3 3 0 1 0 6 0 M10 28h3 M24 13v3 M35 28h3",
	"shop":"M6 15h36l-2 27H8Z M16 19v-8a8 8 0 0 1 16 0v8",
	"hide":"M4 19V6h13 M31 6h13v13 M44 29v13H31 M17 42H4V29",
	"height":"M6 39h36 M24 31V7 M14 17 24 7 34 17",
	"distance":"M4 24h40 M13 15l-9 9 9 9 M35 15l9 9-9 9",
	"vertical":"M24 5v38 M15 14l9-9 9 9 M15 34l9 9 9-9",
	"horizontal":"M6 16h18 M4 24h33 M6 32h18 M31 12l12 12-12 12",
}
static var cache={}

static func icon(key: String) -> Texture2D:
	if not cache.has(key):
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><path d="%s" fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="3.4"/></svg>'%PATHS[key]
		var raster=Image.new()
		raster.load_svg_from_string(svg)
		cache[key]=ImageTexture.create_from_image(raster)
	return cache[key]

static func blueprint() -> Texture2D:
	if cache.has("plan"): return cache.plan
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="520" height="420" viewBox="-260 -210 520 420">
	<g fill="none" stroke="#548690" stroke-width="1">
	<circle r="167" stroke-dasharray="3 9"/><circle r="182" opacity=".38"/>
	<path d="M-250 0h500 M0-200v400 M-224-175h12 M-218-181v12 M224-175h-12 M218-181v12 M-224 175h12 M-218 181v-12 M224 175h-12 M218 181v-12"/>
	</g>
	<path d="M-140-106 140 106M-140 106 140-106" stroke="#162934" stroke-width="26"/>
	<path d="M-140-106 140 106M-140 106 140-106" stroke="#446272" stroke-width="18"/>
	<path d="M-140-106 140 106M-140 106 140-106" stroke="#1b2e3a" stroke-width="9"/>"""
	for x in [-140,140]:
		for y in [-106,106]:
			svg+='<g transform="translate(%d %d)">'%[x,y]
			svg+="""<circle r="79" fill="#1b404e" fill-opacity=".4" stroke="#447582"/>
			<circle r="74" fill="none" stroke="#79c4c0" stroke-dasharray="2 9" opacity=".64"/>
			<circle r="23" fill="#0d1c28" stroke="#759aa7" stroke-width="2"/>"""
			for i in 3:
				svg+='<path transform="rotate(%d)" d="M-4 4 C-19-8 -73 6 -69 15 Q-68 22 -27 17 L6 5Z" fill="#395666" stroke="#97b6c4"/>'%(i*120+(32 if x*y>0 else -50))
			svg+='<circle r="12" fill="#0c1c25" stroke="#608591" stroke-width="4"/><circle r="5" fill="%s"/></g>'%("#ff9855" if x<0 else "#54f5c6")
	svg+="""<g stroke-width="2">
	<path d="M-48-36-35-79H35L48-36 40 56 26 80H-26L-40 56Z" stroke="#95b5be" fill="#293e4d"/>
	<path d="M-36-24-24-53H24L36-24 31 46 21 67H-21L-31 46Z" stroke="#6d96a3" fill="#10232f"/>
	<rect x="-24" y="-84" width="48" height="22" rx="7" stroke="#78bfcd" fill="#0a151b"/>
	<path d="M-14-76h28M-9-70H9" stroke="#54f5c6"/>
	<path d="M-24 6h48v36h-48Z M-24 13h48 M-24 35h48" stroke="#566f7c" fill="#243c46"/>
	<path d="M-17 21h34M-17 27h34" stroke="#678b96"/>
	<path d="M-11-19 0-33 11-19 0-24Z" fill="#46ecbd"/>
	<path d="M-14 53H14" stroke="#4bf7c0" stroke-width="4"/>
	</g></svg>"""
	var raster=Image.new()
	raster.load_svg_from_string(svg,1.5)
	cache.plan=ImageTexture.create_from_image(raster)
	return cache.plan
