extends "res://scripts/campaign/arc_stationery.gd"
## A signed quotation has exactly one submit button. Browsing, reserving
## a colour on the shop floor and paging a contract never spend money.
const Sales=preload("res://scripts/campaign/arc_sales.gd")
const Round=Catalog.Round
var c
var hall
var channel=""
var page="browse"
var sku="elva"
var terms=12
var floors=[]
var lineup=[]
var collections=[]
var unit=""
var verb=""
var quote=""
var amount=0
var bay=0
var warning=""
var pending=false
var sent_at=0
var wallet_stamp=0
var page_no=0
var last_service=false
var clock=0.

func counter(chapter,showroom,exhibit: String):
	c=chapter; hall=showroom
	channel="desk" if exhibit.is_empty() else "exhibit"
	sku=hall.selected if exhibit.is_empty() else exhibit
	terms=hall.plan
	c.actions.finish()
	c.services.notifications.clear_toast()
	c.handbook.phone.reset_layout()
	c.clear_panel()
	c.modal_key=Catalog.COUNTER
	c.game.sound.ui("open")
	c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	c.panel.size=DESKTOP+Vector2(52,40)
	c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
	var dim=ColorRect.new()
	dim.name="ShowroomShade"; dim.color=Color("06191b92")
	c.panel.get_parent().add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.panel.get_parent().move_child(dim,c.panel.get_index())
	tree_exiting.connect(dim.queue_free)
	visibility_changed.connect(func(): dim.visible=is_visible_in_tree())
	c.panel.show()
	c.game.ui_block=true
	c.game.pointer.suspend()
	mount()

func handset(chapter):
	c=chapter; mobile=true; channel="app"
	var desk=c.targets.get(Catalog.DESK)
	if is_instance_valid(desk):
		hall=desk.get_parent()
		sku=hall.selected; terms=hall.plan
	mount()

func mount():
	c.panel_body.add_child(self)
	setup_sheet()
	var inventory=hall.inventory if is_instance_valid(hall) else c.public.get("arc_stock",Catalog.installed())
	for i in Catalog.FLOORS.size():
		var stock=Catalog.stock(i,inventory)
		collections.append(stock)
		if stock.is_empty(): continue
		floors.append(i)
		lineup.append_array(stock)
	if not sku in lineup: sku=lineup[0]
	render()

func wallet() -> Dictionary:
	return c.social.account(c.game.multiplayer.get_unique_id()) if c.game.authority and c.active else c.social.own

func service() -> bool:
	return c.rides.ready() and (not mobile or c.phone_power.voice_online())

func _process(delta):
	if not is_visible_in_tree(): return
	clock-=delta
	if clock>0: return
	clock=.2
	if pending:
		if Time.get_ticks_msec()-sent_at>12000:
			pending=false
			page="garage" if mobile else "browse"
			warning="回执延迟，请先核对「我的车」。"
			render()
		return
	if service()==last_service and c.social.wallet_marker(wallet())==wallet_stamp: return
	if page=="review":
		page="browse" if verb=="buy" else "garage"
		warning="零钱或服务状态已变动，请重新核对。"
	render()

func show_page(next: String):
	if pending: return
	page=next; warning=""
	if page=="garage": page_no=0
	render()

func back() -> bool:
	if pending: return true
	if page=="browse": return false
	show_page("garage" if page in ["review","receipt"] and verb!="buy" else "browse")
	return true

func choose(item: String,mode: String="browse"):
	if pending: return
	sku=item
	show_page(mode)

func step_vehicle(by: int):
	choose(lineup[posmod(lineup.find(sku)+by,lineup.size())])

func set_plan(term: int):
	if pending: return
	terms=term; warning=""
	render()

func reserve():
	hall.selected=sku; hall.plan=terms
	c.close_panel()
	c.message("已选 "+Catalog.caption(sku)+"。到一楼顾问台，对准"+Catalog.ADVISOR+"按 E 签单。",6.)

