extends Control

var game: Node
var channel=0
var compact=false
var font: Font
var elapsed=0.0
var tick=0.0
var ink=Color("cbc5be")
const TITLES=["中央走廊", "来访接待", "备用配电", "授权档案", "废弃办公区", "隔离病区", "密集档案库", "循环泵房"]

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")

func _process(delta):
	elapsed+=delta
	tick+=delta
	# A SubViewport does not inherit its Node3D owner's visibility. The fixed
	# facility screen must stop redrawing while the neighborhood replaces it.
	if not is_visible_in_tree(): return
	if compact and game and is_instance_valid(game.world) and not game.world.is_visible_in_tree(): return
	if tick>=.12:
		tick=0
		if compact and game and is_instance_valid(game.monitoring):
			var p=game.local_player
			channel=p.channel if is_instance_valid(p) and p.monitor and game.monitoring.fixed(p) else int(elapsed/7)%8
		queue_redraw()

func line(a: Vector2,b: Vector2,color: Color=Color("8c8986"),width: float=2):
	draw_line(a,b,color,width,true)

func limb(a: Vector2,b: Vector2,color: Color,width: float):
	draw_line(a,b,color,width,true)
	draw_circle(a,width*.5,color,true,-1,true)
	draw_circle(b,width*.5,color,true,-1,true)

func caption(pos: Vector2,value: String,size_px: int=18,color: Color=Color("cbc5be")):
	draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,color)

func person(foot: Vector2,s: float,red: bool=false,crouch: bool=false,badge: bool=false,walk: bool=false,index: int=0):
	beam([foot+Vector2(-11,0)*s,foot+Vector2(12,0)*s,foot+Vector2(49,10)*s,foot+Vector2(24,12)*s],Color("00070688"))
	if red:
		# Keep the safety-sign vocabulary; break the proportions rather than
		# replacing the feed with a conventional monster portrait.
		var bone=Color("bfaa95")
		var drift=sin(floor(elapsed*3)*.29+index)*2
		var skull=foot+Vector2(-12+drift,-115)*s
		var shoulder=foot+Vector2(0,-79)*s
		var pelvis=foot+Vector2(-3,-40)*s
		draw_circle(skull,10*s,bone,true,-1,true)
		limb(skull+Vector2(3,9)*s,shoulder,bone,5*s)
		limb(shoulder,pelvis,bone,11*s)
		limb(shoulder+Vector2(-5,0)*s,foot+Vector2(-20,-50)*s,bone,5*s)
		limb(foot+Vector2(-20,-50)*s,foot+Vector2(-30,-6)*s,bone,4*s)
		limb(shoulder+Vector2(5,0)*s,foot+Vector2(26,-33)*s,bone,5*s)
		limb(foot+Vector2(26,-33)*s,foot+Vector2(21,-4)*s,bone,4*s)
		limb(pelvis,foot+Vector2(-9,0)*s,bone,6*s)
		limb(pelvis,foot+Vector2(12,0)*s,bone,6*s)
		draw_circle(skull+Vector2(-4,-2)*s,2.8*s,Color("0a1215"))
		draw_circle(skull+Vector2(4,-3)*s,2.8*s,Color("0a1215"))
		return
	var color=LIGHT
	var motion=sin(floor(elapsed*8)*.55+index)*9 if walk else 0.0
	var head=foot+Vector2(1,-78 if not crouch else -40)*s
	draw_circle(head,13*s,color,true,-1,true)
	var chest=foot+Vector2(0,-55 if not crouch else -24)*s
	var hip=foot+Vector2(0,-31 if not crouch else -19)*s
	limb(chest,hip,color,20*s)
	limb(chest+Vector2(-10,0)*s,hip+Vector2(-19+motion*.4,-2)*s,color,8*s)
	limb(chest+Vector2(10,0)*s,chest+Vector2(25,3)*s if badge else hip+Vector2(19-motion*.4,-2)*s,color,8*s)
	if badge: draw_rect(Rect2(chest+Vector2(21,-7)*s,Vector2(13,17)*s),Color("dddbc2"))
	limb(hip+Vector2(-6,0)*s,foot+Vector2(-10+motion,0)*s,color,9*s)
	limb(hip+Vector2(6,0)*s,foot+Vector2(10-motion,0)*s,color,9*s)

