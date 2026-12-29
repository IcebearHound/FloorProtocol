extends VBoxContainer
## Only the shelf scrolls. Keep the search field, category and displayed
## quote stable while team members edit the same basket on the host.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Market=preload("res://scripts/campaign/phone_market.gd")
const Watch=preload("res://scripts/campaign/watch_desk.gd")
const Drag=preload("res://scripts/campaign/phone_drag_scroll.gd")
const SHORT={"powerbank":"充电宝","spiderbot":"检修机器狗","drone_cell":"无人机电池"}
const USES={
	"battery":"补充备用电源","parts":"修补受损的门","powerbank":"可充满手机 2 次",
	"camera":"安装后远程查看","drone":"航拍、监控与运货","spiderbot":"移动巡查与检修",
	"drone_cell":"飞行中也能换电","defibrillator":"紧急救援"
}
var a
var c
var delivery
var search: LineEdit
var fleet: Button
var nav={}
var viewport: ScrollContainer
var contents: VBoxContainer
var payment: VBoxContainer
var view="goods"
var preview=false
var last_stamp=0
var saved_offset=0
var expanded={}
var layout_version=0
var terms=""
var from_delivery=false
var pending=-1
var last_serial=0

func mount(apps):
	a=apps; c=a.c; delivery=c.five_day.delivery
	preview=not delivery.selling(c.public)
	name="MarketShelf"
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	c.panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	c.panel_body.add_child(self)
	var top=a.row(self)
	top.add_theme_constant_override("separation",8)
	search=LineEdit.new()
	search.name="MarketSearch"
	search.placeholder_text="搜索商品或用途"
	search.max_length=48
	Glass.search(search); top.add_child(search)
	a.shop_search=search
	search.text_changed.connect(search_for)
	fleet=a.phone.button("社区用车",toggle_fleet,119)
	fleet.name="WatchCatalogue"; fleet.icon=Glass.glyph("car")
	fleet.add_theme_constant_override("icon_max_width",24)
	fleet.add_theme_constant_override("h_separation",6)
	fleet.add_theme_font_size_override("font_size",16)
	top.add_child(fleet)
	var rail=a.row(self)
	rail.add_theme_constant_override("separation",6)
	var tabs=delivery.AISLES.keys()
	if c.public.five_day.event=="D4-02": tabs.append("预约")
	tabs.append("订单")
	for title in tabs:
		var key=a.action(rail,title,select.bind(title))
		key.name="MarketCategory_"+title
		key.autowrap_mode=TextServer.AUTOWRAP_OFF
		key.custom_minimum_size.y=37
		if title=="订单":
			key.icon=Glass.glyph("orders")
			key.expand_icon=true; key.add_theme_constant_override("icon_max_width",23)
		nav[title]=key
	viewport=ScrollContainer.new()
	viewport.name="MarketScroll"
	viewport.size_flags_vertical=Control.SIZE_EXPAND_FILL
	viewport.custom_minimum_size.y=200
	add_child(viewport)
	var drag=Drag.new()
	viewport.add_child(drag); drag.setup(viewport)
	contents=VBoxContainer.new()
	contents.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation",8)
	viewport.add_child(contents)
	payment=VBoxContainer.new()
	payment.name="MarketPayment"
	payment.add_theme_constant_override("separation",6)
	add_child(payment)
	last_serial=int(ledger().serial)
	from_delivery=a.market_orders
	if from_delivery: view="orders"
	elif c.rides.open_desk: view="fleet"
	elif nav.has("预约") and not c.public.five_day.has("local_order"): view="reservation"
	c.rides.open_desk=view=="fleet"
	a.market_orders=false
	sync(true)

func ledger() -> Dictionary:
	return c.public.five_day.get("delivery",delivery.initial())

func clear(parent: Control):
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()

func select(title: String):
	if title=="订单":
		go("goods" if view=="orders" else "orders")
	elif title=="预约":
		go("reservation")
	else:
		delivery.aisle=title
		terms=""; search.text=""
		saved_offset=0
		go("goods",false)

func search_for(value: String):
	terms=value
	saved_offset=0
	go("goods",false)

func toggle_fleet():
	go("goods" if view=="fleet" else "fleet")

func toggle_basket():
	go("goods" if view=="basket" else "basket")

func back() -> bool:
	if view=="goods": return false
	if view=="orders" and from_delivery:
		a.contact="delivery"
		a.phone.open("messages")
	else: go("goods")
	return true

func go(page: String,remember: bool=true):
	if view=="goods" and remember: saved_offset=viewport.scroll_vertical
	if page!="orders": from_delivery=false
	view=page
	c.rides.open_desk=view=="fleet"
	sync(true)

