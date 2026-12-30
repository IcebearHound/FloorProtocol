extends RefCounted
## Catalogue, detail, saved goods and the team basket use the exact same
## merchandise artwork, capacities and quantities as the chapter inventory.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const SHORT={"powerbank":"充电宝","spiderbot":"检修机器狗","drone_cell":"无人机电池"}
const USES={
	"battery":"补充备用电源","parts":"修补受损的门","powerbank":"可充满手机 2 次",
	"camera":"安装后远程查看","drone":"航拍、监控与运货","spiderbot":"遥控巡查、检修与运货",
	"drone_cell":"飞行中也能换电","defibrillator":"紧急救援"
}
var shelf
var a
var c
var delivery
var sort_order=0
var collection="收藏夹"

func setup(store):
	shelf=store; a=store.a; c=store.c; delivery=store.delivery

func description(item: String) -> String:
	var info=Catalog.DEFINITIONS[item]
	var effects=[]
	if info.get("hunger",0)>0: effects.append("饱食 +%d"%int(info.hunger))
	if info.get("hydration",0)>0: effects.append("解渴 +%d"%int(info.hydration))
	if info.has("heal"): effects.append("生命 +%d"%int(info.heal))
	return "  ".join(effects) if not effects.is_empty() else USES.get(item,"")

func price(item: String) -> int:
	return int(Catalog.DEFINITIONS[item].price)

func browse(s: Dictionary,query: String):
	var goods=delivery.AISLES[delivery.aisle].duplicate() if query.is_empty() else delivery.GOODS.duplicate()
	if not query.is_empty():
		goods=goods.filter(func(item): return (Catalog.title(item)+" "+SHORT.get(item,"")+" "+description(item)).containsn(query))
	if sort_order!=0:
		goods.sort_custom(func(l,r): return price(l)<price(r) if sort_order>0 else price(l)>price(r))
	if goods.is_empty():
		shelf.empty("没有找到相关商品")
		var reset=a.action(shelf.contents,"查看全部"+delivery.aisle,shelf.select.bind(delivery.aisle))
		reset.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	else: tiles(s,goods)

func library(s: Dictionary):
	shelf.strip(shelf.contents,["收藏夹","足迹"],collection,choose_collection,"MarketLibrary_")
	var goods=a.market_saved.keys() if collection=="收藏夹" else a.market_recent.duplicate()
	if collection=="收藏夹": goods.reverse()
	if goods.is_empty():
		shelf.empty("点商品旁的爱心，把它放到这里。" if collection=="收藏夹" else "浏览过的商品会留在这里。")
		shelf.pill(shelf.contents,"去逛逛",shelf.show_goods)
		return
	tiles(s,goods)

func choose_collection(value: String):
	collection=value
	shelf.sync(true)

func toggle_save(item: String):
	if not a.market_saved.erase(item): a.market_saved[item]=true
	shelf.sync(true,shelf.viewport.scroll_vertical)

func tiles(s: Dictionary,goods: Array):
	var grid=GridContainer.new()
	grid.name="MarketGrid"; grid.columns=2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	shelf.contents.add_child(grid)
	for item in goods:
		var card=shelf.panel(grid,8)
		card.get_parent().name="MarketItem_"+item
		card.add_theme_constant_override("separation",4)
		var picture=portrait(card,item,116,shelf.remember.bind(item))
		picture.name="Product_"+item
		picture.accessibility_name="查看："+Catalog.title(item)+" · ¥"+str(price(item))
		var save=heart(picture,item)
		save.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		save.offset_left=-39; save.offset_top=4; save.offset_right=-4; save.offset_bottom=39
		info_key(card,item)
		var footer=a.row(card)
		footer.add_theme_constant_override("separation",4)
		var value=shelf.line(footer,"¥%d"%price(item),20,Glass.APRICOT)
		value.custom_minimum_size.x=62
		if not shelf.preview: quantity(footer,item,int(s.cart.get(item,0)),true)

func portrait(parent: Control,item: String,height: int,callback: Callable) -> Button:
	var image=Studio.new()
	image.art=Catalog.ui_icon(item)
	var color=Color("cbd5dc")
	if item in delivery.AISLES["餐食"] or item=="bread": color=Color("e8d7be")
	elif item in delivery.AISLES["医护"]: color=Color("bfdad5")
	elif item in ["water","drone","drone_cell"]: color=Color("c0d5e4")
	elif item in ["powerbank","battery","parts"]: color=Color("d9d1cb")
	image.custom_minimum_size.y=height
	image.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	image.pressed.connect(callback)
	for state in ["normal","hover","pressed"]:
		var tone=color.lightened(.15) if state=="hover" else color.darkened(.08) if state=="pressed" else color
		image.add_theme_stylebox_override(state,Glass.plate(tone,11))
	image.theme_type_variation=&"PhoneQuiet"
	parent.add_child(image)
	return image