func _draw():
	if not font or not game or not is_instance_valid(game.monitoring): return
	var m=game.monitoring
	var sample=m.feed(channel)
	draw_set_transform(Vector2.ZERO,0,size/Vector2(760,480))
	draw_rect(Rect2(0,0,760,480),Color("0a1215"))
	draw_rect(Rect2(1,1,758,478),Color("415455"),false,2)
	caption(Vector2(22,31),"CH-%02d / %s" % [channel+1,m.TITLES[channel]],20)
	caption(Vector2(608,30),"姿态重建",16,STEEL)
	line(Vector2(20,47),Vector2(740,47),Color("464548"))
	var t=float(game.state.get("elapsed",0))
	if sample.offline:
		for y in range(66,390,7): line(Vector2(22,y),Vector2(737,y),Color(0.273,0.266,0.271,.15),1)
		caption(Vector2(232,220),"图 像 链 路 已 切 断",28,Color("b9a57c"))
		caption(Vector2(250,265),"重新接线  /  %02d 秒" % ceili(m.reboot_left(channel)),22)
		caption(Vector2(206,328),"此时段没有画面。不要据此判断安全。",17,Color("918e8b"))
	else:
		_draw_room()
		var entities=sample.entities.duplicate()
		entities.sort_custom(func(a,b): return a.pos.z<b.pos.z)
		var index=0
		for item in entities:
			var pos=item.pos
			var a=m.AREAS[channel]
			var xx=clampf((pos.x-a.position.x)/a.size.x,0,1)
			var depth=clampf((pos.z-a.position.y)/a.size.y,0,1)
			var foot=Vector2(90+xx*580,270+depth*98)
			var scale_p=.63+depth*.32
			if channel==0:
				foot=Vector2(clampf(380+pos.x*(8+depth*7),56,676),190+depth*179)
				scale_p=.36+depth*.48
			var intrusion=float(item.get("intrusion",-1))
			if intrusion>=0:
				scale_p*=1+intrusion*.7
			person(foot,scale_p,item.odd or intrusion>.72,item.crouch,item.badge,item.moving,index)
			if item.odd:
				draw_rect(Rect2(foot+Vector2(-28,-106)*scale_p,Vector2(62,113)*scale_p),Color("c47961"),false,1)
				caption(foot+Vector2(-30,21),"姿态异常",15,Color("ffb493"))
			elif item.badge:
				caption(foot+Vector2(-24,17),item.label,12,Color("c4c4a0"))
			index+=1
		if m.lamp_visible(channel):
			draw_circle(Vector2(375,92),9,Color("ebecd4"))
			caption(Vector2(397,98),"现场回灯",15,Color("ebecd4"))
		var lure=game.state.get("noise_active",false) or game.state.get("noise_at",0)>t
		if lure and m.region(game.state.get("noise_pos",Vector3.ZERO))==channel:
			caption(Vector2(23,83),"扬声器 / 播放中" if game.state.get("noise_active",false) else "扬声器 / 延迟启动",16,Color("d3b47b"))
		for y in range(53,401,4): line(Vector2(22,y),Vector2(738,y),Color(0,0,0,.14),1)
		# A slow tracking fault, not a full-screen strobe.
		var sweep=fmod(elapsed*13,344)+55
		line(Vector2(22,sweep),Vector2(738,sweep),Color(0.602,0.587,0.598,.09),3)
	line(Vector2(20,404),Vector2(740,404),Color("464548"))
	var stamp=float(sample.time)
	caption(Vector2(24,438),"影像 %02d:%02d:%02d" % [int(stamp)/60,int(stamp)%60,int(stamp*4)%4],22)
	caption(Vector2(285,435),"人形 %02d / 举证 %02d" % [sample.count,sample.badged],17)
	var status=m.probe_status(channel)
	caption(Vector2(567,436),status,18,Color("d6856a") if status=="回灯失配" else Color("afaca9"))
	caption(Vector2(24,464),"请与画面中的员工保持一致。" if m.corrupted(channel) and fmod(t,64)>38 else "举起工作证才会显示姓名。",14,Color("979491"))

