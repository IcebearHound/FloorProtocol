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
		draw_circle(skull+Vector2(-4,-2)*s,2.8*s,Color("131215"))
		draw_circle(skull+Vector2(4,-3)*s,2.8*s,Color("131215"))
		draw_arc(skull+Vector2(0,-1)*s,7*s,.12,2.95,16,Color("131215"),2*s,true)
		return
	var color=Color("bf4e43") if red else Color("b5b2af")
	var motion=sin(floor(elapsed*8)*.55+index)*9 if walk else 0.0
	var head=foot+Vector2(6 if red else 0,-87 if red else -78 if not crouch else -40)*s
	draw_circle(head,13*s,color,true,-1,true)
	var chest=foot+Vector2(0,-55 if not crouch else -24)*s
	var hip=foot+Vector2(0,-31 if not crouch else -19)*s
	if red: limb(head+Vector2(-2,10)*s,chest,color,9*s)
	limb(chest,hip,color,20*s)
	limb(chest+Vector2(-10,0)*s,hip+Vector2(-19+motion*.4,-2)*s,color,8*s)
	limb(chest+Vector2(10,0)*s,chest+Vector2(25,3)*s if badge else hip+Vector2(19-motion*.4,-2)*s,color,8*s)
	if badge: draw_rect(Rect2(chest+Vector2(21,-7)*s,Vector2(13,17)*s),Color("dddbc2"))
	limb(hip+Vector2(-6,0)*s,foot+Vector2(-10+motion,0)*s,color,9*s)
	limb(hip+Vector2(6,0)*s,foot+Vector2(10-motion,0)*s,color,9*s)
	if red:
		draw_circle(head+Vector2(-4,-2)*s,2.1*s,Color("161518"))
		draw_circle(head+Vector2(5,-1)*s,2.1*s,Color("161518"))
		draw_arc(head+Vector2(1,-1)*s,7*s,.15,2.7,16,Color("161518"),2*s,true)

func _draw():
	if not font or not game or not is_instance_valid(game.monitoring): return
	var m=game.monitoring
	var sample=m.feed(channel)
	draw_set_transform(Vector2.ZERO,0,size/Vector2(760,480))
	draw_rect(Rect2(0,0,760,480),Color("131215"))
	draw_rect(Rect2(1,1,758,478),Color("605d5a"),false,2)
	caption(Vector2(22,31),"CH-%02d / %s" % [channel+1,m.TITLES[channel]],20)
	caption(Vector2(570,30),"安全教育示意影像",14,Color("908d8a"))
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
			var foot=Vector2(90+xx*580,237+depth*130)
			var scale_p=.63+depth*.32
			if channel==0:
				foot=Vector2(380+pos.x*(8+depth*7),164+depth*219)
				scale_p=.36+depth*.48
			var intrusion=float(item.get("intrusion",-1))
			if intrusion>=0:
				scale_p*=1+intrusion*.7
			person(foot,scale_p,item.odd or intrusion>.72,item.crouch,item.badge,item.moving,index)
			if item.odd:
				draw_rect(Rect2(foot+Vector2(-28,-106)*scale_p,Vector2(62,113)*scale_p),Color("c47961"),false,1)
				caption(foot+Vector2(-30,19),"姿态异常",12,Color("d49173"))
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
	caption(Vector2(24,464),"请与画面中的员工保持一致。" if m.corrupted(channel) and fmod(t,64)>38 else "图像仅复现姿态。身份、距离与通路须现场核验。",14,Color("979491"))

func _draw_room():
	var room=Color("878481")
	if channel==0:
		line(Vector2(45,390),Vector2(254,111),room)
		line(Vector2(715,390),Vector2(506,111),room)
		line(Vector2(254,111),Vector2(506,111),room)
		line(Vector2(254,111),Vector2(254,184),room)
		line(Vector2(506,111),Vector2(506,184),room)
		line(Vector2(254,184),Vector2(506,184),room)
		for i in range(3):
			var y=212+i*59
			var x=220-i*48
			line(Vector2(x,y),Vector2(x,y-62-i*10),room,3)
			line(Vector2(x,y-62-i*10),Vector2(x+29,y-76-i*7),room,3)
			line(Vector2(760-x,y),Vector2(760-x,y-62-i*10),room,3)
		caption(Vector2(33,383),"南端",12,room)
		caption(Vector2(343,129),"北部环廊",12,room)
		return
	line(Vector2(38,370),Vector2(160,276),room)
	line(Vector2(160,276),Vector2(715,276),room)
	line(Vector2(160,86),Vector2(160,276),room)
	line(Vector2(38,370),Vector2(715,370),room)
	line(Vector2(48,359),Vector2(48,138),room,3)
	line(Vector2(48,138),Vector2(131,105),room,3)
	line(Vector2(131,105),Vector2(131,300),room,3)
	caption(Vector2(57,391),"通向外围维修环廊",12,room)
	if channel in [1,4]:
		for x in [259,511]:
			line(Vector2(x,255),Vector2(x+135,255),room,7)
			line(Vector2(x+9,255),Vector2(x,326),room,5)
			line(Vector2(x+121,255),Vector2(x+130,326),room,5)
			draw_rect(Rect2(x+37,209,50,36),room,false,3)
	elif channel in [2,5]:
		for x in [270,505]:
			draw_rect(Rect2(x,270,158,40),room,false,3)
			line(Vector2(x,242),Vector2(x,340),room,4)
			line(Vector2(x+158,245),Vector2(x+158,340),room,4)
			line(Vector2(x+7,280),Vector2(x+151,280),room,2)
		if channel==5:
			for x in range(238,714,16): line(Vector2(x,108),Vector2(x,193+sin(x)*8),room.darkened(.25),1)
	elif channel in [3,6]:
		for x in [247,412,577]:
			draw_rect(Rect2(x,126,111,173),room,false,3)
			for y in [168,208,252]:
				line(Vector2(x,y),Vector2(x+110,y),room,2)
				for j in range(5): draw_rect(Rect2(x+9+j*19,y-26,12,24),room,false,1)
	else:
		for x in [283,494]:
			draw_circle(Vector2(x,229),40,room,false,3,true)
			line(Vector2(x,268),Vector2(x,315),room,7)
			line(Vector2(x+40,226),Vector2(x+127,226),room,8)
		line(Vector2(236,330),Vector2(682,330),room.darkened(.35),2)
