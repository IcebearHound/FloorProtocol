extends Control
const FieldInput=preload("res://scripts/field_mouse.gd")
## A single shop counter. Receipt values come from the host's personal
## wallet and actual stack, never a second local shopping cart.
const Display=preload("res://scripts/campaign/counter_display.gd")
const Rules=preload("res://scripts/campaign/counter_service.gd")
const Text=preload("res://scripts/registry_skin.gd")
const Icons=preload("res://scripts/campaign/wayfinding.gd")
const Money=preload("res://scripts/campaign/phone_accounts.gd")
const TOP=preload("res://assets/fieldwork/till_formica.png")
const TICKET=preload("res://assets/fieldwork/sparrow_receipt.png")
const PRESS=preload("res://assets/fieldwork/till_impactor.png")
const Carbon=preload("res://scripts/campaign/carbon_ticket.gd")
const PREFIX="till:"
const KEY="counter_goods"
const TRAY=Vector2(1180,646)
const INK=Color("302c25")
const RED=Color("a93324")
const GOLD=Color("ffd390")
const MINT=Color("b7f1ca")
var c
var station=""
var items=[]
var shelf
var pay: Button
var back
var flip
var reverse=false
var swivel=0.
var imprint: Texture2D
var stored=false
var selected=-1
var waiting=""
var on_screen=""
var age=0.
var busy=0.
var mark=""
var balance=0
var stock_revision=-1
var in_bag=0
var refusal=""
var solo=false

static func branch(c,key: String) -> bool:
	return Rules.SHOPS.has(key) and (key=="shop" or c.Layout.active(c)) and not Rules.story(c.public,key)

static func hint(c,key: String) -> String:
	if not Rules.trading(c.public) or Rules.interruption(c.public,key):return ""
	var prefix="03 窗 · " if key==c.civic_view.Windows.RX and c.targets.has(c.civic_view.Windows.FEE) else ""
	return Rules.hint(c.public,key,prefix)

static func browse(c,event) -> bool:
	if c.game.ui_block or not c.actions.talking.is_empty() or not c.game.pointer.gameplay(): return false
	var code=FieldInput.pressed(event)
	if code not in [KEY_E,MOUSE_BUTTON_LEFT]:return false
	var key=c.aim()
	if not branch(c,key):return false
	if hint(c,key).is_empty():return true
	if code==KEY_E: c.open_panel(key)
	elif key!="shop": c.actions.begin(key)
	return true

func open(chapter,key: String):
	c=chapter; station=key; name="NeighborhoodTill"
	items=Rules.goods(c.public,key)
	c.actions.finish()
	c.services.notifications.clear_toast()
	c.handbook.phone.reset_layout()
	c.clear_panel()
	c.modal_key=KEY
	c.game.sound.ui("open")
	c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	c.panel.size=TRAY+Vector2(52,40)
	c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
	custom_minimum_size=TRAY
	c.panel_body.add_child(self)
	c.panel.show()
	c.game.ui_block=true
	c.game.pointer.suspend()
	var dim=ColorRect.new()
	dim.name="CounterShadow"; dim.color=Color("060d11a6")
	c.panel.get_parent().add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.panel.get_parent().move_child(dim,c.panel.get_index())
	tree_exiting.connect(dim.queue_free)
	visibility_changed.connect(func():dim.visible=is_visible_in_tree())
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	imprint=Carbon.print_for(station)
	flip=preload("res://scripts/field_key.gd").new()
	flip.configure("R","翻看小票",turn_ticket,GOLD)
	flip.focus_mode=Control.FOCUS_NONE
	flip.position=Vector2(300,570); add_child(flip)
	var paper=Button.new()
	paper.name="TurnReceipt"; paper.flat=true
	paper.accessibility_name="翻看小票"
	paper.focus_mode=Control.FOCUS_NONE
	for style in ["normal","hover","focus","disabled","pressed"]:paper.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	paper.position=Vector2(885,118); paper.size=Vector2(254,412)
	paper.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	paper.pressed.connect(turn_ticket)
	add_child(paper)
	shelf=Display.new(); add_child(shelf)
	shelf.position=Vector2(26,81)
	shelf.stock(items,c.game.world.library)
	shelf.picked.connect(select_item)
	back=preload("res://scripts/field_key.gd").new()
	back.configure("Esc","离开",c.close_panel,GOLD)
	back.focus_mode=Control.FOCUS_NONE
	back.position=Vector2(671,570); add_child(back)
	pay=Button.new(); pay.name="PayAtCounter"; pay.flat=true
	pay.focus_mode=Control.FOCUS_NONE
	for style in ["normal","hover","focus","disabled","pressed"]: pay.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	pay.position=Vector2(880,548); pay.size=Vector2(264,64)
	pay.pressed.connect(purchase)
	pay.mouse_entered.connect(queue_redraw); pay.mouse_exited.connect(queue_redraw)
	pay.button_down.connect(queue_redraw); pay.button_up.connect(queue_redraw)
	add_child(pay)
	select_item(0)
	refresh()

