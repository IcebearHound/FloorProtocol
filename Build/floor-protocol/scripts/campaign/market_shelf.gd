extends VBoxContainer
## The header, search field and payment strip stay outside the scrolling page.
## Navigating back restores that page, not a reconstructed shopping session.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Market=preload("res://scripts/campaign/phone_market.gd")
const Watch=preload("res://scripts/campaign/watch_desk.gd")
const Drag=preload("res://scripts/campaign/phone_drag_scroll.gd")
const TITLES={"goods":"槐荫商城","fleet":"社区用车","reservation":"社区预约","basket":"购物车",
	"orders":"我的订单","detail":"商品详情","photo":"商品图片","library":"收藏与足迹",
	"review":"确认订单","receipt":"订单详情","tracking":"物流详情","story":"社区订单"}
var a
var c
var delivery
var catalogue=preload("res://scripts/campaign/market_catalogue.gd").new()
var orders=preload("res://scripts/campaign/market_orders.gd").new()
var top: HBoxContainer
var rail: HBoxContainer
var search: LineEdit
var fleet: Button
var sorting: Button
var nav={}
var viewport: ScrollContainer
var contents: VBoxContainer
var payment: VBoxContainer
var view="goods"
var target=""
var trail=[]
var preview=false
var history_only=false
var last_stamp=0
var saved_offset=0
var layout_version=0
var terms=""
var from_delivery={}
var quote={}
var pending=-1
var shown_page=""
var transition: Tween

func mount(apps):
	a=apps; c=a.c; delivery=c.five_day.delivery
	history_only=not delivery.operating(c.public)
	preview=not delivery.selling(c.public)
	name="MarketShelf"
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	c.panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	c.panel_body.add_child(self)
	make_search()
	make_rail()
	viewport=ScrollContainer.new()
	viewport.name="MarketScroll"
	viewport.size_flags_vertical=Control.SIZE_EXPAND_FILL
	viewport.custom_minimum_size.y=200
	add_child(viewport)
	var drag=Drag.new()
	viewport.add_child(drag); drag.setup(viewport)
	contents=VBoxContainer.new()
	contents.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation",10)
	viewport.add_child(contents)
	payment=VBoxContainer.new()
	payment.name="MarketPayment"
	payment.add_theme_constant_override("separation",6)
	add_child(payment)
	catalogue.setup(self)
	orders.setup(self)
	if a.market_orders:
		from_delivery=a.market_return
		target=a.market_target
		if target in ["order","local_order"]: view="story"
		elif target.is_valid_int(): view="tracking"
		else: view="orders"
	elif history_only: view="orders"
	elif c.rides.open_desk: view="fleet"
	elif nav.has("预约") and not c.public.five_day.has("local_order"): view="reservation"
	sync(true)

func make_search():
	top=a.row(self)
	top.add_theme_constant_override("separation",7)
	search=LineEdit.new(); search.name="MarketSearch"
	search.placeholder_text="搜索商品或用途"
	search.max_length=48
	Glass.search(search); top.add_child(search)
	for state in ["normal","focus"]:
		var border=Glass.style("field",9).duplicate()
		border.set_corner_radius_all(23)
		border.content_margin_left=41
		border.set_border_width_all(2 if state=="focus" else 1)
		border.border_color=Glass.APRICOT if state=="focus" else Color("ac7450")
		search.add_theme_stylebox_override(state,border)
	a.shop_search=search
	search.text_changed.connect(search_for)
	search.text_submitted.connect(func(_text): search.release_focus())
	fleet=a.phone.button("社区用车",toggle_fleet,115)
	fleet.name="WatchCatalogue"; fleet.icon=Glass.glyph("car")
	fleet.add_theme_constant_override("icon_max_width",24)
	fleet.add_theme_constant_override("h_separation",6)
	fleet.add_theme_font_size_override("font_size",16)
	top.add_child(fleet)
	var library=a.phone.button("",open_page.bind("library"),44)
	library.name="MarketLibrary"; library.tooltip_text="收藏与足迹"; library.accessibility_name=library.tooltip_text
	Glass.circle(library,"heart")
	library.add_theme_color_override("icon_normal_color",Glass.APRICOT)
	top.add_child(library)

