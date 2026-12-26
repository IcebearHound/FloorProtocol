extends RefCounted
## Feather the contrast just under the type, never across the scene.
## The nine-slice keeps a constant penumbra as the objective wraps.
static var shadow: StyleBoxTexture

static func shade(canvas: CanvasItem,area: Rect2):
	if not shadow:
		const R=32
		var map=Image.create_empty(2*R+1,2*R+1,false,Image.FORMAT_RGBA8)
		for y in map.get_height():
			for x in map.get_width():
				var distance=Vector2(x-R,y-R).length()
				map.set_pixel(x,y,Color(.023,.038,.046,.44*(1.-smoothstep(0.,R,distance))))
		shadow=StyleBoxTexture.new()
		shadow.texture=ImageTexture.create_from_image(map)
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			shadow.set_texture_margin(side,R)
			shadow.set_expand_margin(side,R)
	canvas.draw_style_box(shadow,area)
