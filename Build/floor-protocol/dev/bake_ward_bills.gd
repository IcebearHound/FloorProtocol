extends SceneTree
## Three spot colours plus the old paper. Draw the survey from the same
## metre coordinates as the bound stage, not an approximate evacuation map.
const TYPE=preload("res://assets/fonts/horror_font.tres")
const SANS=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const NARROW=preload("res://assets/fonts/Oswald-Variable.ttf")
const INK=Color("143937")
const COPPER=Color("b3442b")
const HAZE=Color("839b83")
const BONE=Color("f1e2bf")
const MAIN=Color("29645e")
const MID=Color("e4c89e")
const WIDTH=1024
const SIZE=Vector2i(WIDTH,1440)
const PLATES=["roster","survey","return"]
const Annexes=preload("res://scripts/campaign/safe07_annexes.gd")

class Body extends Node2D:
	var subject=0
	func type(x: float,y: float,width: float,title: String,pt: int,tint: Color,alphabet: Font=SANS,stroke_width:=0.):
		var n=alphabet.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		var at=Vector2(x+(width-n)*.5,y)
		draw_string(alphabet,at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,tint)
		if stroke_width>0.:
			draw_string(alphabet,at+Vector2(stroke_width,0),title,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,tint)
			draw_string(alphabet,at+Vector2(0.,stroke_width),title,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,tint)
	func field(x: float,y: float,w: float,h: float,color: Color):
		draw_rect(Rect2(x,y,w,h),color)
	func ring(at: Vector2,r: float,ink: Color,wd: float):
		draw_arc(at,r,0.,TAU,64,ink,wd,true)
	func clear_sheet():
		field(0,0,1024,1440,BONE)
		draw_rect(Rect2(31,31,962,1378),INK,false,4.)
		draw_rect(Rect2(44,44,936,1352),INK,false,2.)
		for u in [50,974]:
			for v in [50,1390]:
				draw_circle(Vector2(u,v),9.,INK)
	func survey():
		var plan=preload("res://scripts/floor_plan.gd").new()
		plan.define()
		for key in Annexes.DECKS:
			plan.corridors.append(Annexes.footprint(plan,key))
		type(67,168,794,"夜 班 值 守 分 区 图",73,INK,TYPE,1.6)
		field(832,69,121,118,COPPER)
		type(832,159,121,"07",74,BONE,NARROW,1.6)
		field(78,207,870,5,INK)
		# North is -Z. Project before placing the numbered punches.
		var frame=Transform2D(Vector2(9.47,0),Vector2(0,9.47),Vector2(521,842))
		for room in plan.corridors:
			var shape=frame*room
			draw_colored_polygon(shape,HAZE)
		for i in plan.zones.size():
			var zone=plan.zones[i]
			var shape=frame*zone.poly
			var tone=COPPER if i==0 else MAIN
			draw_colored_polygon(shape,tone)
			shape.append(shape[0])
			draw_polyline(shape,INK,3.,true)
			var rect=Rect2(shape[0],Vector2.ZERO)
			for v in shape: rect=rect.expand(v)
			var center=rect.get_center()+{1:Vector2(-4,-13),4:Vector2(-14,0),10:Vector2(-21,-11)}.get(i,Vector2.ZERO)
			draw_circle(center,22.,BONE)
			type(center.x-26,center.y+12,52,"%02d"%(i+1),29,tone,NARROW,1.)
			if i==0:
				draw_polyline(PackedVector2Array([Vector2(299,1039),Vector2(422,1039),center+Vector2(-20,8)]),COPPER,4.)
				type(143,1051,146,"您在此处",31,COPPER,SANS,1.)
		var names=["电梯","接待","安保","休息室","设备仓","观察厅","档案室","核验室","配电室","冷链室","办公区","病区","档案库","泵房"]
		for i in names.size():
			var x=99+i%4*217; var y=1097+i/4*61
			field(x,y,52,44,COPPER if i==0 else INK)
			type(x,y+34,52,"%02d"%(i+1),29,BONE,NARROW)
			type(x+56,y+35,138,names[i],34,INK,SANS,1.)
		draw_line(Vector2(75,1075),Vector2(951,1075),INK,4.)
		type(536,1315,383,"○  认准房间名称",30,COPPER,SANS,1.)
		type(100,1378,824,"检 修 处 印 制　　　　07     /     夜 间 通 道",27,INK)
		plan.free()
	func roster():
		field(75,73,874,107,INK)
		type(75,146,874,"夜  间  来  访   •   请  出  示  证  件",45,BONE,SANS,1.)
		type(48,379,928,"一 证 一 人",146,COPPER,TYPE,3.)
		field(76,439,872,650,MAIN)
		# Two offset impressions of a single visitor in the portrait box.
		# The second red impression crosses the crop line and looks back.
		for i in 57:
			var a=Vector2.from_angle(PI+PI*(i+.5)/57.)
			draw_line(Vector2(521,848)+a*202.,Vector2(521,848)+a*382.,HAZE,1.85,true)
		for i in [1,0]:
			var drift=Vector2(128,-18)*i
			var tone=COPPER if i else INK
			var center=Vector2(429,726)+drift
			draw_circle(center,181.,MID if i else BONE)
			draw_circle(center,158.,tone)
			field(378+drift.x,784+drift.y,100,152,tone)
			draw_colored_polygon(PackedVector2Array([
				Vector2(114,1073),Vector2(150,986),Vector2(379,883),
				Vector2(482,883),Vector2(707,985),Vector2(736,1073)]) if not i else
				PackedVector2Array([Vector2(393,965),Vector2(561,887),Vector2(689,887),Vector2(903,988),Vector2(935,1073),Vector2(335,1073)]),tone)
			if i:
				var eye=center+Vector2(101,-18)
				var almond=PackedVector2Array()
				for n in 44:
					var a=TAU*n/44.
					almond.append(eye+Vector2(54*cos(a),sin(a)*(28.-13.*absf(cos(a)))-cos(a)*3.))
				draw_colored_polygon(almond,BONE)
				draw_circle(eye,17.,INK)
				draw_circle(eye+Vector2(4,-5),4.,BONE)
				draw_arc(eye+Vector2(5,25),64.,PI+.74,TAU-.73,40,INK,5.,true)
			else:
				field(266,694,325,54,COPPER)
				type(266,732,325,"0  7   —   0  1  7",28,BONE,SANS,1.)
		for u in [-1,1]:
			for v in [-1,1]:
				var corner=Vector2(424+313*u,785+265*v)
				draw_polyline(PackedVector2Array([corner-Vector2(44*u,0),corner,corner-Vector2(0,44*v)]),BONE,7.)
		type(37,1209,950,"不 得 代 人 应 答",80,INK,TYPE,2.)
		type(48,1315,928,"证件若有重号，请交值班员复核。",44,INK,SANS,1.)
		field(75,1345,874,6,INK)
		type(88,1382,848,"夜 班 接 待 处　　　•　　　核 验 联　第 〇 七 号",24,COPPER)
	func bleed():
		field(68,67,888,169,COPPER)
		type(68,185,888,"泵 房 停 机 顺 序",78,BONE,TYPE,2.)
		field(84,266,855,650,INK)
		for i in 2:
			var origin=Vector2(320+i*386,557)
			var ink=MID if i==0 else BONE
			var step=-1 if i else 1
			draw_line(origin+Vector2.UP*286,origin+Vector2.DOWN*349,MAIN,74.)
			draw_circle(origin,135.,INK)
			ring(origin,101.,ink,22.)
			for j in 3:
				var axis=Vector2.from_angle(TAU*j/3.+.3)
				draw_line(origin+axis*20.,origin+axis*97.,ink,14.)
			draw_circle(origin,26.,ink)
			draw_arc(origin,148.,-.32,PI+.32,45,ink,12.,true)
			var end=origin+Vector2(-142*step,-44)
			draw_colored_polygon(PackedVector2Array([end-Vector2(19,1),end+Vector2(19,1),end+Vector2(12*step,-37)]),ink)
			field(origin.x-111,763,222,97,ink)
			type(origin.x-111,835,222,"关" if not i else "开",71,INK,TYPE,1.8)
			type(origin.x-91,368,182,"0"+str(i+1),64,ink,NARROW)
		for i in 3:
			var y=964+i*126
			field(110,y,130,106,MAIN if i!=2 else COPPER)
			type(110,y+83,130,"%02d"%(i+1),71,BONE,NARROW)
			type(251,y+79,666,["关闭进水阀","打开泄压阀","合上旁路"][i],68,INK,SANS,2.)
		type(65,1378,896,"循 环 泵 房　　　／　　　夜 班 作 业 牌",25,INK)
	func _draw():
		clear_sheet()
		match subject:
			0: roster()
			1: survey()
			_: bleed()

func _initialize(): paint.call_deferred()

func paint():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): quit(2); return
	var view=SubViewport.new()
	view.size=SIZE; view.disable_3d=true
	var p=Body.new()
	view.add_child(p); root.add_child(view)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var status=OK
	for i in PLATES.size():
		p.subject=i
		p.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image=view.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if "--proofs" in OS.get_cmdline_user_args(): image.save_webp(out.path_join(PLATES[i]+".webp"),true,.95)
		image.generate_mipmaps()
		if image.compress(Image.COMPRESS_S3TC)!=OK: status=ERR_CANT_CREATE; break
		status=ResourceSaver.save(ImageTexture.create_from_image(image),out.path_join(PLATES[i]+".res"),ResourceSaver.FLAG_COMPRESS)
		print("NIGHT_PRINT ",PLATES[i]," ",error_string(status))
		if status!=OK: break
	view.queue_free()
	quit(status)
