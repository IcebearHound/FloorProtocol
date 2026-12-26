extends VBoxContainer
## Same phone surface as the camera order and the next-day deliveries.
## A price shown on this page is a quote, never authority for a deduction.
const Round=preload("res://scripts/campaign/watch_round.gd")
const MINT=Color("81e2c7")
var apps
var c
var rows: VBoxContainer
var tab: Button
var last=""
var clock=0.

static func errands(apps_ui):
	var data=apps_ui.c.public
	if not Round.available(data,"board"): return
	for key in Round.KEYS:
		if not Round.assignment(data,key): continue
		var item=Round.INFO[key]
		var owned=data.get("watch_round",{}).has(key)
		var text="支线 · "+item.title+"    /    "+item.name
		var row=apps_ui.card(apps_ui.c.panel_body,text,"从北门出小区，平衡车骑到便利店前停车场，停稳回传亮灯位置。" if key=="board" else "骑摩托经西门去加油站，在外场停稳，给领取备用电源的人探路。")
		row.name="WatchErrand_"+key
		apps_ui.action(row,"查看小队用车" if owned else "去商店看车",open_desk.bind(apps_ui))

static func open_desk(apps_ui):
	apps_ui.c.rides.open_desk=true
	if apps_ui.phone.online(): apps_ui.store_section="商城"
	apps_ui.phone.open("shop")

func setup(ui):
	apps=ui; c=apps.c
	name="WatchDesk"; size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",9)
	c.panel_body.add_child(self)
	tab=apps.action(self,"",toggle)
	tab.name="WatchCatalogue"
	rows=VBoxContainer.new(); rows.add_theme_constant_override("separation",12)
	add_child(rows); rows.visible=c.rides.open_desk
	refresh()

func toggle():
	rows.visible=not rows.visible
	c.rides.open_desk=rows.visible
	refresh()

func _process(delta):
	clock-=delta
	if clock>0. or not is_visible_in_tree(): return
	clock=.3
	if last!=stamp(): refresh()

func stamp() -> String:
	var status=[apps.phone.online(),c.phone_power.voice_online(),c.social.cents(),c.public.get("watch_round",{}),c.public.get("five_day",{}).get("event","")]
	for v in c.rides.vehicles.values(): status.append(v.seats[0]!=0)
	return str(status)

func refresh():
	last=stamp()
	var fleet=c.public.get("watch_round",{})
	var wallet=c.panel_body.find_child("MarketWallet",true,false)
	if wallet: wallet.text="零钱  "+c.social.formatted()
	tab.text="社区用车   ·   收起   −" if rows.visible else "社区用车   ·   平衡车 / 双座摩托   ＋"
	for child in rows.get_children():
		rows.remove_child(child); child.queue_free()
	if not rows.visible: return
	apps.text(rows,"101 车库前取车   ·   全队共用至第四天",16,MINT)
	if not apps.phone.online(): apps.text(rows,"停网期间用短信登记，不耗流量。零钱 "+c.social.formatted(),16,apps.MUTED)
	for key in Round.KEYS:
		var item=Round.INFO[key]
		var owned=fleet.has(key)
		var desk=apps.card(rows)
		var head=apps.row(desk)
		var image=TextureRect.new()
		var photo="utility" if key=="motorcycle" and c.rides.Vehicle.kit_path()==c.rides.Vehicle.FLEET else key
		image.texture=load("res://assets/rides/"+photo+".res")
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.custom_minimum_size=Vector2(108,71)
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(image)
		var info=VBoxContainer.new(); info.size_flags_horizontal=Control.SIZE_EXPAND_FILL; head.add_child(info)
		apps.text(info,item.name,19)
		apps.text(info,"小队已购" if owned else "¥%d   /   小队价"%item.price,16,MINT if owned else apps.ACCENT)
		if not Round.available(c.public,key):
			apps.text(desk,"第二天到货   ·   前后双座",16,apps.MUTED)
			continue
		var online=c.phone_power.voice_online()
		var detail="recall"
		var action="免费调回车库"
		var v=c.rides.vehicles.get(key)
		var busy=owned and v!=null and v.seats[0]!=0
		var due=Round.due(c.public,key,c.social.money())
		var owing=item.price-due if not owned else int(fleet[key].advance)
		if not owned:
			detail="buy:"+str(due)
			action="购买   ¥%d"%due if due>0 else "登记用车   ·   暂付 ¥0"
		elif busy: action="小队使用中"
		elif v!=null and v.frame.origin.distance_to(c.ORIGIN+item.bay)<1.1:
			action="已在车库前"; busy=true
		apps.text(desk,"低速自动扶正。高速急转时松开方向或轻点刹车。" if key=="board" else "驾驶员先上车，队友再按 E 坐后座。双载要提早刹车。",16)
		if Round.assignment(c.public,key):
			apps.text(desk,"%s  ·  骑满 %d m，在%s停稳。回执 ¥%d，平稳到达另加 ¥1。"%[item.title,int(item.distance),item.to,item.pay],16,apps.MUTED)
		elif owned and fleet[key].paid: apps.text(desk,item.title+"   ✓  已结算",16,MINT)
		else: apps.text(desk,"西线送电  ·  加油站开放登记后可接单",16,apps.MUTED)
		if owing>0 and not (owned and fleet[key].paid):
			apps.text(desk,"社区垫付 ¥%d，从首趟回执扣回。"%owing,15,apps.ACCENT)
		var button=apps.action(desk,action if online else "请先恢复手机信号",submit.bind(key,detail))
		button.name="RideOrder_"+key; button.disabled=not online or busy
		if not button.disabled:
			for state in ["normal","hover","pressed"]:
				var paint=StyleBoxFlat.new()
				paint.bg_color=Color({"normal":"23645b","hover":"307b6d","pressed":"1a514b"}[state])
				paint.set_corner_radius_all(9)
				button.add_theme_stylebox_override(state,paint)
				button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("f5fff6"))

func submit(key: String,detail: String):
	c.request("ride_order",key,detail)