func sync(restart: bool=false):
	var data=c.public
	var s=ledger()
	var f=data.five_day
	# The community loan is independent of paid deliveries. A teammate can
	# confirm the route or collect the equipment with this tab already open.
	var loan=[]
	if nav.has("预约"):
		loan=[f.done.has("route"),c.game.players.size(),f.world.get("hospital_visit",{}).get("donated",false),f.world.get("preparation",{}).get("supplement",0)]
	var stamp=hash([s,f.get("order",{}),f.get("local_order",{}),loan,data.supplies,data.spiderbot.get("owned",false),f.world.get("reserve",{}).get("goods",{}),c.social.cents()])
	if not restart and stamp==last_stamp: return
	last_stamp=stamp
	if nav.has("预约"):
		var status=f.get("local_order",{}).get("status","")
		nav["预约"].visible=status!="received"
		nav["预约"].text="取件" if status=="reserved" else "预约"
		if status=="received" and view=="reservation": view="orders"; restart=true
	if pending>=0 and int(s.revision)!=pending:
		pending=-1
		if int(s.serial)>last_serial and s.cart.is_empty() and view in ["goods","basket"]:
			if view=="goods": saved_offset=viewport.scroll_vertical
			view="orders"; from_delivery=false; restart=true
	last_serial=int(s.serial)
	if view=="basket" and s.cart.is_empty():
		view="goods"; restart=true
	var position=(saved_offset if view=="goods" else 0) if restart else viewport.scroll_vertical
	var wallet=c.panel_body.get_node("PhoneAppHeader/MarketWallet")
	wallet.text="零钱  "+c.social.formatted()
	c.panel_body.get_node("PhoneAppHeader/PhoneBack").tooltip_text="主屏幕" if view=="goods" else "返回配送会话" if from_delivery and view=="orders" else "继续选购"
	var visible_query=terms if view=="goods" else ""
	if search.text!=visible_query: search.text=visible_query
	var query=visible_query.strip_edges()
	fleet.theme_type_variation=&"PhoneOrder" if view=="fleet" else &"Button"
	fleet.text="收起用车" if view=="fleet" else "社区用车"
	var waiting=s.orders.filter(func(item):return item.status not in ["claimed","refunded"]).size()
	nav["订单"].text="订单" if waiting==0 or view=="orders" else "订单 %d"%waiting
	for title in nav:
		var current=(title==delivery.aisle and view=="goods" and query.is_empty()) or (title=="订单" and view=="orders") or (title=="预约" and view=="reservation")
		var button=nav[title]
		button.theme_type_variation=&"PhoneQuiet"
		button.add_theme_color_override("font_color",Glass.APRICOT if current else Glass.MUTED)
		button.add_theme_color_override("icon_normal_color",Glass.APRICOT if current or waiting else Glass.MUTED)
		button.add_theme_stylebox_override("normal",Glass.plate(Color("483025") if current else Color.TRANSPARENT,12,6))
		button.accessibility_description="已选中" if current else ""
	payment.visible=view in ["goods","basket"]
	clear(payment)
	if view=="fleet" and not restart: return # WatchDesk owns live vehicle and seat updates.
	clear(contents)
	match view:
		"reservation":
			c.five_day.phone.equipment_order(a,contents)
		"orders":
			delivery.order_history(a,contents,s)
			if preview:
				a.card(contents,"等待社区来电","回拨核对后，在这里确认首单。确认前可以查看商品的价格、用途和库存。")
			var back=a.action(contents,"浏览商品" if preview else "继续选购",go.bind("goods"),"cart")
			back.theme_type_variation=&"PhoneOrder"
		"fleet": Watch.new().setup(a,contents)
		"basket":
			for item in s.cart: product(item,int(s.cart[item]))
		"goods":
			var entries=delivery.AISLES[delivery.aisle] if query.is_empty() else delivery.GOODS
			for item in entries:
				if not query.is_empty() and not (Catalog.title(item)+" "+SHORT.get(item,"")+" "+description(item)).containsn(query): continue
				product(item,int(s.cart.get(item,0)))
			if contents.get_child_count()==0:
				var empty=a.text(contents,"没有找到相关商品",18,Glass.MUTED)
				empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				empty.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
				empty.custom_minimum_size.y=112
				var reset=a.action(contents,"查看全部"+delivery.aisle,select.bind(delivery.aisle))
				reset.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	if payment.visible: checkout(s)
	restore_offset(position)

func restore_offset(position: int):
	# The old (short) basket still determines the scrollbar range until
	# the new product list has been laid out. Don't clamp its old position
	# to that range, or undo a newer swipe / navigation made during layout.
	layout_version+=1
	var version=layout_version
	viewport.scroll_vertical=position
	if position<=0: return
	var before=viewport.scroll_vertical
	await get_tree().process_frame
	if not is_inside_tree() or version!=layout_version or viewport.scroll_vertical!=before: return
	viewport.scroll_vertical=position