func heart(parent: Control,item: String) -> Button:
	var saved=a.market_saved.has(item)
	var button=a.action(parent,"",toggle_save.bind(item))
	button.name="MarketSave_"+item; button.toggle_mode=false
	button.tooltip_text="移出收藏夹" if saved else "收藏商品"
	button.accessibility_name=button.tooltip_text+"："+Catalog.title(item)
	Glass.circle(button,"heart")
	button.custom_minimum_size=Vector2(35,35)
	button.add_theme_constant_override("icon_max_width",22)
	button.add_theme_stylebox_override("normal",Glass.plate(Color("a4381e") if saved else Color("15202bc9"),19,6))
	button.add_theme_color_override("icon_normal_color",Color.WHITE)
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return button

func info_key(parent: Control,item: String) -> Button:
	var b=a.action(parent,"",shelf.remember.bind(item))
	b.name="ProductInfo_"+item
	b.theme_type_variation=&"PhoneQuiet"; b.custom_minimum_size.y=49
	b.accessibility_name=Catalog.title(item)+"，"+description(item)+"，查看详情"
	var words=VBoxContainer.new(); b.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.offset_left=3; words.offset_right=-2
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation",1)
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shelf.line(words,SHORT.get(item,Catalog.title(item)),18).add_theme_font_override("font",Glass.emphasis())
	shelf.line(words,description(item),15,Glass.MUTED)
	return b

func quantity(parent: Control,item: String,count: int,compact=false):
	var title=Catalog.title(item)
	var can_add=delivery.available(c.public,item) and a.phone.online()
	var stepper=a.row(parent)
	stepper.size_flags_horizontal=Control.SIZE_SHRINK_END
	stepper.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stepper.add_theme_constant_override("separation",2 if compact else 6)
	var side=35 if compact else 42
	if count>0:
		var less=step(stepper,"minus","移除："+title,c.request.bind("five_delivery","remove:"+item,"phone_shop"),side)
		less.name="Remove_"+item
		var number=shelf.line(stepper,str(count),16 if compact else 18)
		number.custom_minimum_size.x=21 if compact else 28
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if can_add or count>0:
		var more=step(stepper,"plus","加入："+title+" · ¥"+str(price(item)),c.request.bind("five_delivery","add:"+item,"phone_shop"),side)
		more.name="Add_"+item
		more.disabled=not can_add
		if not can_add: more.tooltip_text="已有、车内和待取件合计已达上限"
	else:
		var sold=shelf.line(stepper,"已拥有" if item=="spiderbot" and c.public.spiderbot.get("owned",false) else "已达上限",15,Glass.MUTED)
		sold.custom_minimum_size.x=65

func step(parent: Control,icon: String,title: String,callback: Callable,side: int) -> Button:
	var button=a.action(parent,"",callback)
	Glass.circle(button,icon)
	button.custom_minimum_size=Vector2(side,side)
	button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	button.accessibility_name=title; button.tooltip_text=title
	button.add_theme_constant_override("icon_max_width",24)
	var plus=icon=="plus"
	for pair in [["normal","ffb274","344454"],["hover","ffc490","45596d"],["pressed","ec915a","25313d"]]:
		button.add_theme_stylebox_override(pair[0],Glass.plate(Color(pair[1 if plus else 2]),21,6))
	if plus:
		for state in ["normal","hover","pressed","focus"]: button.add_theme_color_override("icon_"+state+"_color",Color("432715"))
	return button

func basket(s: Dictionary):
	if s.cart.is_empty():
		shelf.empty("全队购物车还是空的。")
		return
	var store=shelf.panel(shelf.contents)
	var heading=a.row(store)
	shelf.glyph(heading,Glass.glyph("shop"),25,Glass.APRICOT)
	shelf.line(heading,"槐荫到家",18)
	var kind=shelf.line(heading,"全队共享",15,Glass.MUTED)
	kind.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for item in s.cart:
		store.add_child(HSeparator.new())
		var item_row=a.row(store)
		item_row.name="BasketItem_"+item
		var picture=portrait(item_row,item,86,shelf.remember.bind(item))
		picture.custom_minimum_size.x=86
		picture.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		picture.accessibility_name="查看："+Catalog.title(item)
		var description_box=VBoxContainer.new()
		description_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		item_row.add_child(description_box)
		info_key(description_box,item)
		var count=int(s.cart[item])
		var actions=a.row(description_box)
		actions.add_theme_constant_override("separation",6)
		shelf.line(actions,"¥%d"%(price(item)*count),20,Glass.APRICOT)
		quantity(actions,item,count)
	var footer=shelf.line(store,"运费按整单收取，结算前可切换配送方式。",15,Glass.MUTED)
	footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	shelf.pill(shelf.contents,"继续选购",shelf.show_goods)