func locate():
	var destination=Catalog.BAY+str(bay) if page=="receipt" and verb=="buy" and bay else Catalog.DESK
	c.handbook.phone.apps.track_place(destination)

func review(operation: String,key: String=""):
	if pending: return
	verb=operation; unit=key
	var step=terms
	var account=wallet()
	if verb=="buy":
		amount=Catalog.down(Catalog.cost(sku),terms)
	else:
		var order=account.get("auto_orders",{}).get(unit)
		if not order or Catalog.due(order)<=0: show_page("garage"); return
		sku=order.sku
		step=int(order.completed)
		amount=Catalog.due(order) if verb=="settle" else Catalog.instalment(int(order.total),int(order.terms),step)
	quote=Sales.quote(c,channel,verb,step,amount,account)
	show_page("review")

func submit():
	if pending or page!="review": return
	pending=true; sent_at=Time.get_ticks_msec()
	render()
	c.request(Catalog.ACTION,sku if verb=="buy" else unit,quote)

func receive(text: String,kind: String) -> bool:
	if not pending: return false
	pending=false
	if kind=="arc:error":
		c.game.sound.ui("error")
		page="browse" if verb=="buy" else "garage"
		warning=text
	else:
		unit=kind.get_slice(":",2); bay=int(kind.get_slice(":",3))
		if not wallet().get("auto_orders",{}).has(unit): return false
		c.game.sound.ui("open")
		page="receipt"; warning=""
		if verb=="buy" and is_instance_valid(hall):
			hall.selected=sku
			hall.plan=terms
	render()
	return true

func render():
	wallet_stamp=c.social.wallet_marker(wallet())
	last_service=service()
	blank()
	if mobile: pocket_header()
	else: folio_header()
	match page:
		"browse":
			if mobile: phone_vehicle()
			else: folio_vehicle()
		"list": directory()
		"review": confirmation()
		"garage": garage()
		"receipt": receipt()

func folio_header():
	plate(Rect2(0,0,1104,74),FOREST,22)
	plate(Rect2(0,37,1104,37),FOREST)
	mark(Vector2(28,20))
	caption(Rect2(104,14,194,46),"弧 光 汽 车",26,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(282,17,208,41),"A R C L I N E",18,GOLD)
	var at_desk=channel=="desk"
	var line="销售顾问   "+Catalog.ADVISOR+"    /    1F  购车服务" if at_desk else "展车鉴赏    /    "+Catalog.ADDRESS
	caption(Rect2(514,15,493,44),line,19,IVORY,HORIZONTAL_ALIGNMENT_RIGHT)
	press("ArcDismiss",Rect2(1035,15,44,44),"关闭",c.close_panel)

func pocket_header():
	if page=="review" or page=="receipt":
		mark_on_paper()
		caption(Rect2(198,5,204,43),"核对订单" if page=="review" else "交易回执",18,INK,HORIZONTAL_ALIGNMENT_RIGHT,true)
		return
	var owned=page=="garage"
	press("ArcBrowse",Rect2(9,7,88,41),"展厅",show_page.bind("browse"),true,not owned)
	press("ArcGarage",Rect2(102,7,100,41),"我的车",show_page.bind("garage"),true,owned)
	press("ArcLocate",Rect2(271,7,139,41),"到店导航",locate,is_instance_valid(c.targets.get(Catalog.DESK)))

func mark_on_paper():
	plate(Rect2(0,0,175,53),FOREST,16)
	plate(Rect2(0,25,175,28),FOREST)
	mark(Vector2(11,10))
	caption(Rect2(78,7,94,39),"弧光汽车",18,IVORY,HORIZONTAL_ALIGNMENT_LEFT,true)

