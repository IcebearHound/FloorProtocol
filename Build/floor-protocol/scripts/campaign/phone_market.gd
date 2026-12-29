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

static func story_status(record: Dictionary,day: int) -> String:
	if record.status=="paid":
		return "今早送到门口" if day>=int(record.get("due_day",2)) else "明早送到门口"
	if record.status=="reserved": return "已预留 · 现场取"
	return "已签收"

static func brand(apps,parent: Control) -> HBoxContainer:
	var owners=apps.row(parent)
	owners.name="ParcelCounter"
	var sign=TextureRect.new(); sign.texture=SIGN; sign.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sign.custom_minimum_size=Vector2(149,50)
	sign.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.accessibility_name="槐荫到家 · 槐荫驿站"
	owners.add_child(sign)
	return owners

static func header(apps,f: Dictionary,parent: Control=null):
	if parent==null: parent=apps.c.panel_body
	brand(apps,parent)
	for key in ["order","local_order"]:
		if not f.has(key): continue
		var record=f[key]
		var word=story_status(record,int(apps.c.public.day))
		var bar=apps.row(parent)
		var check=TextureRect.new(); check.texture=Catalog.ui_icon("camera" if key=="order" else "spiderbot")
		check.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; check.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		check.custom_minimum_size=Vector2(32,32); bar.add_child(check)
		var title=apps.text(bar,"首单  "+str(record.get("number","")) if key=="order" else str(record.get("number","社区现货预约")),16)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var done=apps.text(bar,word,16,MINT if record.status=="received" else apps.ACCENT)
		done.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; done.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

class Tray extends Button:
	var goods={}
	var shipping=0
	func fill(parent: Control,cart: Dictionary,fare: int,rush: int,subtotal: int,expanded: bool):
		var glass=preload("res://scripts/campaign/phone_glass_theme.gd")
		name="DeliveryBasket"
		shipping=fare
		goods=cart.duplicate()
		var words=[]
		var count=0
		for item in goods:
			words.append(Catalog.title(item)+" ×"+str(goods[item]))
			count+=int(goods[item])
		var empty=count==0
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		custom_minimum_size.y=48
		accessibility_name="全队购物车，暂未选购商品" if empty else "全队购物车 "+", ".join(words)+"。含运费 ¥%d，共 ¥%d。"%[fare,subtotal+fare]
		theme_type_variation=&"PhoneQuiet"
		add_theme_stylebox_override("normal",glass.plate(Color("2b2a2a"),13))
		add_theme_stylebox_override("disabled",glass.plate(glass.SURFACE,13))
		parent.add_child(self)
		var row=HBoxContainer.new()
		add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left=12; row.offset_right=-12
		row.add_theme_constant_override("separation",8)
		var cart_icon=TextureRect.new()
		cart_icon.texture=glass.glyph("cart")
		cart_icon.modulate=glass.APRICOT
		cart_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		cart_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cart_icon.custom_minimum_size.x=26
		row.add_child(cart_icon)
		var caption=Label.new()
		caption.text="全队购物车" if empty else "继续选购" if expanded else "购物车 · %d 件"%count
		caption.add_theme_font_size_override("font_size",16)
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		if not empty:
			for item in goods.keys().slice(0,3):
				var item_icon=TextureRect.new()
				item_icon.texture=Catalog.ui_icon(item)
				item_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				item_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				item_icon.custom_minimum_size.x=28
				row.add_child(item_icon)
		var amount=Label.new()
		amount.text="自提运费 ¥%d  /  急送 ¥%d"%[fare,rush] if empty else "商品 ¥%d"%subtotal
		amount.add_theme_font_size_override("font_size",15 if empty else 17)
		amount.add_theme_color_override("font_color",glass.MUTED if empty else glass.APRICOT)
		row.add_child(amount)
		if not empty:
			var chevron=TextureRect.new()
			chevron.texture=glass.glyph("back" if expanded else "next")
			chevron.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			chevron.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			chevron.custom_minimum_size.x=21
			row.add_child(chevron)
			tooltip_text="返回选购" if expanded else "查看购物车，修改商品数量"
		else: tooltip_text="查看全队购物车"
		for child in find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE

class Slip extends Control:
	var number=""
	var status=""
	var articles=[]
	var paid=0
	var tone=GREEN
	static func status_text(row: Dictionary) -> String:
		return {
			"airborne":"无人机配送中","express":"急送 · 家门口","ordered":"已付 · 第%d天到站"%int(row.delivery_day),"station":"已到站","queued":"等门口空闲",
			"reserved":"配送中 · 原货保留","door":"门边待核验","claimed":"已领取","refunded":"已退货款与运费"
		}[row.status]

	func stamp(body: Control,row: Dictionary):
		name="Waybill"+str(int(row.id))
		number=str(row.number); paid=int(row.paid)
		status=status_text(row)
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
