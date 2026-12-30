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
		var row=apps_ui.card(apps_ui.c.panel_body,text,"从北门出小区，平衡车骑到便利店前停车场，停稳回传亮灯位置。" if key=="board" else "骑摩托过西门，停进加油站外场的蓝色 P 位，给来领备用电源的人探路。")
		row.name="WatchErrand_"+key
		apps_ui.text(row,"首趟 ¥%d   ·   平稳到站另奖 ¥%d"%[item.pay,Round.CLEAN_BONUS],16,MINT)
		apps_ui.action(row,"查看小队用车" if owned else "去商店看车",open_desk.bind(apps_ui))

static func open_desk(apps_ui):
	apps_ui.c.rides.open_desk=true
	if apps_ui.phone.online(): apps_ui.store_section="商城"
	apps_ui.phone.open("shop")

func setup(ui,parent: Control=null):
	apps=ui; c=apps.c
	name="WatchDesk"; size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",9)
	if parent==null:
		c.panel_body.add_child(self)
		tab=apps.action(self,"",toggle)
		tab.name="WatchCatalogue"
	else: parent.add_child(self)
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
	# The battery and parking pose change on the live feed. They do not
	# change the quote; rebuilding here would eat clicks while charging.
	var status=[apps.phone.online(),c.phone_power.voice_online(),c.social.cents()]
	var fleet=c.public.get("watch_round",{})
	for model in Round.KEYS: status.append(Round.assignment(c.public,model))
	for key in fleet:
		var v=c.rides.vehicles.get(key)
		status.append([key,fleet[key].park.is_empty(),v!=null and (v.seats[0]!=0 or c.rides.service.busy(key))])
	return str(status)

func refresh():
	last=stamp()
	var fleet=c.public.get("watch_round",{})
	var wallet=c.panel_body.find_child("MarketWallet",true,false)
	if wallet: wallet.text="零钱  "+c.social.formatted()
	if tab: tab.text="社区用车   ·   收起   −" if rows.visible else "社区用车   ·   平衡车 / 双座摩托   ＋"
	for child in rows.get_children():
		rows.remove_child(child); child.queue_free()
	if not rows.visible: return
	apps.text(rows,"101 车库取车   ·   全队共用至第四天",16,MINT)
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
		apps.text(info,"¥%d   ·   车队 %d 辆"%[item.price,fleet.keys().filter(func(k):return Round.kind(k)==key).size()],16,MINT if owned else apps.ACCENT)
		apps.text(desk,"车库内无线充电，先开卷帘再骑。高速转弯先点刹。" if key=="board" else "车库前取车，停稳后队友按 E 坐后座。加油站 02 岛东侧补油。",16)
		if Round.assignment(c.public,key):
			apps.text(desk,"%s  ·  骑满 %d m，在%s停稳。全队首趟 ¥%d，平稳到达另加 ¥%d。"%[item.title,int(item.distance),item.to,item.pay,Round.CLEAN_BONUS],16,apps.MUTED)
		var online=c.phone_power.voice_online()
		for unit in fleet:
			if Round.kind(unit)!=key: continue
			var v=c.rides.vehicles.get(unit)
			var busy=v!=null and (v.seats[0]!=0 or c.rides.service.busy(unit))
			var hint="使用中" if busy else "调出车库" if fleet[unit].park.is_empty() else "免费调回"
			var recall=apps.action(desk,Round.label(unit)+"  ·  "+hint,submit.bind(unit,"recall"))
			recall.name="Recall_"+unit
			recall.disabled=busy or not online
		var enough=c.social.cents()>=item.price*100
		var action="再买一辆" if owned else "购买"
		var button=apps.action(desk,action+"  ¥%d"%item.price if enough else "余额不足  ·  ¥%d"%item.price,submit.bind(key,"buy:%d:%d"%[item.price,fleet.size()]))
		button.name="RideOrder_"+key; button.disabled=not online or not enough
		if not button.disabled:
			for state in ["normal","hover","pressed"]:
				var paint=StyleBoxFlat.new()
				paint.bg_color=Color({"normal":"23645b","hover":"307b6d","pressed":"1a514b"}[state])
				paint.set_corner_radius_all(9)
				button.add_theme_stylebox_override(state,paint)
				button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("f5fff6"))

func submit(key: String,detail: String):
	c.request("ride_order",key,detail)
	if is_inside_tree() and last!=stamp(): refresh()
