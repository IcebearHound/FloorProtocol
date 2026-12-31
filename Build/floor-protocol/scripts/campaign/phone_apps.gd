extends RefCounted
const UI=preload("res://scripts/icon_ui.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Avatar=preload("res://scripts/campaign/phone_avatar.gd")
const Echo=preload("res://scripts/campaign/crossed_minutes.gd")
const Prints=preload("res://scripts/campaign/listener_prints.gd")
const VisitRecording=preload("res://scripts/campaign/visit_recording.gd")
const Market=preload("res://scripts/campaign/phone_market.gd")
const INK=Glass.INK
const MUTED=Glass.MUTED
const ACCENT=Glass.BLUE
var phone
var c
var contact=""
var drafts={}
var quotes={}
var chat_targets={}
var entry: LineEdit
var chat_body: VBoxContainer
var chat_scroll: ScrollContainer
var chat_revision=-1
var contact_signature=0
var task_parent: Control
var pending_drafts={}
var error_contact=""
var composer: VBoxContainer
var jump: Button
var delivery_signature=0
var market_orders=false
var market_target=""
var market_saved={}
var market_recent=[]
var market_shelf: VBoxContainer
var record_state={}
var record_target=""
var task_filter="进行中"
var shop_filter="全部"
var shop_query=""
var shop_search: LineEdit
var products: GridContainer
var product_cards={}
var wallet_filter="全部"
var records_tab="线索对照"
var line_page=preload("res://scripts/campaign/night_line_page.gd").new()
var store_section="商城"

static func box(_color: Color,border: Color=Color("304256"),padding: int=16) -> StyleBox:
	return Glass.style("selected" if border==ACCENT else "panel",padding)

func skin():
	var glass=Glass.create(c.game.hud.theme.default_font)
	if c.panel.theme!=glass: c.panel.theme=glass
	c.panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var page=c.handbook.page
	var narrow=page not in phone.WIDE_APPS and page!="camera" and not (page=="tasks" and c.phone_facility.route_tasks_active())
	c.panel.add_theme_stylebox_override("panel",Glass.style("base",0) if narrow and page!="juxin" else Glass.base())

func text(parent: Control,value: String,size: int=17,color: Color=INK) -> Label:
	var label=Label.new(); label.text=value; label.add_theme_font_size_override("font_size",size); label.add_theme_color_override("font_color",color)
	if size>=20: label.add_theme_font_override("font",Glass.emphasis())
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; label.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(label); return label

func card(parent: Control,title: String="",subtitle: String="") -> VBoxContainer:
	var panel=PanelContainer.new(); panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL; panel.add_theme_stylebox_override("panel",box(Color("19283a"))); parent.add_child(panel)
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",12); panel.add_child(body)
	if not title.is_empty(): text(body,title,22)
	if not subtitle.is_empty(): text(body,subtitle,15,MUTED)
	return body

func row(parent: Control) -> HBoxContainer:
	var node=HBoxContainer.new(); node.add_theme_constant_override("separation",14); node.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(node); return node

func grid(parent: Control,minimum: int=340) -> GridContainer:
	var node=GridContainer.new(); node.columns=1; node.size_flags_horizontal=Control.SIZE_EXPAND_FILL; node.add_theme_constant_override("h_separation",16); node.add_theme_constant_override("v_separation",16); parent.add_child(node)
	node.resized.connect(func(): node.columns=maxi(1,int(node.size.x/float(minimum))))
	return node

func action(parent: Control,title: String,callback: Callable,icon: String="") -> Button:
	var button=phone.button(title,callback)
	if icon.is_empty(): button.icon=null
	else:
		UI.decorate(button,icon,title)
		if Glass.icon(icon)!=null: button.icon=Glass.icon(icon)
	parent.add_child(button); return button

func action_detached(title: String,callback: Callable) -> Button:
	var button=phone.button(title,callback); button.icon=null; return button

func tabs(parent: Control,items: Array,selected: String,callback: Callable,disabled: Array=[]):
	var rail=PanelContainer.new()
	rail.add_theme_stylebox_override("panel",Glass.plate(Glass.SURFACE,15,4))
	parent.add_child(rail)
	var flow=HFlowContainer.new(); flow.add_theme_constant_override("h_separation",3)
	flow.add_theme_constant_override("v_separation",4)
	rail.add_child(flow)
	for item in items:
		var b=action(flow,item,callback.bind(item))
		b.custom_minimum_size.x=100 if items.size()>4 else 86
		b.add_theme_font_size_override("font_size",16)
		b.autowrap_mode=TextServer.AUTOWRAP_OFF
		b.disabled=item in disabled
		b.theme_type_variation=&"PhoneTab" if item==selected else &"PhoneQuiet"
		if item!=selected:
			b.add_theme_color_override("font_color",MUTED)
			b.add_theme_stylebox_override("disabled",Glass.plate(Color.TRANSPARENT,12))
		else:
			b.accessibility_description="已选中"
			if "蜂窝时长" in items: b.add_theme_color_override("font_color",Glass.APRICOT)
	return rail

func heading(title: String,subtitle: String):
	text(c.panel_body,title,28); text(c.panel_body,subtitle,16,MUTED)

func track_place(key: String,sound: bool=false):
	if not is_instance_valid(c.targets.get(key)): return
	c.handbook.tracked_place=key; c.handbook.tracked_event=""; c.handbook.map_route_mode="task"
	c.handbook.clear_approach_intent()
	c.handbook.map_frame_request=c.Layout.active(c)
	phone.open("map",sound)

func map_locations() -> Array:
	var locations=[["保安亭","records","门卫 保安室"],["快递站","parcel_desk","槐荫驿站 快递"],["便利店","shop","六一二便利店"],["医院","hospital_pharmacy","槐荫社区医院 药房"],["回家","home_door","A 栋住所 A栋住所 家门"]]
	if c.Layout.active(c):
		locations.append_array([
			["邻里餐馆","diner_service","饭店 餐厅"],["洗衣店","laundry_service","自助洗衣房"],["加油站","gas_service","加油"],
			["弧光 4S 店","arc_advisor","汽车 车行 4S店 车店 买车 摩托 跑车 交付 展厅 试驾 选漆 车漆 分期 东南广场 十字路口 东南街角 林岚 McLaren Elva BWC Spagatti Frack"],
			["园艺值班室","civic_park","中心花园 园艺管理员 公园"],["设备间","power_home","配电箱"],["公交站","transport","槐荫里站"],
			["公寓","lift_call_0","槐荫公寓 电梯"],["宠物寄养","pet_keeper","宠物照护 寄养员 阿岚 领养 寄养屋 小黑 斑斑 阿牧"],["小满披萨","pizza_entry_0","披萨店 披萨店入口"],
			["水塔","civic_water","供水 设备管理员"],["A04 照相馆","civic_abandoned","照相馆 旧屋 看护人 空置旧宅 底片"]
		])
		for gate in Signs.GATES: locations.append([Signs.GATES[gate],"compound_"+gate,"小区"+Signs.GATES[gate]])
		for shaft in Signs.SHAFTS: locations.append([Signs.SHAFTS[shaft],shaft,"梯道 地下通道 下行"])
	return locations.filter(func(place): return is_instance_valid(c.targets.get(place[1])))

func map_search(parent: Control=null,include_navigation: bool=true):
	if parent==null: parent=c.panel_body
	var search=LineEdit.new(); search.name="MapPlaceQuery"; search.placeholder_text="搜索地点"; Glass.search(search); parent.add_child(search)
	var list=ScrollContainer.new(); list.custom_minimum_size.y=272
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(list)
	var places=HFlowContainer.new(); places.add_theme_constant_override("h_separation",8); places.add_theme_constant_override("v_separation",6)
	places.size_flags_horizontal=Control.SIZE_EXPAND_FILL; list.add_child(places)
	for place in map_locations():
		var button=action(places,place[0],track_place.bind(place[1]))
		Signs.decorate(button,"apartment" if place[1]=="lift_call_0" else Signs.symbol(place[1]),19)
		button.custom_minimum_size.x=116; button.add_theme_font_size_override("font_size",16)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		search.text_changed.connect(func(value): button.visible=(place[0]+" "+place[2]).containsn(value.strip_edges()))
	var empty=text(parent,"未找到地点",16,MUTED); empty.hide()
	search.text_changed.connect(func(_v):
		list.scroll_vertical=0
		list.visible=places.get_children().any(func(b):return b.visible)
		empty.visible=not list.visible)
	if include_navigation: Signs.decorate(action(parent,"导航当前任务",navigate_current_task),"route")

func navigate_current_task():
	c.handbook.tracked_place=""; c.handbook.tracked_event=""; c.handbook.map_route_mode="task"
	c.handbook.select_current_approach()
	c.handbook.map_frame_request=c.Layout.active(c) and not c.handbook.destination().is_empty()
	phone.open("tasks" if c.five_day.enabled() and phone.needs_phone("map") and c.handbook.destination().is_empty() else "map",false)

func tasks():
	if c.five_day.enabled(): c.five_day.phone.render(self,"tasks"); return
	heading("邻里互助", "邻居委托 · 社区兼职 · 跑腿服务")
	if not c.active:
		var layout=grid(c.panel_body,440)
		for job in c.game.guidance.catalogue():
			var body=card(layout,job.label,"可选任务" if job.optional else "撤离主线")
			action(body,"追踪这项任务",func(): c.game.guidance.refresh(); c.game.guidance.track(job.key); c.close_panel(),"track")
		return
	tabs(c.panel_body,["进行中","已完成","全部"],task_filter,func(value): task_filter=value; phone.open("tasks",false))
	var layout=grid(c.panel_body,460)
	task_parent=layout
	phone.task_card("main","当前主线",c.goal_text(),"track",false)
	if not c.public.get("home_tasks",{}).get("parcel_done",false): phone.task_card("main","包裹交接","到快递站领取包裹，再送往 101 住户。","parcel",false)
	if c.Layout.active(c):
		for key in c.State.Civic.JOBS:
			var job=c.State.Civic.JOBS[key]
			phone.task_card("civic:"+key,job.title,c.State.Civic.label(c.public,key),job.item,c.State.Civic.state(c.public,key).get("paid",false),c.State.Civic.destination(c.public,key).is_empty())
	phone.task_card("spiderbot","窗外检修","窗边检修 → 开窗放出 → 室外检修 → 收回底座","spiderbot",c.public.get("spiderbot",{}).get("paid",false))
	for key in c.State.Jobs.ORDER:
		var job=c.State.Jobs.JOBS[key]
		phone.task_card(key,job.title,c.State.Jobs.label(c.public,key),job.item,c.State.Jobs.done(c.public,key),c.State.Jobs.destination(c.public,key).is_empty())
	if layout.get_child_count()==0: text(c.panel_body,"暂无此类任务。",18,MUTED)

func task_card(key: String,title: String,hint: String,icon: String,done: bool,unavailable: bool):
	if task_filter=="进行中" and (done or unavailable) or task_filter=="已完成" and not done: return
	var body=card(task_parent if is_instance_valid(task_parent) else c.panel_body)
	var top=row(body); UI.image(top,icon,34); text(top,title,21)
	text(body,"已完成" if done else "正在追踪" if c.handbook.tracked_job==key else "等待条件" if unavailable else "进行中",14,ACCENT if done else MUTED)
	text(body,hint,17)
	var job=c.State.Civic.JOBS.get(key.trim_prefix("civic:"),{}) if key.begins_with("civic:") else c.State.Jobs.JOBS.get(key,{})
	if not job.is_empty(): text(body,"¥%d  ·  %s ×1"%[job.reward,Catalog.title(job.item)],16,ACCENT)
	elif key=="spiderbot": text(body,"¥160  ·  维修材料 ×1",16,ACCENT)
	var b=action(body,"已完成" if done else "暂不可追踪" if unavailable else "在地图中追踪",func(): c.handbook.tracked_place=""; c.handbook.tracked_event=""; c.handbook.map_route_mode="task"; c.handbook.tracked_job=key; phone.open("map",false),"save" if done else "track")
	b.disabled=done or unavailable

func upgrades():
	var mint=c.handbook.page=="juxin"
	var tone=Glass.GREEN if mint else Glass.APRICOT
	var title=row(c.panel_body)
	var group=text(title,"全队共享 · 每项 3 级",16,MUTED)
	group.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if mint: text(title,c.social.formatted(),18,tone).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for key in c.Progression.NAMES:
		var tier=c.Progression.level(c.public,key)
		var body=card(c.panel_body)
		body.add_theme_constant_override("separation",6)
		var heading_row=row(body)
		var label=text(heading_row,c.Progression.NAMES[key],21)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var price=c.Progression.PRICES[tier] if tier<3 else 0
		var buy=action(heading_row,"已满级" if tier==3 else "训练 · ¥%d"%price,c.request.bind("upgrade",key+":"+str(tier)))
		buy.name="Upgrade_"+key
		buy.theme_type_variation=&"PhoneMint" if mint else &"PhoneOrder"
		buy.size_flags_horizontal=Control.SIZE_SHRINK_END
		buy.custom_minimum_size=Vector2(138,43)
		buy.disabled=tier==3 or c.social.cents()<price*100 or c.paused or c.failure or not c.active
		var progress=row(body)
		progress.add_theme_constant_override("separation",6)
		for i in 3:
			var mark=Panel.new()
			mark.custom_minimum_size.y=6
			mark.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
			mark.add_theme_stylebox_override("panel",Glass.plate(tone if i<tier else Color("384753"),3))
			progress.add_child(mark)
		text(body,"%d 级 · "%tier+c.Progression.describe(c.public,key),16)
		if tier<3:
			var preview={"upgrades":{key:tier+1}}
			text(body,"下一级 · "+c.Progression.describe(preview,key),16,tone)
			if c.social.cents()<price*100:
				text(body,"还差 "+preload("res://scripts/campaign/phone_accounts.gd").money(price*100-c.social.cents()),15,MUTED)

func wallet():
	var balance=card(c.panel_body,"槐荫钱包","我的零钱")
	text(balance,"¥ %s.00"%c.social.money(),48,ACCENT)
	var shortcuts=row(balance); action(shortcuts,"商店",phone.open.bind("shop"),"shop"); action(shortcuts,"能力训练",phone.open.bind("upgrades"),"upgrades")
	var ledger=c.public.get("wallet_log",[]).duplicate(); ledger.reverse()
	var income=0; var expense=0
	for item in ledger:
		if item.delta>0: income+=int(item.delta)
		else: expense-=int(item.delta)
	text(balance,"已记录收入 +¥%s     已记录支出 −¥%s"%[income,expense],16,MUTED)
	tabs(c.panel_body,["全部","收入","支出"],wallet_filter,func(value): wallet_filter=value; phone.open("wallet",false))
	var shown=0
	for item in ledger:
		if wallet_filter=="收入" and item.delta<=0 or wallet_filter=="支出" and item.delta>=0: continue
		shown+=1; var body=card(c.panel_body); var top=row(body)
		text(top,str(item.title),19); var amount=text(top,("+" if item.delta>0 else "−")+"¥%s"%absi(int(item.delta)),22,ACCENT if item.delta>0 else INK); amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		text(body,"第 %s 天 · 已入账    交易后余额 ¥%s"%[item.day,item.balance],14,MUTED)
	if shown==0: text(c.panel_body,"暂无此类账单。",18,MUTED)

func shop():
	var online=phone.online()
	if not online and store_section!="玩家升级": store_section="蜂窝时长"
	var sections=tabs(c.panel_body,["商城","玩家升级","宠物寄养","蜂窝时长"],store_section,func(value): store_section=value; phone.open("shop",false); c.panel_body.get_parent().set_deferred("scroll_vertical",0),["商城","宠物寄养"] if not online else [])
	sections.name="StoreSections"
	if store_section=="蜂窝时长":
		if c.five_day.enabled() and preload("res://scripts/campaign/watch_round.gd").available(c.public,"board"):
			preload("res://scripts/campaign/watch_desk.gd").new().setup(self)
		cellular_store(); return
	if store_section=="玩家升级": upgrades(); return
	if not online: offline(); return
	if store_section=="宠物寄养": pets(); return
	if c.five_day.enabled():
		c.five_day.phone.render(self,"shop")
		return
	heading("槐荫到家", "团队共用购物车 · 每单运费 ¥2 · 次日到驿站    钱包 ¥%s"%c.social.money())
	if not online: text(c.panel_body,"当前配送已停止，可以查看商品与历史订单。",17,Color("f3bf85"))
	tabs(c.panel_body,["全部","食品饮水","工具补给","团队购物车","我的订单"],shop_filter,func(value): shop_filter=value; phone.open("shop",false))
	if shop_filter=="团队购物车":
		shop_search=null
		var cart=c.public.get("team_cart",{}); var subtotal=0
		for key in cart:
			var quantity=int(cart[key]); subtotal+=int(Catalog.DEFINITIONS[key].price)*quantity
			var item=card(c.panel_body,Catalog.title(key),"数量 ×%s · ¥%s"%[quantity,int(Catalog.DEFINITIONS[key].price)*quantity])
			action(item,"移除一件",func(): c.request("cart_remove",key))
		if cart.is_empty(): text(c.panel_body,"购物车为空。全队添加的商品都会显示在这里。")
		else:
			text(c.panel_body,"商品 ¥%s + 运费 ¥%s = 合计 ¥%s · 第 %s 天到达驿站"%[subtotal,c.Delivery.SHIPPING,subtotal+c.Delivery.SHIPPING,int(c.public.day)+1])
			var version=str(c.public.get("cart_revision",0))
			var button=action(c.panel_body,"确认团队订单并付款",func(): c.request("cart_checkout",version))
			button.disabled=not online or c.social.money()<subtotal+c.Delivery.SHIPPING or c.paused or c.failure
		return
	if shop_filter=="我的订单":
		var orders=c.public.get("phone_orders",[]).duplicate(); orders.reverse()
		if orders.is_empty(): text(c.panel_body,"还没有订单。",18,MUTED)
		for order in orders:
			var body=card(c.panel_body,Catalog.title(order.item),c.Delivery.status(order)); text(body,"实付 ¥%s   数量 ×1   第 %s 天"%[int(order.price)+int(order.get("shipping",0)),order.get("day",1)])
		return
	shop_search=LineEdit.new(); shop_search.placeholder_text="搜索商品"; shop_search.text=shop_query; Glass.search(shop_search); c.panel_body.add_child(shop_search)
	products=grid(c.panel_body,320); product_cards.clear()
	for key in Catalog.DEFINITIONS:
		var info=Catalog.DEFINITIONS[key]
		if not info.has("price") or info.has("vendor"): continue
		var food=key in Catalog.Food.DEFINITIONS
		if shop_filter=="食品饮水" and not food or shop_filter=="工具补给" and food: continue
		var body=card(products); product_cards[key]=body.get_parent()
		var icon=TextureRect.new(); icon.texture=Catalog.ui_icon(key); icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.custom_minimum_size=Vector2(0,78); icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; body.add_child(icon)
		text(body,info.name,21); text(body,"¥%s"%info.price,26,ACCENT)
		var benefit=Catalog.Food.benefit(key); text(body,benefit if not benefit.is_empty() else "日常探索与应急补给",15,MUTED)
		if key=="powerbank": text(body,"停电可用 · 每个可充满手机两次\n拿到手中后按 E 连接手机。\n约 50 秒充满，可边走边充。",14,MUTED)
		var count=int(c.public.supplies.get(key,0)); text(body,"背包 %s / 12 · 团队购物车 %s"%[count,c.public.get("team_cart",{}).get(key,0)],14,MUTED)
		var owned=key=="spiderbot" and c.public.get("spiderbot",{}).get("owned",false)
		var reason="配送暂停" if not online else "已拥有" if owned else "库存已满" if count>=12 else "余额不足" if c.social.money()<info.price else "加入团队购物车 · ¥%s"%info.price
		var b=action(body,reason,func(): c.request("phone_buy",key),"shop"); b.disabled=not online or owned or count>=12 or c.social.money()<info.price or c.paused or c.failure
	shop_search.text_changed.connect(func(value): shop_query=value; filter_products())
	filter_products()

func filter_products():
	for key in product_cards: product_cards[key].visible=shop_query.is_empty() or Catalog.title(key).contains(shop_query)

func pet_map_button(parent: Control,caption: String,pet_id: String,width: int):
	var button=action(parent,caption,locate_pet.bind(pet_id),"map")
	button.size_flags_horizontal=Control.SIZE_SHRINK_END
	button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.x=width

func pets():
	var rules=preload("res://scripts/campaign/companion_rules.gd")
	var open=c.active and rules.on_duty(c.public) and is_instance_valid(c.targets.get("pet_keeper"))
	var family=c.public.get("companions",{})
	var mine=rules.mine(c.public,c.game.multiplayer.get_unique_id())
	var header=row(c.panel_body)
	var title=VBoxContainer.new(); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; header.add_child(title)
	text(title,"毛孩子",26)
	text(title,"中心花园 · 每人可接回一只" if open else "暂停寄养 · 仅前两天办理",16,MUTED)
	if open: pet_map_button(header,"导航到寄养屋","",168)
	# The catalogue is per buyer. A teammate's dog is a separate map
	# destination, never a sold-out listing for the same breed.
	if mine.is_empty() and (open or family.is_empty()):
		for kind in rules.KINDS:
			var line=row(card(c.panel_body))
			line.add_child(Avatar.pet_icon(kind))
			var details=VBoxContainer.new(); details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			details.size_flags_vertical=Control.SIZE_SHRINK_CENTER; line.add_child(details)
			text(details,rules.NAMES[kind],22)
			text(details,rules.KENNEL_NOTES[kind],16,MUTED)
			if open:
				var price=text(line,"¥%s"%rules.PRICES[kind],22,ACCENT)
				price.autowrap_mode=TextServer.AUTOWRAP_OFF; price.size_flags_horizontal=Control.SIZE_SHRINK_END
				price.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var ids=family.keys()
	if not mine.is_empty(): ids.erase(mine); ids.push_front(mine)
	for pet_id in ids:
		var pet=family[pet_id]
		var line=row(card(c.panel_body))
		line.add_child(Avatar.pet_icon(rules.species(pet_id)))
		var details=VBoxContainer.new(); details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		details.size_flags_vertical=Control.SIZE_SHRINK_CENTER; line.add_child(details)
		var name_row=row(details)
		var nickname=text(name_row,rules.nickname(pet_id),22)
		nickname.autowrap_mode=TextServer.AUTOWRAP_OFF; nickname.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		var state="我的宠物" if pet_id==mine else "队友的宠物" if pet.has("owner_peer") else "共同照护"
		text(name_row,state,16,ACCENT if pet_id==mine else MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		text(details,rules.care_status(pet,c.public.day),16)
		text(details,phone.pet_location(pet.position),16,MUTED)
		pet_map_button(line,"找它",pet_id,100)
	text(c.panel_body,rules.CARE_KEYS+"（跟随、等待、喂食）",17)

func locate_pet(pet_id: String):
	if pet_id.is_empty() and c.Layout.active(c):
		track_place("pet_keeper",true); return
	if not pet_id.is_empty():
		if not c.public.get("companions",{}).has(pet_id): return
		var at=c.public.companions[pet_id].position
		if c.Layout.active(c): c.handbook.map_focus_request=Vector3(at[0],at[1],at[2])
		else: c.handbook.map_center=Vector2(at[0],at[2]); c.handbook.map_zoom=3
	elif c.targets.has("pet_keeper") and is_instance_valid(c.map):
		var at=c.map.to_local(c.targets.pet_keeper.global_position); c.handbook.map_center=Vector2(at.x,at.z); c.handbook.map_zoom=3
	phone.open("map")
	c.handbook.map_focus_request=Vector3.INF

func contacts() -> Array:
	var result=[{"key":"team","name":"队伍群聊","note":"%s 人在线"%c.game.players.size()}]
	var letters=c.public.get("five_day",{}).get("messages",[])
	const Notices=preload("res://scripts/campaign/phone_notifications.gd")
	var leads=Notices.sms_previews(letters)
	if c.five_day.enabled() and c.public.five_day.event=="D1-01":
		result.append({"key":c.five_day.phone_intro.CONTACT,"name":"周师傅 · 通讯录","note":"103 · 网络维修"})
		leads.erase(c.five_day.phone_intro.CONTACT.trim_prefix("npc:"))
	for name in leads:
		var last=leads[name]
		var time_label="第 %d 天  %s"%[int(last.get("day",1)),last.get("time","")]
		result.append({"key":"npc:"+name,"name":name,"note":time_label,"preview":time_label+"　"+Notices.sms_glance(str(last.text))})
	result.append({"key":"delivery","name":"槐荫配送","note":"订单与送达回执"})
	for peer in c.game.players:
		if peer==c.game.multiplayer.get_unique_id(): continue
		result.append({"key":"peer:"+str(peer),"name":str(c.game.roster.get(peer,{}).get("name",c.game.players[peer].name_tag)),"note":"在线 · 玩家"})
	for message in c.services.messages:
		if int(message.to)==0: continue
		var peer=int(message.to) if int(message.from)==c.game.multiplayer.get_unique_id() else int(message.from)
		var key="peer:"+str(peer)
		if not result.any(func(item): return item.key==key): result.append({"key":key,"name":str(message.name) if int(message.from)==peer else "玩家 "+str(peer),"note":"离线"})
	if not letters.is_empty(): result.append({"key":"notice","name":"全部短信","note":"按收到的先后翻看"})
	for friend in c.social.own.get("friends",[]):
		var peer=int(friend.get("peer",0))
		var key="peer:"+str(peer) if peer>0 else "friend:"+str(friend.token)
		var note="已添加 · 在线" if friend.get("online",false) else "已添加 · 手机离线" if peer>0 else "已添加 · 离线"
		var existing=result.filter(func(person): return person.key==key)
		if existing.is_empty(): result.append({"key":key,"name":str(friend.name),"note":note})
		else: existing[0].name=str(friend.name); existing[0].note=note
	return result

func cellular_store():
	var traffic=preload("res://scripts/campaign/phone_traffic.gd")
	traffic.new().mount(self)
	if c.five_day.enabled() and c.five_day.phone_intro.current(c.public)=="repair_sms" and phone.cellular_online():
		var next=action(c.panel_body,"联系周师傅报修",c.five_day.phone_intro.navigate.bind(phone,"repair_sms"))
		next.name="OpenRepairChat"
		next.theme_type_variation="PhonePrimary"
	for minutes in c.social.PACKS:
		traffic.Offer.new().show_pack(self,minutes,c.social.PACKS[minutes])
	text(c.panel_body,"暂停、断网或连上可用 Wi-Fi 时不扣时。",15,MUTED)

func records():
	var sections=["线索对照","对话与通话"]
	if c.five_day.enabled(): sections.append("回拨与资料")
	elif c.active and c.public.stage in c.SafeGuide.STAGES: sections.append("回接待单")
	var rolls=line_page.Tape.available(c.public) if c.public.has("five_day") else []
	if not rolls.is_empty(): sections.append(line_page.TAB)
	if records_tab not in sections: records_tab=sections[0]
	var header=c.panel_body.get_node("PhoneAppHeader")
	var nav=HBoxContainer.new()
	header.add_child(nav)
	header.move_child(nav,phone.wide_clock.get_index())
	nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nav.add_theme_constant_override("separation",8)
	for title in sections:
		var b=action(nav,title,func():
			if title=="回接待单":
				phone.open("tasks",false)
				return
			records_tab=title; line_page.confirm=""; record_state.erase("zoom")
			phone.open("records",false))
		if title=="回接待单": b.name="BackToPass"
		b.custom_minimum_size.x=128
		b.autowrap_mode=TextServer.AUTOWRAP_OFF
		var normal=StyleBoxFlat.new(); normal.bg_color=Color.TRANSPARENT
		if records_tab==title:
			normal.border_width_bottom=3; normal.border_color=ACCENT
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_color_override("font_color",ACCENT if records_tab==title else MUTED)
	if records_tab==line_page.TAB: line_page.render(self,rolls); return
	if records_tab=="回拨与资料":
		c.five_day.phone.render(self,"records")
		return
	var desk=preload("res://scripts/campaign/record_desk.gd").new()
	c.panel_body.add_child(desk); desk.setup(self,records_tab=="对话与通话")

func family():
	var devices=preload("res://scripts/campaign/home_link.gd").new()
	c.panel_body.add_child(devices)
	devices.setup(phone)

func offline():
	var body=card(c.panel_body)
	var symbol=TextureRect.new()
	symbol.texture=Glass.glyph("signal")
	symbol.modulate=Glass.MUTED; symbol.custom_minimum_size.y=62
	symbol.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.add_child(symbol)
	text(body,"无法连接网络",22).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	text(body,"连接已修好的 Wi-Fi，或使用蜂窝数据。",16,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions=row(body)
	action(actions,"网络设置",func(): phone.settings.navigate("network"),"settings").theme_type_variation=&"PhonePrimary"
	action(actions,"蜂窝时长",func(): store_section="蜂窝时长"; phone.open("shop"))

func contacts_revision() -> int:
	var appearances=[]
	for p in c.game.players.values(): appearances.append([p.peer_id,p.avatar.appearance,p.home_outfit])
	var f=c.public.get("five_day",{})
	return hash([c.services.revision,c.services.unread,c.game.roster,appearances,c.social.own.get("friends",[]),f.get("event",""),f.get("messages",[]),delivery_version(),drafts])

func delivery_version() -> int:
	var f=c.public.get("five_day",{})
	var orders=f.get("delivery",{}).get("orders",[])
	return hash([c.public.get("day",1),f.get("order",{}),f.get("local_order",{}),orders,c.public.get("phone_orders",[])])

func delivery_changed() -> bool:
	return contact=="delivery" and delivery_version()!=delivery_signature

func delivery_preview() -> String:
	var f=c.public.five_day
	var orders=f.get("delivery",{}).get("orders",[])
	if not orders.is_empty():
		var last=orders.back()
		return Market.Slip.status_text(last)+" · "+str(last.number)
	for item in ["local_order","order"]:
		if f.has(item):
			return ("社区预约" if item=="local_order" else "首单")+" · "+Market.story_status(f[item],int(c.public.day))
	return "订单与送达回执"

func delivery_messages():
	delivery_signature=delivery_version()
	if not c.five_day.enabled():
		for order in c.public.get("phone_orders",[]): bubble("槐荫配送",Catalog.title(order.item)+" ×1\n"+c.Delivery.status(order)+" · 实付 ¥%s"%order.price)
		return
	var f=c.public.five_day
	for item in ["order","local_order"]:
		if not f.has(item): continue
		var record=f[item]
		var title="首单" if item=="order" else "社区预约"
		var articles="家用摄像头 ×2" if item=="order" else str(record.get("description","社区应急设备"))
		if record.get("glass",false): articles+="、侧窗玻璃"
		var column=bubble(title+"  "+str(record.get("number","")),articles+"\n"+Market.story_status(record,int(c.public.day)),"",false,0,item)
		var goods=["camera"] if item=="order" or articles.begins_with("联防机位") else ["spiderbot","camera","fixed_alarm"]
		if record.get("glass",false): goods.append("replacement_glass")
		link_order(column,item,"查看预约" if item=="local_order" else "查看首单",goods)
	for order in f.get("delivery",{}).get("orders",[]):
		var titles=[]
		for key in order.goods: titles.append(Catalog.title(key)+" ×"+str(order.goods[key]))
		var column=bubble(str(order.number),"、".join(titles)+"\n"+Market.Slip.status_text(order)+"\n实付 ¥%d（含运费）"%int(order.paid),"",false,0,str(order.number))
		link_order(column,str(int(order.id)),"查看物流",order.goods.keys())

func link_order(column: Control,target: String,caption: String,goods: Array):
	if c.public.five_day.event=="D1-04" or not phone.online(): return
	# The merchandise strip is a separate hit target from the selectable
	# text above it. A long press on the receipt never follows the link.
	column.add_theme_constant_override("separation",0)
	var link=action(column,"",visit_orders.bind(target))
	link.name="ParcelLink_"+target; link.accessibility_name=caption
	link.custom_minimum_size=Vector2(316,54)
	link.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	for pair in [["normal","202d38"],["hover","32424e"],["pressed","17222a"]]:
		var paint=Glass.plate(Color(pair[1]),14).duplicate()
		paint.corner_radius_top_left=0; paint.corner_radius_top_right=0
		link.add_theme_stylebox_override(pair[0],paint)
	var strip=row(link)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.offset_left=12; strip.offset_right=-12
	strip.add_theme_constant_override("separation",7)
	for item in goods.slice(0,3):
		var thumbnail=TextureRect.new()
		thumbnail.texture=Catalog.ui_icon(item)
		thumbnail.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.custom_minimum_size.x=39
		strip.add_child(thumbnail)
	var title=text(strip,caption,16,Glass.APRICOT)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var chevron=TextureRect.new()
	chevron.texture=Glass.glyph("next"); chevron.modulate=Glass.APRICOT
	chevron.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.custom_minimum_size.x=18
	strip.add_child(chevron)
	for child in link.find_children("*","Control",true,false): child.mouse_filter=Control.MOUSE_FILTER_IGNORE

func visit_orders(target: String=""):
	store_section="商城"; market_orders=c.public.five_day.has("order")
	market_target=target
	phone.juxin.visit_app("shop")
	# A gate (battery, SIM, first callback) may replace the destination.
	# Never redirect a later, unrelated shop launch to this conversation.
	market_orders=false; market_target=""

func messages():
	var selected={}
	for person in contacts():
		if person.key==contact: selected=person; break
	if selected.is_empty():
		contact=""
		phone.juxin.show_directory()
		return
	var right=phone.juxin.conversation_workspace()
	chat_scroll=ScrollContainer.new()
	chat_scroll.name="JuxinMessageScroll"
	chat_scroll.custom_minimum_size.y=80
	chat_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	chat_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	chat_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(chat_scroll)
	var drag=phone.juxin.Drag.new(); chat_scroll.add_child(drag); drag.setup(chat_scroll)
	chat_body=VBoxContainer.new()
	chat_body.name="JuxinMessages"
	chat_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	chat_body.add_theme_constant_override("separation",15)
	chat_scroll.add_child(chat_body)
	jump=action(right,"回到最新消息",func(): scroll_chat(chat_scroll),"down")
	jump.name="JuxinLatest"; jump.theme_type_variation=&"PhoneMint"
	jump.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	jump.hide()
	chat_scroll.get_v_scroll_bar().value_changed.connect(func(_n):
		if is_instance_valid(jump) and at_tail(): jump.hide())
	refresh_chat()
	if c.five_day.enabled(): c.five_day.phone_intro.compose(self,right)
	if contact=="team" or contact.begins_with("peer:"):
		composer=preload("res://scripts/campaign/juxin_composer.gd").new()
		composer.mount(self,right)
		entry=composer.entry
	elif contact=="delivery":
		if c.five_day.enabled():
			var order=action(right,"查看订单" if c.public.five_day.has("order") else "打开商城",visit_orders,"orders")
			order.name="JuxinOrders"; order.theme_type_variation=&"PhoneMint"
		else:
			action(right,"小方，请把驿站物资送到我家门口",func(): c.request("delivery_send"),"talk")
			text(right,"物资到门口后，在房门处按 V 签收。",14,MUTED)

func sync_composer():
	if is_instance_valid(entry) and is_instance_valid(composer): composer.sync()

func send_message(value: String,emoji: String="",from_draft: bool=false):
	if value.strip_edges().is_empty() and emoji.is_empty(): return
	var reply=str(quotes.get(contact,"")) if from_draft else ""
	if (reply+value).length()>160: return
	error_contact=contact
	var nonce=c.services.send(0 if contact=="team" else int(contact.trim_prefix("peer:")),reply+value,emoji)
	if from_draft: pending_drafts[contact]={"nonce":nonce,"text":value,"quote":reply}

func acknowledge(thread: String,nonce: int):
	var ack=pending_drafts.get(thread,{})
	if ack.get("nonce",-1)!=nonce: return
	pending_drafts.erase(thread)
	if ack.get("edited",false): return
	if drafts.get(thread,"")!=ack.text or quotes.get(thread,"")!=ack.get("quote",""): return
	drafts.erase(thread); quotes.erase(thread)
	if thread==contact and is_instance_valid(entry) and entry.text==ack.text:
		entry.clear()
		sync_composer()

func chat_avatar(parent: Control,key: String,who: String,extent: int,callback: Callable) -> Button:
	var b=Button.new()
	b.name="JuxinAvatar"
	b.flat=true; b.theme_type_variation=&"PhoneQuiet"
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size=Vector2(extent,extent)
	b.accessibility_name="查看"+who+"的资料"
	parent.add_child(b)
	var face=Avatar.add(b,c,key,who,extent)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for node in face.find_children("*","Control",true,false): node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(callback)
	return b

func face_action(key: String,who: String):
	if key in ["delivery","team","notice"]: phone.juxin.push("info",contact)
	elif phone.juxin.lookup_person(key).is_empty(): phone.juxin.portrait(key,who)
	else: phone.juxin.open_person(key)

func bubble(speaker: String,body: String,emoji: String="",own: bool=false,peer: int=0,serial: String="",source: String=""):
	var line=row(chat_body)
	line.name="JuxinMessageRow"; line.add_theme_constant_override("separation",10)
	if own: peer=c.game.multiplayer.get_unique_id()
	var who=speaker.get_slice(" · ",0)
	var key="peer:"+str(peer) if peer>0 else source if not source.is_empty() else contact
	if not own: chat_avatar(line,key,who,40,face_action.bind(key,who))
	var column=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",5)
	line.add_child(column)
	var full=contact in ["team","notice","delivery"] or not speaker.contains(" · ")
	var stamp=text(column,speaker if full else speaker.get_slice(" · ",speaker.get_slice_count(" · ")-1),14,MUTED)
	stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if own else HORIZONTAL_ALIGNMENT_LEFT
	var frame=PanelContainer.new()
	frame.name="JuxinMessageBubble"
	frame.size_flags_horizontal=Control.SIZE_SHRINK_END if own else Control.SIZE_SHRINK_BEGIN
	column.add_child(frame)
	var paint=Glass.plate(Color("89e3bf") if own else Color("263540"),16,12).duplicate()
	paint.content_margin_bottom=10; paint.content_margin_top=10
	if own: paint.corner_radius_top_right=4
	else: paint.corner_radius_top_left=4
	if contact=="delivery" and not serial.is_empty() and c.public.five_day.event!="D1-04" and phone.online():
		frame.custom_minimum_size.x=316
		paint.corner_radius_bottom_left=0; paint.corner_radius_bottom_right=0
		stamp.custom_minimum_size.y=26
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var pad=PanelContainer.new()
	pad.add_theme_stylebox_override("panel",paint); frame.add_child(pad)
	var node=VBoxContainer.new()
	node.add_theme_constant_override("separation",6)
	pad.add_child(node)
	if not body.is_empty():
		var message=text(node,body,18,Color("0e302b") if own else INK)
		var font=message.get_theme_font("font")
		var width=0.
		for part in body.split("\n"):
			width=maxf(width,font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)
		message.custom_minimum_size.x=clampf(ceilf(width)+2,20,292)
	if c.services.EMOJI.has(emoji):
		var icon=TextureRect.new()
		icon.texture=load("res://assets/ui/phone_emoji/"+emoji+".svg")
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(48,48)
		icon.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		node.add_child(icon)
	if own: chat_avatar(line,key,who,40,face_action.bind(key,who))
	var words=body
	if c.services.EMOJI.has(emoji): words+="["+str(c.services.EMOJI[emoji][0])+"]"
	# Network nonces distinguish repeated identical messages. Story bubbles
	# without a serial get their own occurrence number in this thread.
	var base=JSON.stringify([contact,key,serial,"" if contact=="delivery" and not serial.is_empty() else words])
	var id=base
	var occurrence=1
	while chat_targets.has(id):
		occurrence+=1; id=base+":"+str(occurrence)
	var record={"id":id,"person":key,"thread":contact,"speaker":speaker,"text":words}
	phone.juxin.history.append(record)
	chat_targets[id]=frame
	var press=MessagePress.new()
	frame.add_child(press)
	press.setup(record,phone.juxin.message_menu.bind(record))
	return column

func incoming_sms(item: Dictionary):
	var stamp=str(item.time)
	if contact=="notice" or int(item.get("day",1))!=int(c.public.get("day",1)):
		stamp="第 %d 天  %s"%[int(item.get("day",1)),stamp]
	var column=bubble(str(item.from).get_slice(" · ",0)+" · "+stamp,str(item.text),"",false,0,c.services.notifications.sms_key(item),"npc:"+str(item.from))
	if item.get("message_id","")==Prints.KEY: Prints.new().attach(column,c)
	if item.get("message_id","")==VisitRecording.KEY and VisitRecording.available(c.public.five_day):
		VisitRecording.new().attach(column,c.public.five_day)
	return column

func at_tail() -> bool:
	if not is_instance_valid(chat_scroll): return true
	var bar=chat_scroll.get_v_scroll_bar()
	return chat_scroll.scroll_vertical>=bar.max_value-bar.page-16

func refresh_chat():
	if not is_instance_valid(chat_body): return
	var at_bottom=at_tail()
	chat_targets.clear(); phone.juxin.history=[]
	var count=chat_body.get_child_count()
	for child in chat_body.get_children(): chat_body.remove_child(child); child.queue_free()
	if contact=="notice":
		var messages=c.public.get("five_day",{}).get("messages",[])
		for item in messages: incoming_sms(item)
	elif contact=="delivery":
		delivery_messages()
	elif contact.begins_with("npc:"):
		var repair=c.five_day.enabled() and contact==c.five_day.phone_intro.CONTACT
		if repair: c.five_day.phone_intro.thread(self)
		var messages=c.public.get("five_day",{}).get("messages",[]).filter(func(item): return str(item.from)==contact.trim_prefix("npc:"))
		var tail
		for item in messages:
			if repair and item.get("message_id","")=="D1-01/repair_reply": c.five_day.phone_intro.reply(self,item)
			else:
				tail=incoming_sms(item)
				var carbon=preload("res://scripts/campaign/carbon_message.gd")
				if carbon.matches(c.public,item): carbon.new().attach(tail,c.public)
		c.services.notifications.mark_npc_sms_read(messages)
		if c.five_day.enabled() and c.public.five_day.event=="D1-02" and contact=="npc:"+Echo.AUNT:
			var times=Echo.stamps(c.public.five_day)
			if not times.is_empty(): Echo.new().attach(tail,c,times)
			if not c.public.five_day.done.has("sms"):
				c.request.call_deferred("five_sms_read","D1-02/sms","phone")
	else:
		if contact=="team" or contact.begins_with("peer:"):
			c.services.notifications.mark_thread_read(contact)
		var self_id=c.game.multiplayer.get_unique_id()
		var peer=int(contact.trim_prefix("peer:")) if contact.begins_with("peer:") else 0
		for item in c.services.messages:
			if contact=="team" and int(item.to)!=0: continue
			if contact!="team" and not (int(item.to)!=0 and peer in [int(item.from),int(item.to)]): continue
			var own=int(item.from)==self_id
			bubble(("你" if own else str(item.name))+" · "+str(item.time),str(item.body),str(item.emoji),own,int(item.from),str(item.get("nonce","")))
		phone.juxin.Finance.packets(self,chat_body,false)
	if chat_body.get_child_count()==0:
		var caption="还没有消息，打个招呼吧。"
		if contact=="delivery": caption="下单后，配送进度会显示在这里。"
		elif contact=="team": caption="发送的消息仅在线队友可见。"
		elif contact.begins_with("friend:"): caption="对方离线，再次相遇时可以聊天。"
		var hint=text(chat_body,caption,16,MUTED)
		hint.custom_minimum_size.y=78
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	chat_revision=c.services.revision
	if at_bottom: scroll_chat.call_deferred(chat_scroll)
	elif chat_body.get_child_count()>count: jump.show()

func scroll_chat(scroll: ScrollContainer):
	await c.get_tree().process_frame
	if not is_instance_valid(scroll) or scroll!=chat_scroll: return
	if is_instance_valid(jump): jump.hide()
	if phone.juxin.restore_thread>=0:
		scroll.scroll_vertical=phone.juxin.restore_thread
		phone.juxin.restore_thread=-1
		if not at_tail(): jump.show()
		return
	if not phone.juxin.reveal_id.is_empty():
		var id=phone.juxin.reveal_id
		phone.juxin.reveal_id=""
		if chat_targets.has(id):
			var hit=chat_targets[id]
			scroll.ensure_control_visible(hit)
			var pulse=hit.create_tween().set_ignore_time_scale(true)
			pulse.tween_property(hit,"modulate",Color.WHITE,.85).from(Color("ffce87"))
			if not at_tail(): jump.show()
			return
		phone.juxin.notice("原消息已不在记录中")
	if not phone.juxin.reveal.is_empty():
		var target=phone.juxin.reveal
		phone.juxin.reveal=""
		var labels=chat_body.find_children("*","Label",true,false)
		labels.reverse()
		for label in labels:
			if label.text!=target: continue
			scroll.ensure_control_visible(label)
			label.add_theme_font_override("font",Glass.emphasis())
			if not at_tail(): jump.show()
			return
	scroll.scroll_vertical=int(scroll.get_v_scroll_bar().max_value)

class MessagePress extends Button:
	var timer: Timer
	var opened=false

	func setup(item: Dictionary,menu: Callable):
		name="MessageActionsKey"; theme_type_variation=&"PhoneQuiet"
		accessibility_name=item.speaker+"，"+item.text
		accessibility_description="点击或长按打开消息操作"
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var blank=StyleBoxEmpty.new()
		add_theme_stylebox_override("normal",blank)
		add_theme_stylebox_override("hover",Glass.plate(Color("ffffff0a"),14))
		add_theme_stylebox_override("pressed",Glass.plate(Color("06152442"),14))
		button_mask=MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT
		button_down.connect(func():
			opened=false
			if not timer:
				timer=Timer.new(); timer.one_shot=true; timer.ignore_time_scale=true; add_child(timer)
				timer.timeout.connect(func():
					if is_visible_in_tree() and get_draw_mode()==BaseButton.DRAW_PRESSED:
						opened=true
						menu.call())
			timer.start(.46))
		button_up.connect(func():
			if timer: timer.stop())
		pressed.connect(func():
			if not opened: menu.call())
