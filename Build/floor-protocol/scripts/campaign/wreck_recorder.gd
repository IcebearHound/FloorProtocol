extends Control
## Last telemetry. A saved breadcrumb line can be scrubbed but a destroyed
## sensor never produces footage, even when an observer comes back later.
const Registry=preload("res://scripts/registry_skin.gd")
const Marks=preload("res://scripts/campaign/wayfinding.gd")
const Chart=preload("res://scripts/campaign/phone_map.gd")
const ICE=Color("a7e1d7")
const FAINT=Color("89a5a1")
const AMBER=Color("ffbb7c")
const SIGNAL=Color("f98568")
const BLACK=Color("081317")
var path=PackedVector2Array()
var meters=PackedFloat32Array()
var span: Rect2
var total=0.
var charge=0
var cursor=1.
var replaying=false
var needle=Rect2()
var dragging=false
var strip_key
var close_key
var roadbed=[]
var blocks=[]
var station
var roll_box

func record_point(at):
	var plot=Vector2(at[0],at[2])
	if not path.is_empty():
		var length=plot.distance_to(path[-1])
		if length<.001: return
		total+=length
	span=Rect2(plot,Vector2.ZERO) if path.is_empty() else span.expand(plot)
	path.append(plot)
	meters.append(total)

func setup(console,summary: Dictionary,option: CheckBox,c):
	station=console; roll_box=option
	name="LastStreets"
	mouse_filter=MOUSE_FILTER_STOP
	accessibility_name="机器狗失联，最后位置：北巷尽头"
	charge=int(summary.battery)
	for at in summary.route: record_point(at)
	record_point(summary.position)
	# Use only the streets and footprints clipped by this part of the real map.
	var bounds=span.grow(22.)
	for row in Chart.atlas.surfaces:
		if row.kind not in ["road","paving","park"]: continue
		var pts=PackedVector2Array()
		for at in row.points: pts.append(Vector2(at[0],at[1]))
		var box=Rect2(pts[0],Vector2.ZERO)
		for pt in pts: box=box.expand(pt)
		if bounds.intersects(box): roadbed.append([row.kind,pts])
	for b in Chart.atlas.buildings:
		if b.id in ["A01","A02"]:
			var rect=Rect2(b.bounds_min[0],b.bounds_min[2],b.bounds_size[0],b.bounds_size[2])
			blocks.append([rect,b.title])
	hide(); console.feed.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	strip_key=station.add_key("R","回看轨迹","trace",toggle)
	close_key=station.add_key("Esc","收起手机","stow",c.close_panel)
	strip_key.hide(); close_key.hide()
	set_process(false)

func present(lost: bool,intercepted: bool,waiting: bool,secure: bool):
	var chart=lost and not intercepted
	visible=chart
	var usable=chart and not waiting
	roll_box.visible=not chart
	station.badge.visible=not chart
	station.horizon.visible=not lost
	station.status.visible=not lost
	close_key.visible=usable
	var verb="下楼封门" if secure else "收起手机"
	if close_key.caption!=verb: close_key.rename_verb(verb)
	strip_key.visible=usable and total>.1
	if not usable and (dragging or replaying):
		dragging=false; stop()

func stop():
	replaying=false; set_process(false)
	strip_key.rename_verb("回看轨迹" if cursor>=1. else "继续回放")
	queue_redraw()

func toggle():
	if not strip_key.is_visible_in_tree(): return
	dragging=false
	if replaying:
		stop()
	else:
		if cursor>=1.: cursor=0.
		replaying=true; set_process(true)
		strip_key.rename_verb("暂停回放")

func _process(delta: float):
	if not is_visible_in_tree():
		stop(); return
	cursor=minf(1.,cursor+delta/4.5)
	if cursor==1.: stop()
	else: queue_redraw()

func _gui_input(event: InputEvent):
	if not strip_key.is_visible_in_tree(): return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and needle.has_point(event.position): dragging=true
		if not dragging: return
		if not event.pressed: dragging=false
	elif event is InputEventMouseMotion:
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if dragging or needle.has_point(event.position) else CURSOR_ARROW
		if not dragging: return
	else: return
	cursor=clampf((event.position.x-needle.position.x)/needle.size.x,0.,1.)
	stop()
	accept_event()

func text_at(at: Vector2,value: String,color: Color,px: int=18,font: Font=Registry.BODY):
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func line(a: Vector2,b: Vector2,tint: Color,width:=1.5):
	draw_line(a,b,tint,width,true)