# A depth plate, not a live 3D camera. Occupants, posture, badge and the
# return lamp must all come from the same sample, including the false feed.
const WALL=Color("304040")
const PAINT=Color("53615b")
const STEEL=Color("81928a")
const SHADE=Color("192325")
const VOID=Color("0b1316")
const LIGHT=Color("d4e5cf")

func slab(x,y,w,h,tint):
	draw_rect(Rect2(x,y,w,h),tint)

func beam(points: Array,tint: Color):
	draw_colored_polygon(PackedVector2Array(points),tint)

func _draw_room():
	slab(21,51,718,350,SHADE)
	var hall=channel==0
	var seam=187. if hall else 260.
	var left=268. if hall else 145.
	var right=492. if hall else 691.
	slab(left,91,right-left,seam-91,WALL)
	slab(left,seam-36,right-left,36,SHADE)
	slab(21,seam,718,401-seam,WALL)
	var center=Vector2(380,145 if hall else 175)
	for i in range(-7,8):
		var end=Vector2(380+i*88,401)
		var from=center.lerp(end,(seam-center.y)/(401-center.y))
		if from.x<21 or from.x>739: continue
		if end.x<21 or end.x>739: end=center.lerp(end,359/absf(end.x-380))
		line(from,end,Color("243232"),1.3)
	for i in range(1,9):
		var y=seam+pow(i/9.,2.)*(401-seam)
		line(Vector2(21,y),Vector2(739,y),SHADE,1.5)
	for side in [-1.,1.]:
		var edge=380+359*side; var back=left if side<0 else right
		beam([Vector2(edge,51),Vector2(back,91),Vector2(back,seam),Vector2(edge,389)],Color("243235"))
		line(Vector2(back,seam-5),Vector2(edge,381),STEEL.darkened(.36),3.)
		line(Vector2(back,seam-31),Vector2(edge,314),PAINT,5.)
		var count=3 if hall else 1
		for i in count:
			var a=(i+.14)/count; var b=(i+.7)/count
			var x=lerpf(back,edge,a); var x2=lerpf(back,edge,b)
			var top=lerpf(119.,78.,a); var top2=lerpf(119.,78.,b)
			var bottom=lerpf(seam,389.,a); var bottom2=lerpf(seam,389.,b)
			beam([Vector2(x,top),Vector2(x2,top2),Vector2(x2,bottom2),Vector2(x,bottom)],VOID)
			line(Vector2(x,top),Vector2(x,bottom),PAINT,3.)
			line(Vector2(x,top),Vector2(x2,top2),STEEL,2.)
	if hall:
		slab(335,109,90,78,VOID)
		slab(379,109,2,78,PAINT)
		slab(367,98,26,5,STEEL)
		for i in 3: slab(354-i*19,85-i*15,52+i*38,3+i,LIGHT)
	else:
		slab(146,105,545,3,PAINT)
		slab(146,114,545,2,PAINT)
		slab(147,191,542,4,PAINT)
		match channel:
			1,4: _office()
			2,5: _ward()
			3,6: _archive()
			7: _plant()
		for x in [262,554]:
			slab(x-56,80,112,11,VOID)
			slab(x-52,89,104,5,LIGHT)
			beam([Vector2(x-51,94),Vector2(x+51,94),Vector2(x+139,329),Vector2(x-135,329)],Color("c5dfbf11"))
			slab(x-47,95,94,4,Color("d4e5cf30"))
	for i in 9:
		var tint=Color(VOID,.36-i*.035)
		slab(21+i*8,51,8,350,tint); slab(731-i*8,51,8,350,tint)
		slab(21,396-i*5,718,5,tint)
	for x in [34,726]:
		for y in [64,388]:
			line(Vector2(x,y),Vector2(x+signf(380-x)*13,y),STEEL,1.)
			line(Vector2(x,y),Vector2(x,y+signf(226-y)*13),STEEL,1.)