func detail(s: Dictionary,item: String):
	var card=shelf.panel(shelf.contents,10)
	card.name="ProductNotes_"+item
	var hero=portrait(card,item,188,shelf.open_page.bind("photo",item))
	hero.name="ProductZoom"; hero.accessibility_name="放大商品图："+Catalog.title(item)
	var price_row=a.row(card)
	shelf.line(price_row,"¥%d"%price(item),29,Glass.APRICOT)
	heart(price_row,item)
	a.text(card,Catalog.title(item),21)
	a.text(card,description(item),17,Glass.APRICOT)
	var stock=shelf.panel(shelf.contents)
	var owned=delivery.order_stock(c.public,item)
	if item=="spiderbot" and c.public.spiderbot.get("owned",false): owned=1
	var pending=delivery.pending_amount(s,item)
	var inventory=a.row(stock)
	inventory.add_theme_constant_override("separation",6)
	for stat in [["已有",owned],["待领取",pending],["车内",int(s.cart.get(item,0))],["上限",1 if item=="spiderbot" else 12]]:
		var col=VBoxContainer.new()
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		inventory.add_child(col)
		shelf.line(col,str(stat[1]),20,Glass.APRICOT if stat[0]=="车内" else Glass.INK).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		shelf.line(col,stat[0],15,Glass.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stock.add_child(HSeparator.new())
	var usage=""
	match item:
		"powerbank": usage="停电时也能用。拿到手里按 E 连接手机，可边走边充。"
		"drone":
			var intro=preload("res://scripts/campaign/item_introduction.gd")
			usage=intro.DESCRIPTIONS.get(item,"签收后打开手机「载具与设备」，可以航拍、悬停监控，也能运送一件物品。")
		_: usage=c.campaign_inventory.inventory_notes(item)
	if not usage.is_empty(): a.text(stock,usage,16)
	var shipping=shelf.panel(shelf.contents)
	var header=a.row(shipping)
	shelf.glyph(header,Glass.glyph("track"),24,Glass.APRICOT)
	shelf.line(header,"配送服务",17)
	a.text(shipping,"次日到槐荫驿站自提 ¥%d，也可选无人机急送至家门口 ¥%d。运费按整单收取。"%[delivery.SHIPPING,delivery.EXPRESS],16,Glass.MUTED)

func detail_actions(s: Dictionary,item: String):
	var row=a.row(shelf.payment)
	row.add_theme_constant_override("separation",8)
	if not s.cart.has(item):
		var add=shelf.pill(row,"加入购物车",c.request.bind("five_delivery","add:"+item,"phone_shop"))
		add.name="Add_"+item
		add.disabled=not delivery.available(c.public,item) or not a.phone.online()
		if add.disabled: add.text="已达上限"
	else:
		shelf.line(row,"车内",16,Glass.MUTED).custom_minimum_size.x=36
		quantity(row,item,int(s.cart[item]))
	var cart=shelf.pill(row,"去结算" if not s.cart.is_empty() else "继续选购",shelf.toggle_basket if not s.cart.is_empty() else shelf.back,true)
	cart.name="DetailBasket"

func photo(item: String):
	var hero=portrait(shelf.contents,item,408,shelf.back)
	hero.name="ProductFullImage"; hero.accessibility_name="返回商品详情"
	shelf.line(shelf.contents,Catalog.title(item),20).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	shelf.pill(shelf.payment,"收起大图",shelf.back)

# The original transparent cut-outs keep their aspect ratio at every size.
# The light and grounding shadow are two shared radial textures, not new
# SubViewports or per-item material/shader instances.
class Studio extends Button:
	static var glow: GradientTexture2D
	static var shadow: GradientTexture2D
	var art: Texture2D

	static func light(color: Color) -> GradientTexture2D:
		var fill=GradientTexture2D.new()
		fill.width=128; fill.height=128
		fill.fill=GradientTexture2D.FILL_RADIAL
		fill.fill_from=Vector2(.5,.5); fill.fill_to=Vector2(1.,.5)
		fill.gradient=Gradient.new()
		fill.gradient.colors=PackedColorArray([color,Color(color,0.)])
		return fill

	func _draw():
		if art==null or size.x<=0 or size.y<=0: return
		if glow==null:
			glow=light(Color("ffffffb4"))
			shadow=light(Color("17252948"))
		draw_texture_rect(glow,Rect2(Vector2.ZERO,size),false)
		var span=minf(size.x,size.y)*(.89 if get_draw_mode()==BaseButton.DRAW_PRESSED else .96)
		var extent=art.get_size()*(span/maxf(art.get_width(),art.get_height()))
		var center=size*.5
		draw_texture_rect(shadow,Rect2(center+Vector2(-span*.44,span*.29),Vector2(span*.88,span*.17)),false)
		draw_texture_rect(art,Rect2((center-extent*.5).round(),extent),false)