func make_rail():
	rail=a.row(self)
	rail.add_theme_constant_override("separation",4)
	var tabs=delivery.AISLES.keys()
	if c.public.five_day.event=="D4-02": tabs.append("预约")
	tabs.append("订单")
	for title in tabs:
		var key=a.action(rail,title,select.bind(title))
		key.name="MarketCategory_"+title
		key.autowrap_mode=TextServer.AUTOWRAP_OFF
		key.custom_minimum_size.y=37
		key.add_theme_font_size_override("font_size",16)
		if title=="订单":
			key.icon=Glass.glyph("orders")
			key.expand_icon=true; key.add_theme_constant_override("icon_max_width",21)
			key.add_theme_constant_override("h_separation",3)
		nav[title]=key
	sorting=a.action(rail,"价格",cycle_price)
	sorting.theme_type_variation=&"PhoneQuiet"; sorting.name="MarketSort"
	sorting.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	sorting.expand_icon=true
	sorting.add_theme_constant_override("icon_max_width",18)
	sorting.add_theme_constant_override("h_separation",1)
	sorting.add_theme_font_size_override("font_size",16)

func ledger() -> Dictionary:
	return c.public.five_day.get("delivery",delivery.initial())

func clear(parent: Control):
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()

func select(title: String):
	if title=="订单":
		if view=="orders": show_goods()
		else: open_page("orders")
	elif title=="预约":
		if view!="reservation": open_page("reservation")
	else:
		delivery.aisle=title
		terms=""; search.text=""
		saved_offset=0
		show_goods()

func cycle_price():
	catalogue.sort_order={0:1,1:-1,-1:0}[catalogue.sort_order]
	saved_offset=0
	sync(true)

func search_for(value: String):
	if history_only: return
	terms=value
	saved_offset=0
	show_goods()

func toggle_fleet():
	if view=="fleet": back()
	else: open_page("fleet")

func toggle_basket():
	if view=="basket": back()
	else: open_page("basket")

func remember(item: String):
	a.market_recent.erase(item)
	a.market_recent.push_front(item)
	open_page("detail",item)

func show_goods():
	trail.clear(); from_delivery={}
	view="goods"; target=""
	sync(true,saved_offset)

func open_page(page: String,key: String=""):
	if view=="goods": saved_offset=viewport.scroll_vertical
	# Reopening the basket from an item already being edited must not
	# build a basket -> item -> basket cycle.
	for i in range(trail.size()-1,-1,-1):
		if trail[i].view==page and trail[i].target==key:
			trail.resize(i+1)
			back()
			return
	trail.append({"view":view,"target":target,"offset":viewport.scroll_vertical})
	view=page; target=key
	sync(true)

func back() -> bool:
	if not trail.is_empty():
		var page=trail.pop_back()
		view=page.view; target=page.target
		sync(true,int(page.offset))
	elif not from_delivery.is_empty():
		a.phone.juxin.restore_frame(from_delivery)
	elif view=="goods" or history_only: return false
	else: show_goods()
	return true

func refresh_header(s: Dictionary):
	var root=view in ["goods","orders","reservation","fleet"]
	c.panel_body.get_node("StoreSections").visible=root and (view!="orders" or history_only)
	top.visible=view in ["goods","fleet"]
	rail.visible=root and not history_only
	c.rides.open_desk=view=="fleet"
	var header=c.panel_body.get_node("PhoneAppHeader")
	header.get_node("MarketTitle").text=TITLES[view]
	header.get_node("MarketWallet").text="零钱  "+c.social.formatted()
	var previous="主屏幕" if view=="goods" or history_only else "继续选购"
	if not trail.is_empty(): previous="返回"+TITLES[trail.back().view]
	elif not from_delivery.is_empty(): previous="返回巨信"
	var back_key=header.get_node("PhoneBack")
	back_key.tooltip_text=previous; back_key.accessibility_name=previous
	if not rail.visible: return
	fleet.theme_type_variation=&"PhoneOrder" if view=="fleet" else &"Button"
	fleet.text="收起用车" if view=="fleet" else "社区用车"
	if search.text!=terms: search.text=terms
	var waiting=s.orders.filter(func(item):return item.status not in ["claimed","refunded"]).size()
	var order_key=nav["订单"]
	order_key.text="订单" if waiting==0 or view=="orders" else "订单 "+str(waiting)
	order_key.icon=Glass.glyph("orders") if waiting==0 or view=="orders" else null
	sorting.visible=view=="goods"
	var direction=catalogue.sort_order
	sorting.icon=Glass.glyph("up" if direction>0 else "down" if direction<0 else "sort")
	sorting.add_theme_color_override("font_color",Glass.MUTED if direction==0 else Glass.APRICOT)
	sorting.add_theme_color_override("icon_normal_color",Glass.MUTED if direction==0 else Glass.APRICOT)
	sorting.tooltip_text={0:"按价格从低到高",1:"按价格从高到低",-1:"恢复默认顺序"}[direction]
	sorting.accessibility_name=sorting.tooltip_text
	for title in nav:
		var current=(title==delivery.aisle and view=="goods" and terms.strip_edges().is_empty()) or (title=="订单" and view=="orders") or (title=="预约" and view=="reservation")
		var button=nav[title]
		button.theme_type_variation=&"PhoneQuiet"
		button.add_theme_color_override("font_color",Glass.APRICOT if current or (title=="订单" and waiting>0) else Glass.MUTED)
		button.add_theme_color_override("icon_normal_color",Glass.APRICOT if current else Glass.MUTED)
		button.add_theme_stylebox_override("normal",Glass.plate(Color("483025") if current else Color.TRANSPARENT,17,5))
		button.accessibility_description="已选中" if current else ""

