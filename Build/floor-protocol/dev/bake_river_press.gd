extends SceneTree
## Two screens of the original workers' housing mark. R is vermilion;
## G is Prussian blue. The cedar grain erodes both inks on the actual wall.
const TYPE=preload("res://assets/fonts/NotoSerifSC-Variable.ttf")
const SMALL=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const SIZE=Vector2i(1536,448)
const R=Color.RED
const G=Color.GREEN
const PAPER=Color.BLACK
var sheet: Node2D

func _initialize():
	if DisplayServer.get_name()=="headless" or OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty():
		quit(2); return
	call_deferred("bake")

func carve():
	sheet.draw_rect(Rect2(Vector2.ZERO,SIZE),PAPER)
	# Reeds, a sawtooth roof and two currents in a single cut ring.
	var centre=Vector2(217,222)
	sheet.draw_arc(centre,187,-PI,PI,144,R,16.,true)
	sheet.draw_arc(centre,207,-PI,PI,144,R,4.,true)
	sheet.draw_circle(Vector2(272,139),51.,R)
	var yard=PackedVector2Array([Vector2(82,236),Vector2(90,197),Vector2(125,197),Vector2(132,92),Vector2(159,92),
		Vector2(164,195),Vector2(217,161),Vector2(217,195),Vector2(287,161),Vector2(287,195),
		Vector2(342,171),Vector2(351,237),Vector2(347,248),Vector2(93,248)])
	sheet.draw_polyline(yard,PAPER,18.,true)
	sheet.draw_colored_polygon(yard,R)
	for i in 8:
		sheet.draw_rect(Rect2(111+28*i,215,15,19),PAPER)
	for i in 3:
		var wave=PackedVector2Array()
		var w=135.-i*i*9.
		for j in 101:
			var x=-w+2.*w*j/100.
			wave.append(centre+Vector2(x,52.+i*26.+8.*sin(x*.048+.15)))
		sheet.draw_polyline(wave,R,14.,true)
	for i in 3:
		var start=Vector2(480+i*365,284)
		sheet.draw_string_outline(TYPE,start,"槐荫里"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,276,6,G)
		sheet.draw_string(TYPE,start,"槐荫里"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,276,G)
	for i in 4:
		var start=Vector2(770+i*115,408)
		sheet.draw_string_outline(SMALL,start,"职工宿舍"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,72,2,G)
		sheet.draw_string(SMALL,start,"职工宿舍"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,72,G)
	for x in [492,1237]:
		sheet.draw_rect(Rect2(x,369,230,9),G)
		sheet.draw_rect(Rect2(x,387,230,4),G)

func bake():
	var view=SubViewport.new()
	view.size=SIZE
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	root.add_child(view)
	sheet=Node2D.new()
	sheet.draw.connect(carve)
	view.add_child(sheet)
	await RenderingServer.frame_post_draw
	var print_data=view.get_texture().get_image()
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	print_data.save_png(path.path_join("print.png"))
	print_data.convert(Image.FORMAT_RG8)
	print_data.generate_mipmaps()
	var screen=ImageTexture.create_from_image(print_data)
	screen.resource_name="槐荫里 · 职工宿舍"
	quit(ResourceSaver.save(screen,path.path_join("river_press.res"),ResourceSaver.FLAG_COMPRESS))
