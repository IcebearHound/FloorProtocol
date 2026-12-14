extends RefCounted
## Normalize the visible UI-pack glyph, not its transparent SVG canvas.
## Decode the source SVG directly so a newly added icon also works before
## an editor import, and exported packages retain the same raster fallback.
static var cache={}
const SIZE=Vector2i(50,30)
static func texture(key: String) -> Texture2D:
	if cache.has(key): return cache[key]
	var path="res://assets/ui/community_os/juxin_wallet.svg" if key=="wallet" else "res://assets/ui/library_icons/"+key+".svg"
	var svg=FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var image=Image.new()
	if not svg.is_empty(): image.load_svg_from_string(svg,4.0)
	elif ResourceLoader.exists(path):
		var imported=load(path) as Texture2D
		if imported!=null: image=imported.get_image()
	if not image.is_empty():
		var used=image.get_used_rect(); var glyph=image.get_region(used)
		var ratio=minf(float(SIZE.x*4-4)/used.size.x,float(SIZE.y*4-8)/used.size.y)
		glyph.resize(maxi(1,roundi(used.size.x*ratio)),maxi(1,roundi(used.size.y*ratio)),Image.INTERPOLATE_LANCZOS)
		var canvas=Image.create_empty(SIZE.x*4,SIZE.y*4,false,Image.FORMAT_RGBA8); canvas.fill(Color.TRANSPARENT)
		canvas.blit_rect(glyph,Rect2i(Vector2i.ZERO,glyph.get_size()),(canvas.get_size()-glyph.get_size())/2)
		cache[key]=ImageTexture.create_from_image(canvas); return cache[key]
	return null
