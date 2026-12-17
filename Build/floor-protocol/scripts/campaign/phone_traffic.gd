extends Control
## The SIM card shows only paid seconds. A repair SMS and a live
## connection are deliberately different things.
const Ink=preload("res://scripts/registry_skin.gd")
const MINT=Color("97dac3")
const PEACH=Color("f2b782")
var c
var active=false
var account=""
var remaining=0
var label=""
var last=[]
var plate=StyleBoxFlat.new()

func mount(apps):
	c=apps.c
	name="CellularTime"
	custom_minimum_size.y=132
	mouse_filter=MOUSE_FILTER_IGNORE
	plate.bg_color=Color("263339")
	plate.set_corner_radius_all(13)
	c.panel_body.add_child(self)
	refresh()

func _process(_delta):
	if is_visible_in_tree(): refresh()

func refresh():
	var power=c.phone_power
	remaining=ceili(power.cellular_remaining())
	active=not c.paused and not c.failure and power.cellular_in_use()
	account=c.social.formatted()
	if not power.voice_online(): label="运营商不可用"
	elif not power.preference("cellular"): label="蜂窝已关闭"
	elif power.preference("low_power"): label="低电量 · 暂停计时"
	elif power.wifi_online(): label="Wi-Fi · 不扣时"
	elif active: label="正在计时"
	elif remaining==0: label="还没有可用时长"
	else: label="暂停计时"
	var snapshot=[remaining,account,active,label]
	if snapshot==last: return
	last=snapshot
	accessibility_name="蜂窝剩余 %d 秒，%s。零钱 %s。"%[remaining,label,account]
	queue_redraw()

func _draw():
	var dye=MINT if active or remaining>0 else PEACH
	draw_style_box(plate,Rect2(Vector2.ZERO,size))
	var bars=4 if active else 0
	for i in 4:
		var height=5.+i*4
		draw_rect(Rect2(18+i*7,33-height,5,height),dye if i<bars else Color("889393"))
	draw_string(Ink.INDEX,Vector2(53,33),"4G",HORIZONTAL_ALIGNMENT_LEFT,-1,18,dye)
	draw_string(Ink.BODY,Vector2(10,33),"零钱  "+account,HORIZONTAL_ALIGNMENT_RIGHT,size.x-28,16,Ink.INK)
	var clock="%02d:%02d"%[remaining/60,remaining%60]
	draw_string(Ink.INDEX,Vector2(16,91),clock,HORIZONTAL_ALIGNMENT_LEFT,-1,44 if clock.length()<7 else 30,Ink.INK)
	draw_string(Ink.BODY,Vector2(10,85),label,HORIZONTAL_ALIGNMENT_RIGHT,size.x-28,16,dye)
	var n=remaining%60
	if n==0 and remaining>0: n=60
	var width=(size.x-32.)/60.
	for i in 60:
		var height=13. if i%5==0 else 7.
		draw_rect(Rect2(17+i*width,117.-height,width*.52,height),dye if i<n else Color("56666b"))

class Offer extends Button:
	var duration=""
	var amount=""
	var reason=""
	func show_pack(apps,minutes: String,pack: Dictionary):
		var stage=apps.c
		duration=minutes; amount=stage.social.Accounts.money(int(pack.price))
		name="BuyDataPack_"+minutes
		accessibility_name="购买 "+minutes+" 分钟   "+amount
		if not stage.phone_power.voice_online(): reason="无服务"
		elif stage.paused or stage.failure: reason="已暂停"
		elif stage.social.cents()<int(pack.price): reason="余额不足"
		disabled=not reason.is_empty()
		if disabled: accessibility_name+=" · "+reason
		custom_minimum_size.y=68
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape=CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
		pressed.connect(stage.social.request.bind("pack",minutes))
		stage.panel_body.add_child(self)
	func _draw():
		var tone=Ink.MUTED if disabled else Ink.INK
		draw_string(Ink.INDEX,Vector2(18,46),duration,HORIZONTAL_ALIGNMENT_LEFT,26,32,tone)
		draw_string(Ink.BODY,Vector2(48,43),"分钟",HORIZONTAL_ALIGNMENT_LEFT,56,18,tone)
		draw_string(Ink.INDEX,Vector2(110,43),amount,HORIZONTAL_ALIGNMENT_CENTER,83,22,tone)
		var call=reason if disabled else "开通  ›"
		draw_string(Ink.BODY,Vector2(200,42),call,HORIZONTAL_ALIGNMENT_RIGHT,size.x-219,17,Ink.MUTED if disabled else PEACH)