func description(item: String) -> String:
	var info=Catalog.DEFINITIONS[item]
	var effects=[]
	if info.get("hunger",0)>0: effects.append("饱食 +%d"%int(info.hunger))
	if info.get("hydration",0)>0: effects.append("解渴 +%d"%int(info.hydration))
	if info.has("heal"): effects.append("生命 +%d"%int(info.heal))
	return "  ".join(effects) if not effects.is_empty() else USES.get(item,"")

func product(item: String,count: int):
	var title=Catalog.title(item)
	var price=int(Catalog.DEFINITIONS[item].price)
	var can_add=not preview and delivery.available(c.public,item) and a.phone.online()
	var surface=PanelContainer.new()
	surface.name="MarketItem_"+item
	surface.add_theme_stylebox_override("panel",Glass.plate(Glass.SURFACE,16,10))
	contents.add_child(surface)
	var card=VBoxContainer.new()
	card.add_theme_constant_override("separation",8)
	surface.add_child(card)
	var line=a.row(card)
	line.add_theme_constant_override("separation",12)
	var add=c.request.bind("five_delivery","add:"+item,"phone_shop")
	var picture=Button.new()
	picture.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	line.add_child(picture)
	picture.name="Product_"+item
	picture.accessibility_name=("查看：" if preview else "加入：")+title+" · ¥"+str(price)
	picture.tooltip_text=picture.accessibility_name if can_add or preview else "已有或待领取物资已达上限"
	picture.icon=Catalog.ui_icon(item)
	picture.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	picture.expand_icon=true; picture.disabled=not can_add and not preview
	picture.custom_minimum_size=Vector2(76,76)
	picture.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	picture.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	picture.add_theme_constant_override("icon_max_width",70)
	for pair in [["normal","2d3b46"],["hover","405261"],["pressed","24303c"],["disabled","263038"]]:
		picture.add_theme_stylebox_override(pair[0],Glass.plate(Color(pair[1]),12,4))
	var inspect=info_button(line,card,item,title,price,count)
	picture.pressed.connect(inspect if preview else add)
	if preview: return
	var stepper=a.row(line)
	stepper.size_flags_horizontal=Control.SIZE_SHRINK_END
	stepper.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stepper.add_theme_constant_override("separation",4)
	if count>0:
		var less=step(stepper,"minus","移除："+title,c.request.bind("five_delivery","remove:"+item,"phone_shop"))
		less.name="Remove_"+item
		var number=a.text(stepper,str(count),18)
		number.custom_minimum_size.x=24
		number.autowrap_mode=TextServer.AUTOWRAP_OFF
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if can_add or count>0:
		var more=step(stepper,"plus",("再加一件" if count>0 else "加购")+title,add)
		more.name="Add_"+item
		more.disabled=not can_add
		if not can_add: more.tooltip_text="已达上限"
	else:
		var sold=a.text(stepper,"已拥有" if item=="spiderbot" and c.public.spiderbot.get("owned",false) else "已达上限",16,Glass.MUTED)
		sold.autowrap_mode=TextServer.AUTOWRAP_OFF

func info_button(line: Control,card: Control,item: String,title: String,price: int,count: int) -> Callable:
	# Leave the picture and +/- as single-tap actions. The label opens
	# the same use instructions as the backpack, without changing a quote.
	var tap_area=PanelContainer.new()
	tap_area.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	tap_area.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(tap_area)
	var info=Button.new()
	info.name="ProductInfo_"+item
	info.theme_type_variation=&"PhoneQuiet"
	info.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	info.tooltip_text="查看用途和库存"
	info.accessibility_name=title+"，单价 ¥%d，查看用途和库存"%price
	tap_area.add_child(info)
	var details=VBoxContainer.new()
	details.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation",1)
	tap_area.add_child(details)
	var heading=a.row(details)
	heading.add_theme_constant_override("separation",5)
	var label=a.text(heading,SHORT.get(item,title),18)
	label.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.add_theme_font_override("font",Glass.emphasis())
	var mark=TextureRect.new()
	mark.custom_minimum_size=Vector2(17,17)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.modulate=Glass.MUTED
	heading.add_child(mark)
	a.text(details,description(item),15,Glass.MUTED)
	var cost=a.text(details,"¥%d"%price,20,Glass.APRICOT)
	cost.autowrap_mode=TextServer.AUTOWRAP_OFF
	details.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in details.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var notes=VBoxContainer.new()
	notes.name="ProductNotes_"+item
	notes.add_theme_constant_override("separation",6)
	card.add_child(notes)
	var update=func():
		notes.visible=expanded.has(item)
		mark.texture=Glass.glyph("up" if notes.visible else "down")
		info.tooltip_text="收起详情" if notes.visible else "查看用途和库存"
		if notes.visible and not notes.get_child_count(): show_notes(notes,item,count)
	update.call()
	var inspect=func():
		if expanded.has(item): expanded.erase(item)
		else: expanded[item]=true
		update.call()
		if notes.visible: reveal_details(card)
	info.pressed.connect(inspect)
	return inspect

