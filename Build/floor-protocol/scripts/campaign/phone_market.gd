extends RefCounted
## One waybill per real order, including the visible goods at checkout.
## The handover still happens at the original counter or the apartment.
const Ink=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const LABEL=preload("res://assets/fieldwork/waybill.png")
const SIGN=preload("res://assets/fieldwork/dispatch.png")
const PAPER_INK=Color("232d29")
const RED=Color("993921")
const GREEN=Color("175047")
const MINT=Color("a5ddc6")

static func header(apps,f: Dictionary):
	var owners=apps.row(apps.c.panel_body)
	owners.name="ParcelCounter"
	var sign=TextureRect.new(); sign.texture=SIGN; sign.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sign.custom_minimum_size=Vector2(149,50)
	sign.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.accessibility_name="槐荫到家 · 槐荫驿站"
	owners.add_child(sign)
	var wallet=apps.text(owners,"零钱  "+apps.c.social.formatted(),17)
	wallet.name="MarketWallet"
	wallet.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for key in ["order","local_order"]:
		if not f.has(key): continue
		var record=f[key]
		var state=str(record.status)
		var word="已签收"
		if state=="paid":
			word="今早送到门口" if int(apps.c.public.day)>=int(record.get("due_day",2)) else "明早送到门口"
		if state=="reserved": word="已预留 · 现场取"
		var bar=apps.row(apps.c.panel_body)
		var check=TextureRect.new(); check.texture=Catalog.ui_icon("camera" if key=="order" else "spiderbot")
		check.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; check.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		check.custom_minimum_size=Vector2(32,32); bar.add_child(check)
		var title=apps.text(bar,"首单  "+str(record.get("number","")) if key=="order" else str(record.get("number","社区现货预约")),16)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var done=apps.text(bar,word,16,MINT if state=="received" else apps.ACCENT)
		done.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; done.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

class Tray extends Control:
	var goods={}
	var images=[]
	var shipping=0
	func fill(parent: Control,cart: Dictionary,fare: int,due: int):
		name="DeliveryBasket"
		mouse_filter=MOUSE_FILTER_IGNORE
		shipping=fare
		goods=cart.duplicate()
		var words=[]
		for item in goods:
			images.append(Catalog.ui_icon(item))
			words.append(Catalog.title(item)+" ×"+str(goods[item]))
		custom_minimum_size.y=46+ceili(goods.size()/4.)*55
		accessibility_name="全队购物车 "+", ".join(words)+"。含运费 ¥%d，共 ¥%d。"%[fare,due]
		parent.add_child(self)
	func _draw():
		draw_string(Ink.BODY,Vector2(12,25),"全队购物车",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Ink.INK)
		draw_string(Ink.BODY,Vector2(0,25),"明早到站  ·  运费 ¥%d"%shipping,HORIZONTAL_ALIGNMENT_RIGHT,size.x-12,15,Ink.MUTED)
		var width=(size.x-16)*.25
		var items=goods.keys()
		for i in items.size():
			var at=Vector2(8+(i%4)*width,35+(i/4)*55)
			draw_texture_rect(images[i],Rect2(at,Vector2(49,49)),false)
			draw_string(Ink.INDEX,at+Vector2(47,32),"×"+str(goods[items[i]]),HORIZONTAL_ALIGNMENT_LEFT,-1,18,MINT)
		draw_line(Vector2(12,size.y-2),Vector2(size.x-12,size.y-2),Color("ffffff28"))

class Slip extends Control:
	var number=""
	var status=""
	var articles=[]
	var paid=0
	var tone=GREEN
	func stamp(body: Control,row: Dictionary):
		name="Waybill"+str(row.id)
		number=str(row.number); paid=int(row.paid)
		status={
			"airborne":"无人机配送中","express":"急送 · 家门口","ordered":"已付 · 第%d天到站"%int(row.delivery_day),"station":"已到站","queued":"等门口空闲",
			"reserved":"配送中 · 原货保留","door":"门边待核验","claimed":"已领取","refunded":"已退货款与运费"
		}[row.status]
		if row.status in ["queued","reserved","door"]: tone=RED
		mouse_filter=MOUSE_FILTER_IGNORE
		var words=[]
		for key in row.goods:
			var count=int(row.goods[key])
			var label={"powerbank":"充电宝","spiderbot":"检修机器狗"}.get(key,Catalog.title(key))
			if articles.is_empty() and row.goods.size()==1: label=Catalog.title(key)
			articles.append([Catalog.ui_icon(key),label,count])
			words.append(label+" ×"+str(count))
		custom_minimum_size.y=86.+ceili(articles.size()/2.)*39.
		accessibility_name=number+"  "+status+"，"+"、".join(words)+"。实付 ¥"+str(paid)
		body.add_child(self)
	func _draw():
		var w=size.x
		# Keep the rule above the merchandise, even on longer waybills.
		var dim=LABEL.get_size()
		draw_texture_rect_region(LABEL,Rect2(0,0,w,40),Rect2(0,0,dim.x,dim.y*.327))
		draw_texture_rect_region(LABEL,Rect2(0,40,w,size.y-79),Rect2(0,dim.y*.327,dim.x,dim.y*.373))
		draw_texture_rect_region(LABEL,Rect2(0,size.y-39,w,39),Rect2(0,dim.y*.70,dim.x,dim.y*.30))
		draw_string(Ink.INDEX,Vector2(32,25),number,HORIZONTAL_ALIGNMENT_LEFT,w*.46,17,PAPER_INK)
		draw_string(Ink.BODY,Vector2(w*.52,25),status,HORIZONTAL_ALIGNMENT_RIGHT,w*.48-13,16,tone)
		var col=(w-38.)*(1. if articles.size()==1 else .5)
		var top=43.
		for i in articles.size():
			var at=Vector2(28+(i%2)*col,top+(i/2)*39)
			var entry=articles[i]
			draw_texture_rect(entry[0],Rect2(at,Vector2(34,34)),false)
			draw_string(Ink.BODY,at+Vector2(37,23),entry[1],HORIZONTAL_ALIGNMENT_LEFT,col-64,15,PAPER_INK)
			draw_string(Ink.INDEX,at+Vector2(col-32,23),"×"+str(entry[2]),HORIZONTAL_ALIGNMENT_LEFT,-1,15,GREEN)
		draw_string(Ink.BODY,Vector2(w*.55,size.y-13),"实付 ¥"+str(paid),HORIZONTAL_ALIGNMENT_RIGHT,w*.45-23,16,PAPER_INK)