func plans(x: float,y: float,width: float):
	var w=floorf((width-12.)/3.)
	for i in Catalog.TERMS.size():
		var term=Catalog.TERMS[i]
		var active=terms==term
		press("ArcTerm"+str(term),Rect2(x+i*(w+6),y,w,42 if mobile else 45),str(term)+"期" if term else "全款",set_plan.bind(term),true,active)

func description() -> String:
	if sku=="motorcycle": return "复古街车  ·  "+Catalog.trim(sku)
	var kind=Catalog.model(sku)
	var style=Catalog.Cars.MODELS[kind].line
	if style.ends_with("座"): return style+"  ·  "+Catalog.trim(sku)
	return "%s  ·  %d 座  ·  %s"%[style,Catalog.Cars.seat_count(kind),Catalog.trim(sku)]

func sale_issue() -> String:
	if channel=="exhibit": return ""
	if not c.rides.ready(): return "当前暂停交车"
	if not last_service: return "请关闭飞行模式"
	var shortfall=Catalog.down(Catalog.cost(sku),terms)-c.social.cents()
	return "零钱还差 "+Catalog.money(shortfall) if shortfall>0 else ""

func sale_action(box: Rect2,note: String):
	var blocked=sale_issue()
	var issue=warning if warning else blocked
	var hint="选好后，请到一楼找"+Catalog.ADVISOR+"签单。" if channel=="exhibit" else note
	var line=Rect2(18,431,385,26) if mobile else Rect2(712,509,369,34)
	caption(line,issue if issue else hint,16 if mobile else 17,ERROR if issue else SUB)
	if channel=="exhibit":
		press("ArcReserve",box,"选这辆",reserve)
	else:
		press("ArcReview",box,"核对购车单",review.bind("buy"),blocked.is_empty())

func browse_tabs(at: Vector2,width: float):
	var w=(width-7.*(floors.size()-1))/floors.size()
	for i in floors.size():
		var level=floors[i]
		var active=Catalog.level(sku)==level
		var title=KeyFace.CHOICE[level+3]
		press("ArcFloor"+str(level+1),Rect2(at+Vector2(i*(w+7.),0),Vector2(w,42)),title,choose.bind(collections[level][0],page),true,active)

