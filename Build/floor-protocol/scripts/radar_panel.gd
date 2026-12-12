extends Control

var game: Node
var font: Font
var clock=0.0
const INK=Color("c8c5c2")
const AMBER=Color("d6b278")
const RED=Color("e69579")

func _ready():
	font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(delta):
	clock+=delta
	if visible: queue_redraw()

func text(at: Vector2,value: String,px: int=16,color: Color=INK):
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
	if not font or not is_instance_valid(game.local_player): return
	draw_set_transform(Vector2.ZERO,0,size/Vector2(760,480))
	var ch=game.local_player.channel
	var m=game.monitoring; var s=game.state; var t=float(s.get("elapsed",0))
	draw_rect(Rect2(0,0,760,480),Color("131215"))
	draw_rect(Rect2(1,1,758,478),Color("686562"),false)
	text(Vector2(22,32),"CH-%02d / 低频实体回波" % (ch+1),22,AMBER)
	text(Vector2(503,31),"脉冲采样 · 北 ↑",16)
	var bounds=m.AREAS[ch].grow(3) if ch!=0 else game.world.layout.BOUNDS
	var scale_p=minf(480.0/bounds.size.x,338.0/bounds.size.y)
	var origin=Vector2(312,235)-bounds.get_center()*scale_p
	for i in range(5): draw_arc(Vector2(312,235),35+i*35,0,TAU,72,Color(0.462,0.451,0.459,.18),1,true)
	var frame=PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])
	for shape in game.world.layout.corridors:
		for part in Geometry2D.intersect_polygons(shape,frame):
			var points=PackedVector2Array()
			for v in part: points.append(origin+v*scale_p)
			draw_colored_polygon(points,Color("232225"))
	for z in game.world.layout.zones:
		var points=PackedVector2Array()
		for v in z.poly: points.append(origin+v*scale_p)
		if not bounds.intersects(Rect2(z.poly[0],Vector2(.1,.1))) and ch!=0 and z.ch!=ch: continue
		draw_colored_polygon(points,Color("2b2a2d") if z.ch==ch else Color("1a191c"))
		points.append(points[0]); draw_polyline(points,Color("716e6b") if z.ch==ch else Color("373639"),1,true)
	var scan=s.get("radar_scans",{}).get(ch,{})
	var pending=not scan.is_empty() and scan.get("pending",false)
	var live=not scan.is_empty() and not pending and t<=scan.get("expires",0)
	if pending:
		var angle=clock*2.7
		draw_line(Vector2(312,235),Vector2(312,235)+Vector2(cos(angle),sin(angle))*163,Color(0.733,0.716,0.728,.55),2,true)
	if live:
		for item in scan.contacts:
			var dot=origin+Vector2(item.pos.x,item.pos.z)*scale_p
			var color=INK if item.registered else RED
			draw_circle(dot,4,color)
			if not item.registered: draw_arc(dot,8,0,TAU,24,RED,1,true)
			text(dot+Vector2(8,-7),item.label,12,color)
	text(Vector2(558,113),"● 员工信标",16,INK)
	text(Vector2(558,150),"◎ 未登记回波",16,RED)
	text(Vector2(558,196),"没有影像的人形",14,AMBER)
	text(Vector2(558,219),"可能正在隐身。",14,AMBER)
	text(Vector2(558,263),"显形脉冲会照亮",14)
	text(Vector2(558,286),"回波附近的伪人。",14)
	text(Vector2(558,330),"点位不会实时追踪",13,AMBER)
	text(Vector2(558,352),"超时后必须重扫",13,AMBER)
	draw_line(Vector2(22,412),Vector2(738,412),Color("555457"))
	var caption="尚无采样 · 点击右侧「扫描回波」"
	if pending: caption="扫描中 · %02d 秒后返回回波" % ceili(scan.until-t)
	elif live: caption="采样 %02d:%02d · %d 个回波 · 数据剩余 %02d 秒" % [int(scan.sampled)/60,int(scan.sampled)%60,scan.contacts.size(),ceili(scan.expires-t)]
	elif not scan.is_empty(): caption="采样已过期 · 旧位置已清除"
	text(Vector2(24,444),caption,18,AMBER)
	text(Vector2(24,469),"回波是实际传感器采样。空白只代表本次扫描未检出，不能保证后续安全。",13)
