extends Control
## Preview from the same equipment artwork used in the bag. This ticket
## cannot spend money, grant gear, install a camera or reserve a delivery.
const Ink=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Paper=preload("res://assets/fieldwork/waybill.png")
const Blue=preload("res://assets/fieldwork/blue_stock.png")
const DARK=Color("173b35")
const INK_RED=Color("9e3e25")
var goods=[]
var local=false
var caption=""
var stamp=""
var footer=""

func prepare(c):
	var f=c.public.five_day
	name="EquipmentTicket"
	custom_minimum_size.y=222
	mouse_filter=MOUSE_FILTER_IGNORE
	local=f.event=="D4-02"
	if local:
		var coverage=c.five_day.preparation.surveillance.required().size()
		goods=[["spiderbot","机器狗"],["camera","监控 × %d"%coverage],["fixed_alarm","警报器"]]
		caption="社区应急借用"
		stamp="已预留" if f.has("local_order") else "免费"
		footer="驿站自取　·　补齐四节电池、六组维修件"
		if c.game.players.size()>1:
			footer="%d 人各守一路　·　先装驿站雨棚，车库另作录像"%c.game.players.size()
		var loaves=preload("res://scripts/campaign/last_supply_run.gd").at_desk(c.public,c.game.players.size())
		if loaves>0: goods.append(["bread","面包 × %d"%loaves])
		var extra=int(f.world.get("preparation",{}).get("supplement",0))
		if extra>0:
			caption="联防设备补领"
			goods=[["camera","监控 × %d"%extra]]
			footer="驿站自取　·　按新增机位补领"
	else:
		goods=[["camera","门前"],["camera","侧院"]]
		caption="家用摄像头 × 2"
		stamp="次晨送达"
		if f.branches.get("broken_window",false):
			goods.append(["replacement_glass","侧窗玻璃"])
			var dims=f.world.get("window",{}).get("measurement",[])
			footer="侧窗玻璃　%.2f × %.2f 米"%dims if dims.size()==2 else "侧窗玻璃　等待量取尺寸"
		else: footer="首单免运费　·　送到家门口"
	queue_redraw()

func _draw():
	var cut=179.
	var w=size.x
	draw_texture_rect_region(Paper,Rect2(0,0,w,51),Rect2(Vector2.ZERO,Paper.get_size()*Vector2(1,.29)))
	draw_string(Ink.BODY,Vector2(10+w*.072,34),caption,HORIZONTAL_ALIGNMENT_LEFT,w*.928-120,21,DARK)
	draw_string(Ink.BODY,Vector2(w-116,33),stamp,HORIZONTAL_ALIGNMENT_CENTER,104,18,INK_RED)
	draw_texture_rect(Blue,Rect2(0,49,w,cut-49),false,Color(.72,.81,.8))
	var stride=(w-16)/goods.size()
	for i in goods.size():
		var at=Vector2(8+(i+.5)*stride,101)
		if i>0: draw_line(at+Vector2(-.5*stride,-42),at+Vector2(-.5*stride,62),Color("45616b"))
		var icon=Catalog.ui_icon(goods[i][0])
		var extent=Vector2.ONE*minf(94,stride-6)
		draw_set_transform(at+Vector2(3,5))
		if icon: draw_texture_rect(icon,Rect2(-extent*.5,extent),false,Color(0,0,0,.39))
		draw_set_transform(at)
		if icon: draw_texture_rect(icon,Rect2(-extent*.5,extent),false)
		draw_set_transform(Vector2.ZERO)
		draw_string(Ink.BODY,Vector2(at.x-stride*.5,167),goods[i][1],HORIZONTAL_ALIGNMENT_CENTER,stride,17,Ink.INK)
	draw_texture_rect_region(Paper,Rect2(0,cut,w,size.y-cut),Rect2(Paper.get_size()*Vector2(.12,.37),Paper.get_size()*Vector2(.85,.29)))
	for x in range(6,int(w),11):
		draw_line(Vector2(x,cut),Vector2(x+5,cut),DARK,2)
	draw_string(Ink.BODY,Vector2(0,cut+28),footer,HORIZONTAL_ALIGNMENT_CENTER,w,16,DARK)

# Endorsing the strip is local. The separate payment button sends the
# quoted reference back to the host, which prices the order independently.
class Counterfoil extends Button:
	var quote: Dictionary
	var impact=0.
	var sealed=false
	func prepare(parent: Control,cost: Dictionary):
		quote=cost
		name="CommunityCounterfoil"
		custom_minimum_size=Vector2(306,82)
		accessibility_name="给受理联盖章，抵扣 %d 元"%quote.cover
		mouse_default_cursor_shape=CURSOR_POINTING_HAND
		flat=true
		for key in ["normal","pressed","hover","disabled","focus"]:
			add_theme_stylebox_override(key,StyleBoxEmpty.new())
		parent.add_child(self)
	func connect_payment(checkout: Button):
		checkout.disabled=true
		pressed.connect(func():
			if sealed: return
			sealed=true
			disabled=true
			mouse_default_cursor_shape=CURSOR_ARROW
			accessibility_name="已核准，社区补差 %d 元"%quote.cover
			checkout.disabled=false
			checkout.grab_focus()
			impact=1.
			create_tween().tween_method(func(v): impact=v; queue_redraw(),1.,0.,.24).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT))
	func _draw():
		var w=size.x
		var cut=w-98
		var stamp=Color("15584c") if sealed else INK_RED
		draw_texture_rect_region(Paper,Rect2(Vector2.ZERO,size),Rect2(Paper.get_size()*Vector2(.1,.27),Paper.get_size()*Vector2(.85,.4)))
		for y in range(2,82,7): draw_line(Vector2(cut,y),Vector2(cut,y+3),Color("675d49"))
		for y in [0,82]: draw_circle(Vector2(cut,y),5,Color("141a1d"))
		draw_string(Ink.BODY,Vector2(14,28),"总价 ¥%d"%quote.total,HORIZONTAL_ALIGNMENT_LEFT,82,17,DARK)
		draw_string(Ink.BODY,Vector2(97,28),"社区补 ¥%d"%quote.cover,HORIZONTAL_ALIGNMENT_RIGHT,cut-109,17,INK_RED)
		draw_line(Vector2(14,39),Vector2(cut-15,39),Color("ad9c84"))
		draw_string(Ink.BODY,Vector2(14,65),"受理联",HORIZONTAL_ALIGNMENT_LEFT,66,16,DARK)
		draw_string(Ink.INDEX,Vector2(89,65),quote.ref,HORIZONTAL_ALIGNMENT_RIGHT,cut-106,18,DARK)
		if sealed:
			draw_set_transform(Vector2(w-49,41),-.14,Vector2.ONE*(1.+.31*impact))
			draw_arc(Vector2.ZERO,34,0,TAU,48,stamp,2,true)
			draw_arc(Vector2.ZERO,30,0,TAU,48,stamp,1,true)
			draw_circle(Vector2(0,-17),2.5,stamp)
			draw_line(Vector2(-11,15),Vector2(11,15),stamp,1.5)
			draw_string(Ink.BODY,Vector2(-26,7),"核准",HORIZONTAL_ALIGNMENT_CENTER,52,20,stamp)
		else:
			var block=Rect2(cut+12,14,74,54)
			draw_rect(block,stamp.lightened(.14) if is_hovered() or has_focus() else stamp)
			draw_rect(block.grow(-4),Color("e4c9ae"),false,1)
			draw_string(Ink.BODY,Vector2(cut+12,48),"盖章",HORIZONTAL_ALIGNMENT_CENTER,74,19,Ink.INK)
