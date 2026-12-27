extends Control

var game: Node
var channel=0
var compact=false
var font: Font
var elapsed=0.0
var tick=0.0
const Plate=preload("res://scripts/monitor_room.gd")
const Figure=preload("res://scripts/monitor_figure.gd")
const STEEL=Color("81928a")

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

func caption(pos: Vector2,value: String,size_px: int=18,color: Color=Color("cbc5be")):
	draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,color)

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
		# No live clock, count of zero or name strip on a dead line.
		Plate.reconnect(self,font,m.reboot_left(channel))
		return
	else:
		var flash=m.lamp_visible(channel)
		Plate.plate(self,channel,flash)
		var area=m.AREAS[channel] if channel<m.AREAS.size() else Rect2()
		var marks=[]
		var silhouettes=Plate.compose(channel,area,sample.entities)
		for i in silhouettes.size():
			var layer=silhouettes[i]
			var item=layer.item
			Figure.draw(self,layer.foot,layer.height,layer.stretched,item.crouch,item.badge,item.moving,i,float(sample.time))
			if item.odd or item.badge: marks.append(layer)
		var used: Array[Rect2]=[]
		for tag in marks: Plate.indicator(self,font,tag.foot,tag.height,tag.item,used)
		if flash:
			draw_rect(Rect2(324,71,112,28),Color("0b1815ed"))
			draw_circle(Vector2(341,85),7,Color("e9ffbc"))
			caption(Vector2(358,91),"现场回灯",16,Color("ebecd4"))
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