func sync(restart: bool=false,offset: int=0):
	var data=c.public
	var s=ledger()
	var f=data.five_day
	# The community loan is independent of paid deliveries. A teammate can
	# confirm the route or collect the equipment with this tab already open.
	var loan=[]
	if nav.has("预约"):
		loan=[f.done.has("route"),c.game.players.size(),f.world.get("hospital_visit",{}).get("donated",false),f.world.get("preparation",{}).get("supplement",0)]
	var stamp=hash([s,f.get("order",{}),f.get("local_order",{}),loan,data.supplies,data.spiderbot.get("owned",false),
		f.world.get("reserve",{}).get("goods",{}),c.social.cents(),delivery.order_stock(data,"drone")])
	if not restart and stamp==last_stamp: return
	last_stamp=stamp
	if nav.has("预约"):
		var status=f.get("local_order",{}).get("status","")
		nav["预约"].visible=status!="received"
		nav["预约"].text="取件" if status=="reserved" else "预约"
		if status=="received" and view=="reservation":
			view="orders"; trail.clear(); restart=true
	if pending>=0 and int(s.revision)!=pending:
		pending=-1
		if view=="review" and int(s.serial)>quote.serial:
			var placed=delivery.order(data,quote.serial+1)
			if placed.get("goods",{})==quote.cart and placed.get("express",false)==quote.rush and placed.get("paid",0)==quote.total:
				view="receipt"; target=str(int(placed.id))
				trail.clear(); from_delivery={}; restart=true
	refresh_header(s)
	if view=="fleet" and not restart: return # WatchDesk owns the live vehicle list.
	var position=offset if restart else viewport.scroll_vertical
	clear(payment); clear(contents)
	match view:
		"reservation": c.five_day.phone.equipment_order(a,contents)
		"orders": orders.index(s)
		"story": orders.story(target)
		"receipt","tracking": orders.receipt(s,delivery.order(data,int(target)),view=="tracking")
		"review": orders.review(s)
		"fleet": Watch.new().setup(a,contents)
		"goods": catalogue.browse(s,terms.strip_edges())
		"library": catalogue.library(s)
		"detail": catalogue.detail(s,target)
		"photo": catalogue.photo(target)
		"basket": catalogue.basket(s)
	if view in ["goods","basket","detail","library"]: checkout(s)
	payment.visible=payment.get_child_count()>0
	restore_offset(position)
	# Keep the keyboard, scroll and figures steady on an incoming cart
	# update. Only a navigation should transition to a different page.
	if shown_page!=view:
		if transition and transition.is_valid(): transition.kill()
		if not shown_page.is_empty():
			transition=contents.create_tween().set_ignore_time_scale(true)
			transition.tween_property(contents,"modulate:a",1.,.13).from(.58)
		shown_page=view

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

func panel(parent: Control,padding: int=13,tint: Color=Glass.SURFACE) -> VBoxContainer:
	var shell=PanelContainer.new()
	shell.add_theme_stylebox_override("panel",Glass.plate(tint,16,padding))
	shell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(shell)
	var box=VBoxContainer.new()
	box.add_theme_constant_override("separation",8)
	shell.add_child(box)
	return box

func line(parent: Control,words: String,px: int=17,tone: Color=Glass.INK) -> Label:
	var label=a.text(parent,words,px,tone)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return label

func glyph(parent: Control,art: Texture2D,width: int,tone: Color=Color.WHITE) -> TextureRect:
	var image=TextureRect.new()
	image.texture=art; image.modulate=tone
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size.x=width
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func pill(parent: Control,caption: String,callback: Callable,strong=false) -> Button:
	var button=a.action(parent,caption,callback)
	button.theme_type_variation=&"PhoneOrder" if strong else &"Button"
	button.custom_minimum_size.y=48
	for state in ["normal","hover","pressed"]:
		var color=Color("b9461a") if strong else Glass.LIFTED
		if state=="hover": color=color.lightened(.09)
		if state=="pressed": color=color.darkened(.16)
		button.add_theme_stylebox_override(state,Glass.plate(color,24,7))
	button.add_theme_stylebox_override("disabled",Glass.plate(Color("252c33"),24,7))
	return button

