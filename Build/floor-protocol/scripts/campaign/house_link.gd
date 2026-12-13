extends Control
## A link to the router is not the same as a working uplink. 4G is a
## separate route, never a repair. Draw from the actual handset profile.
const Ink=preload("res://scripts/registry_skin.gd")
const OK=Color("94e0c5")
const FAULT=Color("ffac81")
const DIM=Color("b3bdc6")
const CELL=Color("a2d1fe")
var state=[]
var local=false
var online=false
var mobile=false
var home=""
var carrier=""
var seconds=0
var headline=""

func _init():
	name="HouseCircuit"
	custom_minimum_size.y=140
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	set_meta("setting_title","House Wi-Fi")

func sync(p):
	var now=[p.wifi_connected(),p.wifi_online(),p.cellular_online(),p.wifi_status(),ceili(p.cellular_remaining()),p.preference("airplane"),p.preference("low_power"),p.preference("cellular"),p.service_available(),p.household_link()]
	if now==state: return
	state=now
	local=now[0]; online=now[1]; mobile=now[2]; seconds=now[4]
	home="已联网" if online else "仅局域网" if now[9] else "外线断开" if local else "未接入"
	if not local:
		if now[5]: home="飞行模式"
		elif not p.preference("wifi"): home="Wi-Fi 已关闭"
		elif not p.router_powered(): home="路由器没电"
		else: home="不在覆盖范围"
	headline="住宅网络正常" if online else "家庭设备可用" if now[9] else "路由器已连接，外线断开" if local else now[3].trim_prefix("House ")
	if now[5]: carrier="飞行模式"
	elif not now[8]: carrier="无服务"
	elif not now[7]: carrier="已关闭"
	elif now[6]: carrier="省电暂停"
	elif mobile: carrier="待机" if online else "已接替"
	else: carrier="未开通"
	if seconds>0:
		carrier+="   %02d:%02d"%[seconds/60,seconds%60]
	accessibility_name=headline+"，蜂窝 4G "+carrier
	queue_redraw()

func ink(at: Vector2,width: float,words: String,tint: Color,px=16,align=HORIZONTAL_ALIGNMENT_CENTER):
	draw_string(Ink.BODY,at,words,align,width,px,tint)

func link(start: Vector2,end: Vector2,live: bool,tint: Color):
	if live:
		draw_line(start,end,tint,2,true)
		draw_circle((start+end)*.5,3.5,tint)
	else: draw_dashed_line(start,end,Color(DIM,.35),1.7,5,true,true)

func _draw():
	if state.is_empty(): return
	var w=size.x
	var skin=StyleBoxFlat.new()
	skin.bg_color=Color("272b30"); skin.set_corner_radius_all(14)
	draw_style_box(skin,Rect2(Vector2.ZERO,size))
	var a=Vector2(48,42)
	var b=Vector2(w*.5,42)
	var d=Vector2(w-48,42)
	var net=OK if online else CELL if mobile else DIM
	link(a+Vector2(23,0),b-Vector2(27,0),local,OK)
	link(b+Vector2(27,0),d-Vector2(25,0),online,OK)
	if local and not online:
		var m=(b+d)*.5
		draw_circle(m,10,skin.bg_color)
		for sign_x in [-1,1]:
			var v=Vector2(6*sign_x,6)
			draw_line(m-v,m+v,FAULT,2.4,true)
	if mobile and not online:
		var bypass=PackedVector2Array([a+Vector2(0,-21),a+Vector2(7,-29),d+Vector2(-7,-29),d+Vector2(0,-21)])
		draw_polyline(bypass,CELL,1.7,true)
		draw_rect(Rect2(w*.5-22,4,44,18),skin.bg_color)
		ink(Vector2(w*.5-20,19),40,"4G",CELL,15)
	var bezel=StyleBoxFlat.new(); bezel.bg_color=Color.TRANSPARENT; bezel.border_color=Ink.INK; bezel.set_border_width_all(2); bezel.set_corner_radius_all(5)
	draw_style_box(bezel,Rect2(a-Vector2(10,16),Vector2(20,32)))
	draw_line(a+Vector2(-4,11),a+Vector2(4,11),Ink.INK,2)
	var wifi=OK if local else DIM
	bezel.border_color=wifi
	draw_style_box(bezel,Rect2(b+Vector2(-18,5),Vector2(36,11)))
	for i in 3: draw_circle(b+Vector2(i*6-10,10.5),1.65,wifi if i<2 or online else FAULT)
	for r in [9,15]: draw_arc(b+Vector2(0,-1),r,-2.37,-.77,16,wifi,2.0,true)
	draw_circle(b+Vector2(0,-3),2.5,wifi)
	draw_arc(d,16,0,TAU,48,net,2,true)
	draw_line(d-Vector2(16,0),d+Vector2(16,0),net,1.8,true)
	var globe=PackedVector2Array()
	for i in 33: globe.append(d+Vector2.from_angle(i*TAU/32.)*Vector2(7,16))
	draw_polyline(globe,net,1.7,true)
	ink(Vector2(0,82),96,"本机",Ink.INK)
	ink(Vector2(b.x-65,82),130,"House Wi-Fi",wifi)
	ink(Vector2(w-96,82),96,"互联网",net)
	draw_line(Vector2(16,94),Vector2(w-16,94),Color("ffffff20"))
	var x=18.
	draw_circle(Vector2(x+3,117),4,OK if online else FAULT)
	ink(Vector2(x+15,123),w*.5-34,home,OK if online else FAULT,16,HORIZONTAL_ALIGNMENT_LEFT)
	var bars=CELL if mobile else DIM
	ink(Vector2(w*.5-20,123),w*.5, "4G   "+carrier,bars,16,HORIZONTAL_ALIGNMENT_RIGHT)