func turn_ticket():
	if not waiting.is_empty() or c.modal_key!=KEY:return
	reverse=not reverse
	flip.rename_verb("翻回正面" if reverse else "翻看小票")
	c.game.sound.ui("tab")
	refresh()
	if reverse and not stored:c.request("civic_ticket","",station)

func select_item(index: int):
	if reverse or swivel>0.:return
	if index==selected or index<0 or index>=items.size() or not waiting.is_empty():return
	selected=index
	shelf.pick(index)
	on_screen=""; mark=""; age=0.
	refresh()

func refresh():
	if not is_inside_tree() or c.modal_key!=KEY:return
	if not Rules.available(c.public,station) or c.failure or c.game.local_player.downed:
		c.close_panel(); return
	var item=items[selected]
	balance=c.social.cents()
	stock_revision=int(c.public.get("revision",0))
	solo=c.game.players.size()==1
	in_bag=int(c.campaign_inventory.contents().get(item,0))
	refusal=Rules.refusal(c.public,station,item,balance,solo)
	stored=Carbon.seen(c.public,station)
	pay.disabled=not reverse and (not waiting.is_empty() or busy>0. or not refusal.is_empty())
	pay.mouse_default_cursor_shape=Control.CURSOR_ARROW if pay.disabled else Control.CURSOR_POINTING_HAND
	pay.accessibility_name="翻回正面" if reverse else refusal if not refusal.is_empty() else "购买一份%s，%d 元"%[Rules.Catalog.title(item),Rules.Catalog.DEFINITIONS[item].price]
	queue_redraw()

func purchase():
	if reverse:
		turn_ticket()
		return
	if swivel>0.:return
	if not waiting.is_empty() or busy>0. or c.modal_key!=KEY:return
	refresh()
	if c.modal_key!=KEY or pay.disabled:return
	waiting=items[selected]
	busy=.34; on_screen=""; mark=""; age=0.
	refresh()
	c.request("buy" if station=="shop" else "civic_buy",waiting,station)

func receive(text: String,kind: String) -> bool:
	if not kind.begins_with(PREFIX) or waiting.is_empty():return false
	if kind.get_slice(":",1)!=station or kind.get_slice(":",2)!=waiting:return false
	var ok=kind.ends_with(":ok")
	on_screen="" if ok else text
	mark="已收款" if ok else "未成交"
	if ok:shelf.ring()
	waiting=""; age=0.
	c.game.sound.ui("success" if ok else "error")
	refresh()
	return true

func _process(delta: float):
	if not is_visible_in_tree() or c.modal_key!=KEY:return
	if stock_revision!=int(c.public.get("revision",0)) or c.social.cents()!=balance or (c.game.players.size()==1)!=solo or Carbon.seen(c.public,station)!=stored:refresh()
	var turn=1. if reverse else 0.
	if swivel!=turn:
		swivel=move_toward(swivel,turn,delta*3.8)
		queue_redraw()
	if busy>0.:
		busy=maxf(0.,busy-delta)
		if busy==0.:refresh()
	if not mark.is_empty() or not waiting.is_empty():
		age+=delta
		if age<.27:queue_redraw()
		if not mark.is_empty() and age>1.65:
			mark=""; on_screen=""; queue_redraw()
		elif not waiting.is_empty() and age>5.:
			# Never retry a debit. The reliable inventory refresh wins.
			c.close_panel()

