extends Control
## Preview from the same equipment artwork used in the bag. This ticket
## cannot spend money, grant gear, install a camera or reserve a delivery.
const Ink=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const PAPER=Color("dfd9ca")
const DARK=Color("1e2c2d")
const GREEN=Color("8ed4c0")
var goods=[]
var local=false
var caption=""
var stamp=""
var footer=""

func prepare(c):
	var f=c.public.five_day
	name="EquipmentTicket"
	custom_minimum_size.y=266
	mouse_filter=MOUSE_FILTER_IGNORE
	local=f.event=="D4-02"
	if local:
		var coverage=c.five_day.preparation.rooms().size()+2
		goods=[["spiderbot","机器狗"],["camera","监控 × %d"%coverage],["fixed_alarm","警报器"]]
		caption="社区应急借用"
		stamp="免费"
		footer="卧室门外、车库、侧院　·　维修材料补至六组"
	else:
		goods=[["camera","门前"],["camera","侧院"]]
		caption="家用摄像头 × 2"
		stamp="首单"
		if f.branches.get("broken_window",false):
			goods.append(["replacement_glass","侧窗玻璃"])
			var dims=f.world.get("window",{}).get("measurement",[])
			footer="侧窗玻璃　%.2f × %.2f 米"%dims if dims.size()==2 else "侧窗玻璃　等待量取尺寸"
		else: footer="明早送到家门口"
	queue_redraw()

func _draw():
	var cut=213.
	var tint=GREEN if local else Color("f5bf92")
	var rect=Rect2(Vector2.ZERO,size)
	draw_rect(rect,Color("283031"))
	draw_rect(Rect2(0,0,size.x,4),tint)
	draw_string(Ink.BODY,Vector2(16,40),caption,HORIZONTAL_ALIGNMENT_LEFT,size.x-109,22,Ink.INK)
	draw_rect(Rect2(size.x-78,15,62,32),tint)
	draw_string(Ink.BODY,Vector2(size.x-78,38),stamp,HORIZONTAL_ALIGNMENT_CENTER,62,17,DARK)
	var stride=(size.x-22)/goods.size()
	for i in goods.size():
		var at=Vector2(11+(i+.5)*stride,118)
		if i>0: draw_line(at+Vector2(-.5*stride,-50),at+Vector2(-.5*stride,70),Color("455051"))
		var icon=Catalog.ui_icon(goods[i][0])
		var extent=Vector2.ONE*minf(116,stride-10)
		if icon: draw_texture_rect(icon,Rect2(at-extent*.5,extent),false)
		draw_string(Ink.BODY,Vector2(at.x-stride*.5,193),goods[i][1],HORIZONTAL_ALIGNMENT_CENTER,stride,17,Ink.INK)
	draw_rect(Rect2(0,cut,size.x,size.y-cut),PAPER)
	for x in range(7,int(size.x),11):
		draw_line(Vector2(x,cut),Vector2(x+5,cut),DARK,2)
	draw_string(Ink.BODY,Vector2(0,cut+34),footer,HORIZONTAL_ALIGNMENT_CENTER,size.x,16,DARK)
