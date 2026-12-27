extends SceneTree
## Six carbon copies from the same emergency roster. The wall sheet and
## the close reading use the very same pressed image, including the pencil.
const BIG=preload("res://assets/fonts/horror_font.tres")
const SANS=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const NUM=preload("res://assets/fonts/Oswald-Variable.ttf")
const INK=Color("223e44")
const LEAD=Color("1b2731")
const RED=Color("a33826")
const PAPER=Color("e8dab8")
const SILT=Color("827965")
const BAY=Color("546c67")
const SIZE=Vector2i(896,928)
const ORDERS=[
	["接待","齐师傅，别再给我领卡了。","我数过，匣子里正好八张。","滚筒自己跳了一格。","第九张，签的是我的字。"],
	["安保","替班钟修好了，别拔插头。","昨晚那东西从背后掐住我，","柜子里有人替我喊了声「到」。","它松了手，去拉柜门了。"],
	["医务","今天拆了两副石膏。","病人和家属长得一模一样。","我说把手环还给病人。","两只右手都伸了过来。"],
	["休息室","我没去食堂。饭票还在。","回去时，碗是热的。","筷子给我摆在了左边。","我伤了右手，没跟人说过。"],
	["档案","退回的底片，请勿裁切。","窗外和屋里都得留着。","昨天洗坏一张，剪去半边。","剩下那个人就挪到了正中。"],
	["核验","前面那个人替我坐了末班车。","上车前还跟我借了支笔。","车开了，我在站台上等。","左手还维持着递笔的姿势。"]
]
class Sheet extends Node2D:
	var index=0
	var rng=RandomNumberGenerator.new()
	func text(at: Vector2,copy: String,px: int,ink: Color,font: Font=SANS,weight:=0.):
		var end=at.x+font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if end>876.:
			push_error("Slip overset: "+copy)
		draw_string(font,at,copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
		if weight:
			draw_string(font,at+Vector2(weight,0),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
			draw_string(font,at+Vector2(0,weight),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
	func box(x,y,w,h,ink):
		draw_rect(Rect2(x,y,w,h),ink)
	func stroke(a: Vector2,b: Vector2,ink: Color,w: float):
		var mid=(a+b)*.5+Vector2(rng.randf_range(-4.,4.),rng.randf_range(-3.,3.))
		draw_polyline(PackedVector2Array([a,mid,b]),ink,w,true)
	func seal(at: Vector2):
		draw_set_transform(at,-.175+index*.047)
		for radius in [81.,70.]: draw_arc(Vector2.ZERO,radius,0,TAU,65,Color(RED,.77),5. if radius>75 else 2.,true)
		text(Vector2(-43,10),"09",68,RED,NUM,2.)
		text(Vector2(-32,49),"代 班",26,RED,BIG,1.)
		for j in 82:
			var theta=rng.randf()*TAU
			draw_circle(Vector2.from_angle(theta)*rng.randf_range(69.,86.),rng.randf_range(.3,3.),Color(PAPER,.5))
		draw_set_transform(Vector2.ZERO)
	func _draw():
		rng.seed=633+12*index
		var slip=ORDERS[index]
		box(0,0,SIZE.x,SIZE.y,PAPER)
		for x in [12.,27.,843.,862.]:
			draw_line(Vector2(x,0),Vector2(x,SIZE.y),Color(SILT,.29),1.)
		for i in 180:
			var at=Vector2(rng.randf()*SIZE.x,rng.randf()*SIZE.y)
			draw_line(at,at+Vector2(0,rng.randf()*114),Color(SILT,.06),rng.randf()*2.)
		var stain=Vector2(640+index*23,636)
		for j in 14:
			draw_arc(stain+Vector2(rng.randf()*2.,rng.randf()*2.),132.-j*1.5,.53+index/4.,5.2+index/4.,74,Color(Color("705443"),rng.randf()*.076),2.)
		text(Vector2(56,94),"夜 班 交 接 簿",52,INK,BIG,1.25)
		text(Vector2(574,89),"07   /   ",34,BAY,NUM)
		text(Vector2(661,89),slip[0],34,INK)
		box(56,118,784,6,INK); box(56,129,784,2,INK)
		text(Vector2(62,189),"留 言",29,RED,SANS,1.)
		text(Vector2(672,190),"NO.  0"+str(index+1),33,RED,NUM,1.)
		for j in 4:
			var y=275+101*j
			box(61,y+19,770,2,Color(BAY,.46))
			var line=slip[j+1]
			var size=mini(52,floori(756./line.length()))
			var tilt=(rng.randf()-.52)*.021
			draw_set_transform(Vector2(rng.randf_range(66,89),y),tilt)
			text(Vector2.ZERO,line,size,LEAD,BIG,1.26)
			draw_set_transform(Vector2.ZERO)
		var k=[0,1,3,2,1,3][index]
		stroke(Vector2(78,286+k*101),Vector2(268,290+k*101),Color(RED,.79),3.)
		box(57,664,783,2,BAY)
		for j in 9:
			var x=61+62*j
			draw_rect(Rect2(x,706,49,62),BAY if j<8 else RED,false,2.5)
			text(Vector2(x+12,750),str(j+1),39,RED if j==8 else BAY,NUM,1.5)
			if j==8: continue
			var pen=Color(INK,.72)
			stroke(Vector2(x+6,741),Vector2(x+23,763),pen,4.)
			stroke(Vector2(x+23,763),Vector2(x+62,694+rng.randf()*13),pen,4.)
		text(Vector2(62,842),"替班钟：九号灯亮，立即松手。",37,RED,SANS,1.)
		seal(Vector2(741,771))
		for x in range(40,853,11): box(x,887,6,3,Color(BAY,.76))
		for i in 2300:
			var c=Color(SILT,rng.randf_range(.025,.18))
			box(rng.randf()*SIZE.x,rng.randf()*SIZE.y,rng.randf()*2.7,rng.randf()*2.,c)

func _initialize(): run.call_deferred()

func run():
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty(): quit(2); return
	var proof=SubViewport.new()
	proof.size=SIZE; proof.disable_3d=true
	var page=Sheet.new()
	proof.add_child(page); root.add_child(proof)
	proof.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for i in ORDERS.size():
		page.index=i
		page.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var path=out.path_join("slip_0"+str(i+1))
		var img=proof.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if "--proofs" in OS.get_cmdline_user_args(): img.save_webp(path+".webp",true,.953)
		img.generate_mipmaps()
		if img.compress(Image.COMPRESS_S3TC)!=OK: quit(3); return
		var status=ResourceSaver.save(ImageTexture.create_from_image(img),path+".res",ResourceSaver.FLAG_COMPRESS)
		print("CARRY ",i," ",error_string(status))
		if status!=OK: quit(status); return
	proof.queue_free()
	quit()