func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed:return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	var count=items.size()
	var moved=selected
	match code:
		KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if not event.echo: purchase()
			return true
		KEY_R:
			if not event.echo:turn_ticket()
			return true
		KEY_A,KEY_LEFT:moved=posmod(selected-1,count)
		KEY_D,KEY_RIGHT:moved=(selected+1)%count
		KEY_W,KEY_UP:
			moved=selected-shelf.columns
			if moved<0:
				moved=selected+(shelf.rows-1)*shelf.columns
				if moved>=count:moved-=shelf.columns
		KEY_S,KEY_DOWN:
			moved=selected+shelf.columns
			if moved>=count:moved=selected%shelf.columns
		KEY_ESCAPE:
			if not event.echo:c.close_panel()
			return true
		_:return false
	if not reverse and moved!=selected and waiting.is_empty():
		select_item(moved)
		c.game.sound.ui("move")
	return true

func line(x: float,y: float,w: float,value: String,px: int,color: Color,align=HORIZONTAL_ALIGNMENT_LEFT,font: Font=Text.BODY):
	draw_string(font,Vector2(x,y),value,align,w,px,color)

func _draw():
	if selected<0:return
	var paper=Rect2(0,0,TRAY.x,TRAY.y)
	draw_rect(paper.grow(6),Color("101512ef"))
	draw_texture_rect(TOP,Rect2(0,0,847,TRAY.y),false)
	draw_rect(Rect2(0,0,847,TRAY.y),Color("0718134d"))
	draw_rect(Rect2(0,0,847,71),Color("0c1916cd"))
	draw_rect(Rect2(0,562,847,84),Color("0c1916cd"))
	draw_line(Vector2(0,71),Vector2(847,71),Color("baaf8c"),2.)
	draw_line(Vector2(0,562),Vector2(847,562),Color("baaf8c"),2.)
	Icons.stamp(self,Vector2(48,35),Icons.symbol(station),35.,GOLD)
	line(85,46,326,Rules.SHOPS[station][0],28,Text.INK)
	var minute=Rules.FiveDay.minute(c.public) if Rules.FiveDay.active(c.public) else 0
	var hour="%02d:%02d"%[minute/60,minute%60] if minute>0 else "OPEN"
	line(516,43,284,"DAY  %02d   /   %s"%[c.public.day,hour],22,GOLD,HORIZONTAL_ALIGNMENT_RIGHT,Text.INDEX)
	for i in (0 if reverse else 4):
		var x=34.+i*38.
		draw_rect(Rect2(x,583,32,32),Color("dfddc7"),false,1.)
		line(x,606,32,["W","A","S","D"][i],18,Text.INK,HORIZONTAL_ALIGNMENT_CENTER,Text.INDEX)
	if not reverse:line(196,606,360,"挑选",19,Text.INK)
	draw_register()
	draw_receipt()
	draw_pay()

func draw_register():
	var dim=PRESS.get_size()
	var seam=dim.y*.231
	draw_texture_rect_region(PRESS,Rect2(844,0,336,115),Rect2(Vector2.ZERO,Vector2(dim.x,seam)),Color("e9ead8"))
	draw_texture_rect_region(PRESS,Rect2(844,115,336,531),Rect2(0,seam,dim.x,dim.y-seam),Color("e9ead8"))
	for i in 6:
		var x=842.-i*4.
		draw_line(Vector2(x,0),Vector2(x,646),Color("10100b",.18-.03*i),4.)
	line(895,57,92,"零钱",20,MINT)
	line(955,62,174,Money.money(balance),26 if balance>=1000000 else 30,MINT,HORIZONTAL_ALIGNMENT_RIGHT,Text.INDEX)

func dot_line(y: float):
	draw_dashed_line(Vector2(907,y),Vector2(1117,y),Color("807562e3"),1.25,6.,true)

func feature(x: float,y: float,kind: String,caption: String):
	Icons.stamp(self,Vector2(x+11.,y-7.),kind,22.,INK)
	line(x+32.,y,185.,caption,18,INK)

