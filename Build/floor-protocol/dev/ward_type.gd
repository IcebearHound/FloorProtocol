extends SceneTree
## Plate transfer 4:1. Original CJK type and wayfinding dies, with a shared
## margin between exposures for trilinear minification on narrow leaves.
const Register=preload("res://scripts/ward_routes.gd")
const Type=preload("res://assets/fonts/horror_font.tres")
const Marks=preload("res://scripts/campaign/wayfinding.gd")
const SIZE=Vector2i(768,192)

class Sheet extends Node2D:
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,4*SIZE),Color.BLACK)
		var slot=0
		for key in Register.PLATES:
			var card=Register.PLATES[key]
			var origin=Vector2(slot%4,slot/4)*Vector2(SIZE)
			var icon=Marks.icon(card[1])
			draw_texture_rect(icon,Rect2(origin+Vector2(40,36),Vector2(120,120)),false)
			draw_line(origin+Vector2(192,32),origin+Vector2(192,160),Color.WHITE,4.,true)
			var letters=card[0]
			var n=letters.length()
			var pts=mini(108,int(504./n))
			var width=minf(489.,pts*1.17*n)
			for i in n:
				var center=origin+Vector2(469.-width*.5+(i+.5)*width/n,96.)
				var cell=Type.get_string_size(letters[i],HORIZONTAL_ALIGNMENT_LEFT,-1,pts)
				var baseline=center-cell*.5+Vector2(0,Type.get_ascent(pts)-pts*.303-2.)
				for stroke in [Vector2.ZERO,Vector2(1.45,0.),Vector2(0.,.98)]:
					draw_string(Type,baseline+stroke,letters[i],HORIZONTAL_ALIGNMENT_LEFT,-1,pts)
			slot+=1

func _initialize():
	process.call_deferred()

func process():
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var view=SubViewport.new()
	view.size=SIZE*4
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.add_child(Sheet.new())
	root.add_child(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image=view.get_texture().get_image()
	var error=ERR_CANT_CREATE
	if image and not path.is_empty():
		image.convert(Image.FORMAT_L8)
		image.generate_mipmaps()
		var t=ImageTexture.create_from_image(image)
		error=ResourceSaver.save(t,path.path_join("letterpress.res"),ResourceSaver.FLAG_COMPRESS)
	print("NIGHT_WARD ",view.size," type atlas ",error_string(error))
	view.queue_free()
	quit(error)