func show_notes(notes: Control,item: String,count: int):
	notes.add_child(HSeparator.new())
	var owned=delivery.order_stock(c.public,item)
	if item=="spiderbot" and c.public.spiderbot.get("owned",false): owned=1
	var due=delivery.pending_amount(ledger(),item)
	a.text(notes,"已有 %d    待领取 %d    车内 %d    上限 %d"%[owned,due,count,1 if item=="spiderbot" else 12],16,Glass.APRICOT)
	var usage=""
	match item:
		"powerbank": usage="停电时也能用。拿到手里按 E 连接手机，可边走边充。"
		"drone":
			var intro=preload("res://scripts/campaign/item_introduction.gd")
			usage=intro.DESCRIPTIONS.get(item,"签收后打开手机「无人机」，可以航拍、悬停监控，也能运送一件物品。")
		_: usage=c.campaign_inventory.inventory_notes(item)
	a.text(notes,usage,16)

func reveal_details(card: Control):
	await get_tree().process_frame
	if is_instance_valid(card) and card.is_inside_tree(): viewport.ensure_control_visible(card)

func step(parent: Control,icon: String,title: String,callback: Callable) -> Button:
	var button=a.action(parent,"",callback)
	Glass.circle(button,icon)
	button.custom_minimum_size=Vector2(40,40)
	button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	button.accessibility_name=title; button.tooltip_text=title
	var plus=icon=="plus"
	for pair in [["normal","ffb274","344454"],["hover","ffc490","45596d"],["pressed","ec915a","25313d"]]:
		button.add_theme_stylebox_override(pair[0],Glass.plate(Color(pair[1 if plus else 2]),20,8))
	if plus:
		for state in ["normal","hover","pressed","focus"]: button.add_theme_color_override("icon_"+state+"_color",Color("432715"))
	return button

func checkout(s: Dictionary):
	if preview:
		var note=a.action(payment,"商品预览  ·  确认社区首单后可加购",go.bind("orders"),"orders")
		note.name="MarketPreview"
		note.add_theme_color_override("font_color",Glass.APRICOT)
		note.custom_minimum_size.y=48
		return
	var subtotal=delivery.total(s.cart)-delivery.SHIPPING
	var tray=Market.Tray.new()
	tray.fill(payment,s.cart,delivery.SHIPPING,delivery.EXPRESS,subtotal,view=="basket")
	if s.cart.is_empty(): return
	tray.pressed.connect(toggle_basket)
	var actions=a.row(payment)
	actions.add_theme_constant_override("separation",8)
	var valid=s.orders.size()<60 and s.cart.keys().all(func(item):return delivery.available(c.public,item,0))
	for rush in [false,true]:
		var total=delivery.total(s.cart,rush)
		var fare=delivery.EXPRESS if rush else delivery.SHIPPING
		var due=total*100
		var difference=due-c.social.cents()
		var reserve=delivery.needs_lamp(c.public) and difference+3900>0
		var title="无人机急送" if rush else "次日自提"
		var amount="支付 ¥%d"%total
		if not valid: amount="订单记录已满" if s.orders.size()>=60 else "请调整数量"
		elif difference>0: amount="还差 "+delivery.Accounts.money(difference)
		elif reserve: amount="首晚手电筒需留 ¥39"
		# The request uses the exact revision that produced these prices.
		var button=a.action(actions,title+" · 运费 ¥%d\n"%fare+amount,pay.bind(int(s.revision),rush))
		button.name="ExpressCheckout" if rush else "StandardCheckout"
		button.disabled=not valid or difference>0 or reserve
		button.accessibility_name=amount if button.disabled else ("无人机急送 共付 ¥" if rush else "支付额外订单 ¥")+str(total)
		button.accessibility_description=title+"，运费 ¥%d，合计 ¥%d"%[fare,total]
		button.custom_minimum_size.y=64
		button.add_theme_font_size_override("font_size",16)
		button.theme_type_variation=&"Button" if rush else &"PhoneOrder"

func pay(revision: int,rush: bool):
	pending=revision
	c.request("five_delivery",("express:" if rush else "checkout:")+str(revision),"phone_shop")