func trail(area: Vector2):
	var zoom=minf(27.,minf((area.x-176.)/maxf(span.size.x,1.),(area.y-154.)/maxf(span.size.y,1.)))
	var home=area*.5-span.get_center()*zoom
	for row in roadbed:
		var pts=Transform2D(0.,Vector2.ONE*zoom,0.,home)*row[1]
		draw_colored_polygon(pts,Color("23383b") if row[0]=="road" else Color("192b31") if row[0]=="paving" else Color("173233"))
	for item in blocks:
		var base=Rect2(home+item[0].position*zoom,item[0].size*zoom).grow(-11.)
		draw_rect(base,Color("142528"))
		draw_rect(base,Color("37494a"),false,1.5)
		var place=Vector2(clampf(base.get_center().x-42.,22.,area.x-120.),clampf(base.end.y-28.,57.,area.y-100.))
		if place.y<area.y-22. and base.has_point(place): text_at(place,item[1],FAINT,17)
	for x in range(8,int(area.x),24):
		for y in range(8,int(area.y),24): draw_circle(Vector2(x,y),1.,Color(ICE,.11))
	var here=home+path[0]*zoom
	draw_circle(here,10,BLACK)
	draw_arc(here,8,0,TAU,28,ICE,2.,true)
	var unit=Vector2.LEFT
	var current=here
	var chosen=cursor*total
	for i in range(1,path.size()):
		var next=home+path[i]*zoom
		line(here,next,BLACK,8.)
		line(here,next,Color(ICE,.28),3.)
		if chosen>=meters[i-1]:
			unit=here.direction_to(next)
			current=here.lerp(next,clampf(inverse_lerp(meters[i-1],meters[i],chosen),0.,1.))
			line(here,current,ICE,3.5)
		if i%4==0 and i<path.size()-1: draw_circle(next,4.,ICE if meters[i]<=chosen else FAINT,true,-1.,true)
		here=next
	for i in [19.,30.,41.]: draw_arc(here,i,0,TAU,52,Color(SIGNAL,1.-i*.019),1.7,true)
	draw_circle(here,14,BLACK); draw_circle(here,10,SIGNAL)
	for i in [-1,1]:
		var v=Vector2(4.,i*4.)
		line(here-v,here+v,BLACK,2.5)
	if cursor<1.:
		draw_circle(current,13.,BLACK)
		var wing=unit.orthogonal()
		draw_colored_polygon(PackedVector2Array([current+unit*12,current-unit*7+wing*8,current-unit*7-wing*8]),ICE)
	Marks.stamp(self,Vector2(36,36),"north",24,ICE)
	text_at(Vector2(57,44),"N",ICE,21,Registry.INDEX)
	var ruler=Vector2(area.x-zoom*5.-28.,area.y-28.)
	text_at(ruler-Vector2(0,11),"5 m",FAINT,17,Registry.INDEX)
	for i in 6:
		var a=ruler+Vector2(i*zoom,0.)
		line(a,a-Vector2(0,7 if i%5==0 else 4),FAINT)
	line(ruler,ruler+Vector2(zoom*5,0),FAINT)

func telemetry(at: Vector2):
	var amber=AMBER if charge<25 else ICE
	text_at(at+Vector2(0,8),"SPIDER    /    01",FAINT,18,Registry.INDEX)
	var wave=at+Vector2(23,72)
	draw_circle(wave,4.,SIGNAL)
	for r in [13,23]:
		for a in [0.,PI]:
			draw_arc(wave,r,a-.8,a+.8,14,SIGNAL,2.5,true)
	line(wave+Vector2(21,-23),wave-Vector2(21,-23),BLACK,9.)
	line(wave+Vector2(21,-23),wave-Vector2(21,-23),SIGNAL,3.)
	text_at(at+Vector2(66,83),"信号中断",Registry.INK,29)
	text_at(at+Vector2(0,145),"北巷尽头",AMBER,22)
	line(at+Vector2(0,170),at+Vector2(215,170),Color(FAINT,.32))
	text_at(at+Vector2(0,212),"最后电量",FAINT,17)
	var bar=at+Vector2(0,233)
	draw_rect(Rect2(bar,Vector2(93,29)),amber,false,2.)
	line(bar+Vector2(97,9),bar+Vector2(97,20),amber,4.)
	for i in 10:
		draw_rect(Rect2(bar+Vector2(5+8.5*i,5),Vector2(6,19)),Color(amber,1. if charge>i*10 else .16))
	text_at(bar+Vector2(126,27),"%d %%"%charge,amber,30,Registry.INDEX)

func _draw():
	if size.x<10. or size.y<10.: return
	var scale_unit=minf(1.38,minf(size.x/960.,size.y/456.))
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale_unit)
	var area=size/scale_unit
	var map_size=area-Vector2(292,75)
	draw_rect(Rect2(Vector2.ZERO,area),Color("0e1c22"))
	trail(map_size)
	draw_rect(Rect2(Vector2(map_size.x,0),Vector2(292,map_size.y)),BLACK)
	telemetry(Vector2(map_size.x+38.,map_size.y*.5-127.))
	draw_rect(Rect2(0,map_size.y,area.x,75),Color("10191c"))
	var origin=Vector2(42,area.y-37.)
	text_at(origin+Vector2(0,7),"行驶轨迹",Registry.INK,18)
	text_at(origin+Vector2(area.x-191,7),"%04.1f m"%float(cursor*total),ICE,22,Registry.INDEX)
	var a=origin+Vector2(110,0)
	var b=origin+Vector2(area.x-224,0)
	var stop_at=a.lerp(b,cursor)
	needle=Rect2((a-Vector2(0,22))*scale_unit,Vector2(b.x-a.x,44)*scale_unit)
	for i in 61:
		var mid=a.lerp(b,float(i)/60.)
		var half=Vector2(0,10 if i%5==0 else 5)
		line(mid-half,mid+half,Color(ICE,.45 if mid.x<=stop_at.x else .16),1.5)
	line(a,b,Color(ICE,.24),2.)
	line(a,stop_at,ICE,3.)
	draw_circle(stop_at,10.,BLACK)
	draw_circle(stop_at,7.,AMBER)
