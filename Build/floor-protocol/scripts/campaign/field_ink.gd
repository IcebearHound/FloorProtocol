extends RefCounted
## Feather the contrast just under the type, never across the scene.
## The nine-slice keeps a constant penumbra as the objective wraps.
static var shadow: StyleBoxTexture
static var tint: Texture2D
static var base: Texture2D

# One continuous fade to the screen edge. Four independently blurred
# rectangles make an especially conspicuous staircase against a bright sky.
static func corner(canvas: CanvasItem,area: Rect2,bottom=false):
	if not tint:
		var picture=Image.create_empty(128,72,false,Image.FORMAT_RGBA8)
		for i in 128:
			for j in 72:
				var x=i/127.; var y=j/71.
				var u=maxf(0.,(x-.57)/.43)
				var v=maxf(0.,(y-.44)/.56)
				var falloff=1.-smoothstep(0.,1.,sqrt(u*u+v*v))
				var opacity=(.70-.115*x-.063*y)*falloff
				picture.set_pixel(i,j,Color(.023,.044,.053,opacity))
		tint=ImageTexture.create_from_image(picture)
		picture.flip_y()
		base=ImageTexture.create_from_image(picture)
	canvas.draw_texture_rect(base if bottom else tint,area,false)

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