func strip(parent: Control,items: Array,active: String,callback: Callable,prefix: String):
	var strip_row=a.row(parent)
	strip_row.add_theme_constant_override("separation",4)
	for title in items:
		var button=a.action(strip_row,title,callback.bind(title))
		button.name=prefix+title
		button.theme_type_variation=&"PhoneQuiet"
		button.add_theme_font_size_override("font_size",16)
		if active==title:
			button.add_theme_stylebox_override("normal",Glass.plate(Color("483025"),19,5))
			button.add_theme_color_override("font_color",Glass.APRICOT)
			button.accessibility_description="已选中"
		else: button.add_theme_color_override("font_color",Glass.MUTED)

func empty(message: String):
	var hint=a.text(contents,message,17,Glass.MUTED)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hint.custom_minimum_size.y=112

func problem(s: Dictionary,rush: bool) -> String:
	if preview or not a.phone.online(): return "暂停接单"
	if pending>=0: return "正在确认订单"
	if s.cart.is_empty(): return "购物车为空"
	if s.orders.size()>=60: return "订单记录已满"
	for item in s.cart:
		if not delivery.available(c.public,item,0): return "请调整数量"
	var difference=delivery.total(s.cart,rush)*100-c.social.cents()
	if difference>0: return "还差 "+delivery.Accounts.money(difference)
	if delivery.needs_lamp(c.public) and difference+3900>0: return "首晚手电筒需留 ¥39"
	return ""

func checkout(s: Dictionary):
	if preview:
		var note=a.action(payment,"商品预览  ·  确认社区首单后可加购",open_page.bind("orders"),"orders")
		note.name="MarketPreview"
		note.add_theme_color_override("font_color",Glass.APRICOT)
		note.custom_minimum_size.y=48
		return
	if view=="basket" and s.cart.is_empty():
		pill(payment,"去逛逛",show_goods,true)
		return
	var subtotal=delivery.total(s.cart)-delivery.SHIPPING
	var tray=Market.Tray.new()
	tray.fill(payment,s.cart,delivery.SHIPPING,delivery.EXPRESS,subtotal,view=="basket")
	tray.pressed.connect(toggle_basket)
	if view=="detail":
		catalogue.detail_actions(s,target)
		return
	if s.cart.is_empty(): return
	var actions=a.row(payment)
	actions.add_theme_constant_override("separation",8)
	for rush in [false,true]:
		var total=delivery.total(s.cart,rush)
		var fare=delivery.EXPRESS if rush else delivery.SHIPPING
		var title="无人机急送" if rush else "次日自提"
		var issue=problem(s,rush)
		var caption=title+" · 运费 ¥%d\n"%fare+("去结算 ¥%d"%total if issue.is_empty() else issue)
		var button=pill(actions,caption,review_order.bind(int(s.revision),rush),not rush)
		button.name="ExpressCheckout" if rush else "StandardCheckout"
		button.disabled=not issue.is_empty()
		button.accessibility_name=issue if button.disabled else title+"结算 ¥"+str(total)
		button.accessibility_description="运费 ¥%d，合计 ¥%d，下一步核对订单"%[fare,total]
		button.custom_minimum_size.y=62
		button.add_theme_font_size_override("font_size",16)

# A quote is a snapshot, never a live alias for the shared cart. Even a
# teammate removing and re-adding the same item invalidates the old consent.
func review_order(revision: int,rush: bool):
	var s=ledger()
	if pending>=0 or int(s.revision)!=revision or s.cart.is_empty(): return
	quote={"revision":revision,"serial":int(s.serial),"cart":s.cart.duplicate(),
		"rush":rush,"total":delivery.total(s.cart,rush)}
	if view=="review": sync(true)
	else: open_page("review")

func quote_changed(s: Dictionary) -> bool:
	return int(s.revision)!=quote.revision or s.cart!=quote.cart or delivery.total(s.cart,quote.rush)!=quote.total

func pay(revision: int,rush: bool):
	var s=ledger()
	if pending>=0 or view!="review" or quote.revision!=revision or quote.rush!=rush: return
	if quote_changed(s) or not problem(s,rush).is_empty():
		sync(true)
		return
	pending=revision
	var confirm=payment.find_child("ConfirmOrder",true,false)
	confirm.disabled=true; confirm.text="正在确认…"
	c.request("five_delivery",("express:" if rush else "checkout:")+str(revision),"phone_shop")
	# The local host may have synchronously delivered the waybill. On a
	# rejected remote request a fresh ledger need not change its revision.
	if pending==revision and is_inside_tree():
		await get_tree().create_timer(5.,true,false,true).timeout
		if is_inside_tree() and pending==revision:
			pending=-1
			sync(true,viewport.scroll_vertical)