func _office():
	for x in [240,489]:
		slab(x-15,128,178,63,SHADE)
		for i in 8: slab(x-12,131+i*7,172,3,PAINT if channel==1 else WALL)
		slab(x+70,127,3,65,VOID)
		slab(x-16,300,175,6,SHADE)
		slab(x,227,146,73,VOID)
		for side in [x+3,x+113]:
			slab(side,243,29,57,WALL)
			for i in 3: slab(side+3,246+i*16,23,3,SHADE)
		slab(x-5,226,156,7,STEEL)
		slab(x-5,233,156,7,SHADE)
		slab(x+54,214,18,12,VOID)
		slab(x+31,175,65,45,VOID)
		slab(x+35,179,57,36,PAINT if channel==1 else SHADE)
		if channel==1:
			for i in 5: slab(x+40,184+i*5,12+(i*17)%34,2,STEEL)
		for i in (2 if channel==1 else 6): slab(x+110+i%3,223-i*5,32,4,PAINT.lightened(i*.028))

func _ward():
	for x in [235,496]:
		if channel==2:
			slab(x,123,141,159,VOID)
			for side in [x+4,x+72]:
				slab(side,127,65,149,PAINT)
				slab(side+6,137,52,36,SHADE)
				slab(side+8,189,4,29,STEEL)
				for i in 4: slab(side+6,241+i*6,52,2,SHADE)
			continue
		for i in 9:
			var y=100+18*sin(i*.2)
			slab(x+i*16,y,16,156-y+55+sin(i)*8,PAINT.darkened((i%2)*.19))
		slab(x-17,244,183,42,SHADE)
		slab(x-10,246,171,17,STEEL)
		slab(x-10,237,48,9,PAINT)
		for side in [x-14,x+163]:
			slab(side,221,4,90,STEEL); draw_circle(Vector2(side+2,314),5,VOID)
		for i in 3: slab(x-14,261+i*9,179,2,PAINT)
		slab(x+132,152,3,111,STEEL); slab(x+119,158,11,22,STEEL)

func _archive():
	for x in [185,350,515]:
		slab(x,119,148,166,VOID)
		for y in [163,199,235,271]:
			slab(x+3,y,142,5,PAINT)
			for i in 10:
				var seed_n=int(i*1381+x*73+y*41+channel*163)
				if seed_n%7==1: continue
				var h=22+seed_n%9
				slab(x+8+i*13,y-h,11,h,PAINT.darkened(.09*(seed_n%6)))
				slab(x+10+i*13,y-h+6,7,3,STEEL)
		if channel==6:
			slab(x+6,125,72,150,WALL); slab(x+33,196,13,5,STEEL)

func _plant():
	slab(166,135,520,14,SHADE); slab(166,136,520,3,STEEL)
	for x in [272,515]:
		slab(x+70,111,13,181,SHADE); slab(x+72,111,3,181,PAINT)
		slab(x-11,143,22,155,VOID); slab(x-9,143,5,153,PAINT)
		slab(x-50,277,176,20,VOID)
		slab(x-32,192,149,85,SHADE)
		for i in 9: slab(x+48+i*7,199,3,70,PAINT)
		draw_circle(Vector2(x,232),48,VOID)
		draw_arc(Vector2(x,232),42,0,TAU,36,STEEL,3.,true)
		for i in 6: line(Vector2(x,232),Vector2(x,232)+Vector2.from_angle(i*PI/3)*40,PAINT,6.)
		draw_circle(Vector2(x,232),12,STEEL)