func draw_receipt():
	var key=items[selected]
	var info=Rules.Catalog.DEFINITIONS[key]
	var price=int(info.price)*100
	var ok=mark=="已收款"
	var slide=12.*pow(maxf(0.,1.-age*6.),2.) if ok else 0.
	var k=maxf(.03,absf(cos(PI*swivel)))
	draw_set_transform(Vector2(1012.*(1.-k),-slide),0.,Vector2(k,1.))
	var frame=Rect2(838,107,348,425)
	draw_texture_rect(TICKET,Rect2(frame.position+Vector2(3,6),frame.size),false,Color("110c0880"))
	draw_texture_rect(TICKET,frame,false)
	if swivel>=.5:
		line(899,185,226,Carbon.SITES[station][1],22,INK,HORIZONTAL_ALIGNMENT_CENTER)
		draw_texture_rect(imprint,Rect2(902,202,220,220),false,Color("e8e1d2"))
		dot_line(439)
		line(902,477,220,"00:13   /   013",21,RED,HORIZONTAL_ALIGNMENT_CENTER,Text.INDEX)
		if stored:line(902,505,220,"已收入手机线索",16,INK,HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(Vector2.ZERO)
		return
	line(900,184,224,"充电宝" if key=="powerbank" else info.name,24,INK,HORIZONTAL_ALIGNMENT_CENTER)
	dot_line(201)
	var y=238.
	if info.has("hunger"):
		if info.hunger>0:
			feature(919,y,"meal","饱食     +%d"%info.hunger)
			y+=35.
		if info.hydration>0: feature(919,y,"water","水分     +%d"%info.hydration)
		if info.has("boost"): feature(919,y+35.,"power","回体速度 +%d%% · %d 秒"%[Rules.Catalog.Food.RECOVERY_BONUS,info.boost])
	elif info.has("heal"): feature(919,y,"medical","生命     +%d"%info.heal)
	elif key=="defibrillator":feature(919,y,"medical","急救倒下的同伴")
	elif key=="battery":feature(919,y,"power","备用电   +%d"%c.campaign_inventory.POWER_PER_CELL)
	elif key=="powerbank":feature(919,y,"power","手机满充两次")
	elif key=="parts":feature(919,y,"tools","维修与加固")
	else:feature(919,y,"power","随身照明")
	dot_line(294)
	line(910,329,122,"背包",18,INK)
	line(1010,329,102,"× %d"%in_bag,20,INK,HORIZONTAL_ALIGNMENT_RIGHT,Text.INDEX)
	line(910,369,111,"实付" if ok else "单价",18,INK)
	line(984,370,128,Money.money(price),23,RED,HORIZONTAL_ALIGNMENT_RIGHT,Text.INDEX)
	dot_line(389)
	if not on_screen.is_empty():
		line(900,426,224,on_screen,17,RED,HORIZONTAL_ALIGNMENT_CENTER)
	elif balance>=price or ok:
		line(910,425,117,"余额" if ok else "付款后",18,INK)
		line(977,425,135,Money.money(balance if ok else balance-price),20,INK,HORIZONTAL_ALIGNMENT_RIGHT,Text.INDEX)
	if not mark.is_empty():
		var factor=1.+.32*pow(maxf(0.,1.-age*9.),2.)
		draw_set_transform(Vector2(1012,474),-.105,Vector2.ONE*factor)
		draw_rect(Rect2(-65,-25,130,50),Color(RED,.83),false,2.5,true)
		draw_rect(Rect2(-60,-20,120,40),Color(RED,.71),false,1.,true)
		line(-52,10,104,mark,26,Color(RED,.86),HORIZONTAL_ALIGNMENT_CENTER)
	else:
		# The printed bars encode the actual shelf position and price.
		var code=(selected+1)*1000+price
		for i in 47:
			var stout=1.+float((code>>(i%14))&1)+float(i%6==1)
			draw_line(Vector2(923+i*3.8,459),Vector2(923+i*3.8,488),Color(INK,.83),stout)
	draw_set_transform(Vector2.ZERO)

func draw_pay():
	var color=Color("8d3323") if not pay.is_hovered() else Color("b3432b")
	var caption="买一份"
	if not waiting.is_empty():caption="结算中"
	elif not refusal.is_empty():caption=refusal
	if reverse:caption="继续挑选"
	if pay.disabled:color=Color("4b4840")
	var face=Rect2(880,548,264,60)
	draw_rect(Rect2(878,545,268,69),Color("43362e"))
	if pay.button_pressed or busy>.23:face.position.y+=4
	draw_rect(face,color)
	draw_line(face.position,Vector2(face.end.x,face.position.y),color.lightened(.3),2.)
	if not pay.disabled:
		draw_rect(Rect2(face.position+Vector2(28,13),Vector2(35,34)),Text.INK)
		line(908,face.position.y+38,35,"E",20,INK,HORIZONTAL_ALIGNMENT_CENTER,Text.INDEX)
	line(880 if pay.disabled else 929,face.position.y+39,264 if pay.disabled else 188,caption,22,Text.INK,HORIZONTAL_ALIGNMENT_CENTER)