func phone_vehicle():
	var total=Catalog.cost(sku)
	photograph(Rect2(0,55,420,176),sku)
	press("ArcList",Rect2(11,63,131,36),"全部车型",show_page.bind("list"))
	for side in [-1,1]:
		var next=side>0
		press("ArcNext" if next else "ArcPrev",Rect2(372 if next else 9,129,39,45),"下一款" if next else "上一款",step_vehicle.bind(side))
	caption(Rect2(17,233,287,42),Catalog.title(sku),25,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(286,238,117,35),Catalog.money(total),19,SUB,HORIZONTAL_ALIGNMENT_RIGHT,true)
	caption(Rect2(18,273,300,28),description(),16,SUB)
	caption(Rect2(322,273,81,28),"%d / %d"%[lineup.find(sku)+1,lineup.size()],16,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
	plans(17,312,386)
	caption(Rect2(18,362,161,43),"今日首付 10%" if terms else "今日全款",18,JADE,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(181,355,222,54),Catalog.money(Catalog.down(total,terms)),30,JADE,HORIZONTAL_ALIGNMENT_RIGHT,true)
	caption(Rect2(18,405,385,26),Catalog.schedule(total,terms) if terms else "一次支付，交车后无余款",16,SUB)
	var line="免息 · 手动还款" if terms else "全款购车"
	line+="      零钱 "+Catalog.money(c.social.cents())
	sale_action(Rect2(15,462,390,50),line)

func folio_vehicle():
	var total=Catalog.cost(sku)
	photograph(Rect2(26,98,630,283),sku)
	browse_tabs(Vector2(26,397),630)
	var stock=collections[Catalog.level(sku)]
	for i in stock.size():
		var item=stock[i]
		var frame=Rect2(26+i%3*213,455+floori(i/3.)*87,204,77)
		var current=sku==item
		var chip=press("ArcPick_"+item,frame,"",choose.bind(item),true,current)
		chip.accessibility_name=Catalog.caption(item)
		var art=Catalog.photo(item)
		if art: image(Rect2(frame.position+Vector2(4,3),Vector2(90,41)),art,not item in Catalog.FLOORS[0])
		caption(Rect2(frame.position+Vector2(96,0),Vector2(106,19)),Catalog.trim(item) if item in Catalog.FLOORS[0] else "首付",14,SUB,HORIZONTAL_ALIGNMENT_CENTER)
		caption(Rect2(frame.position+Vector2(96,17),Vector2(106,27)),Catalog.money(Catalog.down(Catalog.cost(item),12)),17,JADE,HORIZONTAL_ALIGNMENT_CENTER,true)
		caption(Rect2(frame.position+Vector2(0,42),Vector2(204,31)),Catalog.title(item),17,JADE if current else INK,HORIZONTAL_ALIGNMENT_CENTER,true)
	if stock.size()<=3:
		caption(Rect2(29,548,619,52),"门前交付    /    余款可在手机「弧光 4S」查看和支付",18,SUB)
	plate(Rect2(682,102,1,514),LINE)
	caption(Rect2(711,96,377,55),Catalog.title(sku),33,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(713,152,368,33),description(),18,SUB)
	pair(Rect2(712,202,361,39),"整车价",Catalog.money(total),20)
	plans(711,256,364)
	caption(Rect2(712,321,365,32),"今日首付  10%    /    免息" if terms else "今日支付全款",18,SUB)
	caption(Rect2(708,350,367,70),Catalog.money(Catalog.down(total,terms)),43,JADE,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(712,426,371,35),Catalog.schedule(total,terms),18,SUB)
	pair(Rect2(712,468,362,33),"巨信零钱",Catalog.money(c.social.cents()))
	sale_action(Rect2(710,561,365,58),"手动还款，不自动扣费。" if terms else "全款无后续账单。")

func directory():
	browse_tabs(Vector2(11,61),398)
	var stock=collections[Catalog.level(sku)]
	for i in stock.size():
		var item=stock[i]
		var frame=Rect2(11,114+i*67,398,61)
		var active=item==sku
		var choose_car=press("ArcPick_"+item,frame,"",choose.bind(item),true,active)
		choose_car.accessibility_name=Catalog.caption(item)
		var art=Catalog.photo(item)
		if art: image(Rect2(frame.position+Vector2(4,7),Vector2(86,47)),art,not item in Catalog.FLOORS[0])
		caption(Rect2(frame.position+Vector2(100,4),Vector2(289,28)),Catalog.caption(item),17,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
		caption(Rect2(frame.position+Vector2(100,31),Vector2(282,25)),"首付 "+Catalog.money(Catalog.down(Catalog.cost(item),12)),16,JADE)
	if stock.size()<=3:
		image(Rect2(14,333,392,131),preload("res://assets/dealership/first_light.webp"))
		caption(Rect2(14,470,392,41),Catalog.ADDRESS+"    /    1F 销售顾问 "+Catalog.ADVISOR,16,SUB,HORIZONTAL_ALIGNMENT_CENTER)

func document(photo: Texture2D,heading: String,car: String,subline: String) -> Vector2:
	if mobile:
		caption(Rect2(18,63,386,44),heading,25,JADE,HORIZONTAL_ALIGNMENT_LEFT,true)
		caption(Rect2(18,110,385,33),car,20,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
		caption(Rect2(19,145,386,28),subline,16,SUB)
		plate(Rect2(18,181,384,1),LINE)
		return Vector2(18,189)
	if photo: image(Rect2(28,105,550,259),photo)
	else: photograph(Rect2(28,105,550,259),sku)
	caption(Rect2(31,385,543,62),car,29,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(32,447,542,42),subline,19,SUB)
	caption(Rect2(33,547,538,47),Catalog.ADDRESS+"    /    销售顾问   "+Catalog.ADVISOR,19,SUB)
	plate(Rect2(607,106,1,506),LINE)
	caption(Rect2(642,102,430,64),heading,32,JADE,HORIZONTAL_ALIGNMENT_LEFT,true)
	return Vector2(644,186)

func confirmation():
	var buy=verb=="buy"
	var account=wallet()
	var order=account.get("auto_orders",{}).get(unit,{})
	var total=Catalog.cost(sku) if buy else int(order.total)
	var plan=terms if buy else int(order.terms)
	var heading="确认购车" if buy else "一次结清" if verb=="settle" else "支付第 %d 期"%(int(order.completed)+1)
	var at=document(null,heading,Catalog.title(sku) if buy else Round.label(unit),description() if buy else "弧光汽车  /  "+Catalog.trim(sku))
	var width=384 if mobile else 425
	var gap=36 if mobile else 50
	var font=17 if mobile else 20
	pair(Rect2(at,Vector2(width,gap)),"整车价" if buy else "未还金额",Catalog.money(total if buy else Catalog.due(order)),font)
	pair(Rect2(at+Vector2(0,gap),Vector2(width,gap)),"付款方式","%d 期免息"%plan if plan else "全款",font)
	pair(Rect2(at+Vector2(0,2*gap),Vector2(width,gap)),"付款后剩余",Catalog.money((total if buy else Catalog.due(order))-amount),font)
	var payment="首付 10%" if buy and plan else "本次付款"
	var y=at.y+gap*3+2
	caption(Rect2(at.x,y,width,48),payment,font,JADE,HORIZONTAL_ALIGNMENT_LEFT,true)
	caption(Rect2(at.x+103,y-4,width-103,56),Catalog.money(amount),28 if mobile else 32,JADE,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var note=Catalog.schedule(total,plan) if plan else "支付后无余款"
	caption(Rect2(at.x,y+51,width,29),note,16 if mobile else 18,SUB)
	var delivery="门前交车，满位则入库。"
	if buy and plan: delivery+="余款在「我的车」手动还。"
	elif not buy: delivery="仅扣本次金额，不自动续扣。"
	caption(Rect2(at.x,y+83,width,32),"正在办理，请稍候…" if pending else delivery,16 if mobile else 17,SUB)
	var b=454 if mobile else 551
	press("ArcEdit",Rect2(at.x,b,130,51),"返回",back,not pending)
	var confirm=press("ArcConfirm",Rect2(at.x+142,b,width-142,51),"确认支付",submit,not pending and last_service)
	confirm.accessibility_name+=" "+Catalog.money(amount)

func receipt():
	var buy=verb=="buy"
	var order=wallet().auto_orders[unit]
	var due=Catalog.due(order)
	var title="钥匙已备好" if buy else "已全部结清" if due==0 else "本期已还"
	var where="弧光 4S 店门前   ·   %02d 号交车位"%bay if bay else "交车位已满，新车已登记入库"
	if mobile:
		image(Rect2(0,53,420,153),HANDOVER)
		caption(Rect2(16,214,388,42),title,25,JADE,HORIZONTAL_ALIGNMENT_LEFT,true)
		caption(Rect2(17,258,387,33),Round.label(unit),20,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
		caption(Rect2(18,293,386,27),where if buy else "已还 %d / %d 期"%[order.completed,order.terms],17,SUB)
	else:
		document(HANDOVER,title,Round.label(unit),Catalog.trim(sku)+"   ·   "+where)
	var at=Vector2(18,331) if mobile else Vector2(644,196)
	var w=384 if mobile else 425
	var h=33 if mobile else 51
	var font=17 if mobile else 20
	pair(Rect2(at,Vector2(w,h)),"已付首付" if buy and order.terms else "本次已付",Catalog.money(amount),font,JADE)
	pair(Rect2(at+Vector2(0,h),Vector2(w,h)),"剩余车款",Catalog.money(due),font)
	pair(Rect2(at+Vector2(0,h*2),Vector2(w,h)),"零钱余额",Catalog.money(c.social.cents()),font)
	if mobile:
		press("ArcGarage",Rect2(17,454,159,52),"我的车",show_page.bind("garage"))
		var navigate=buy and bay>0
		press("ArcDone",Rect2(185,454,218,52),"导航去提车" if navigate else "完成",locate if navigate else show_page.bind("browse"))
	else:
		caption(Rect2(645,383,431,42),"到车旁按 E 上车。" if bay else "在手机的用车面板调出新车。",20,INK)
		if due>0: caption(Rect2(645,434,431,42),"余款请在手机「弧光 4S → 我的车」手动还。",17,SUB)
		press("ArcAgain",Rect2(644,545,201,52),"继续选车",show_page.bind("browse"))
		press("ArcDone",Rect2(856,545,213,52),"离开柜台",c.close_panel)

func garage():
	var contracts=wallet().get("auto_orders",{})
	if contracts.is_empty():
		image(Rect2(0,65,420,187),HANDOVER)
		caption(Rect2(17,277,386,49),"暂无购车记录",24,INK,HORIZONTAL_ALIGNMENT_CENTER,true)
		caption(Rect2(16,335,388,35),"店内和手机签订的购车单都会保存在这里。",16,SUB,HORIZONTAL_ALIGNMENT_CENTER)
		press("ArcExplore",Rect2(16,442,388,54),"去展厅",show_page.bind("browse"))
		return
	var keys=contracts.keys()
	keys.reverse()
	var pages=ceili(keys.size()/3.)
	page_no=clampi(page_no,0,pages-1)
	for i in mini(3,keys.size()-page_no*3):
		var key=keys[page_no*3+i]
		var order=contracts[key]
		var due=Catalog.due(order)
		var y=59+i*134
		plate(Rect2(10,y,400,128),PURE,12,LINE)
		caption(Rect2(23,y+5,262,33),Round.label(key),19,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
		caption(Rect2(283,y+6,112,31),Catalog.trim(order.sku),16,SUB,HORIZONTAL_ALIGNMENT_RIGHT)
		var terms_text="已还 %d / %d 期"%[order.completed,order.terms] if order.terms else "全款"
		caption(Rect2(24,y+40,372,30),terms_text+"    ·    "+("剩余 "+Catalog.money(due) if due>0 else "已结清  "+Catalog.money(int(order.total))),17,JADE)
		if not due:
			caption(Rect2(24,y+79,371,34),"第 %d 天   /   %s"%[int(order.day),"到店签单" if order.channel=="desk" else "手机下单"],16,SUB)
		else:
			var next=Catalog.instalment(int(order.total),int(order.terms),int(order.completed))
			caption(Rect2(23,y+76,115,41),"下期 "+Catalog.money(next),16,INK,HORIZONTAL_ALIGNMENT_LEFT,true)
			var pay=press("ArcPeriod_"+key,Rect2(135,y+76,128,41),"还一期",review.bind("period",key),last_service)
			pay.accessibility_name+=" "+Catalog.money(next)
			press("ArcSettle_"+key,Rect2(270,y+76,126,41),"提前结清",review.bind("settle",key),last_service)
	if pages>1:
		press("ArcOlder",Rect2(358,473,45,40),"下一款",turn.bind(1),page_no+1<pages).accessibility_name="下一页"
		press("ArcNewer",Rect2(305,473,45,40),"上一款",turn.bind(-1),page_no>0).accessibility_name="上一页"
	var hint="只在确认时扣款" if last_service else "暂时无法还款"
	if pages>1: hint+="   %d / %d"%[page_no+1,pages]
	caption(Rect2(18,472,281 if pages>1 else 385,42),warning if warning else hint,16,ERROR if warning else SUB)

func turn(by: int):
	page_no+=by
	render()
