extends VBoxContainer
## Same phone surface as the camera order and the next-day deliveries.
## A price shown on this page is a quote, never authority for a deduction.
const Round=preload("res://scripts/campaign/watch_round.gd")
const MINT=Color("81e2c7")
const Catalogue=preload("res://scripts/campaign/ride_catalogue.gd")
const Studio=preload("res://scripts/campaign/ride_finish.gd")
var coating=""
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
	var target=c.rides.paint_target
	c.rides.paint_target=""
	if target!="" and rows.visible: workshop(target)
	else: refresh()

func workshop(key: String):
	if key!="" and (not c.rides.local_manager(key) or Round.kind(key) in Round.Cars.DUTY or not Round.available(c.public,key)): key=""
	coating=key
	refresh()
	var parent=get_parent()
	while parent and not parent is ScrollContainer: parent=parent.get_parent()
	if parent: parent.set_deferred("scroll_vertical",0)

func toggle():
	coating=""
	rows.visible=not rows.visible
	c.rides.open_desk=rows.visible
	refresh()

func _process(delta):
	clock-=delta
	if clock>0. or not is_visible_in_tree() or coating!="": return
	clock=.3
	if last!=stamp(): refresh()

func stamp() -> String:
	# The battery and parking pose change on the live feed. They do not
	# change the quote; rebuilding here would eat clicks while charging.
	var status=[apps.phone.online(),c.phone_power.voice_online(),c.social.cents(),c.targets.has("arc_advisor")]
	var fleet=c.public.get("watch_round",{})
	for model in Round.KEYS: status.append(Round.assignment(c.public,model))
	for key in fleet:
		var v=c.rides.vehicles.get(key)
		status.append([key,fleet[key].park.is_empty(),v!=null and (v.occupied() or c.rides.service.busy(key)),
			c.rides.local_manager(key),Round.Paint.encode(fleet[key].get("paint",{})),fleet[key].get("fuel",1.)<=0.])
	return str(status)

func refresh():
	last=stamp()
	var fleet=c.public.get("watch_round",{})
	var wallet=c.panel_body.find_child("MarketWallet",true,false)
	if wallet: wallet.text="零钱  "+c.social.formatted()
	if tab: tab.text="社区用车   ·   收起   −" if rows.visible else "社区用车   ·   借车 / 喷漆 / 两轮   ＋"
	for child in rows.get_children():
		rows.remove_child(child); child.queue_free()
	if not rows.visible: return
	if coating!="":
		var studio=Studio.new(); rows.add_child(studio)
		studio.setup(self,coating)
		return
	if not c.phone_power.voice_online(): apps.text(rows,"手机无信号，请关闭飞行模式后再调车。",16,apps.MUTED)
	elif not apps.phone.online(): apps.text(rows,"停网期间用短信登记，不耗流量。零钱 "+c.social.formatted(),16,apps.MUTED)
	var catalogue=Catalogue.new(); rows.add_child(catalogue); catalogue.setup(self)
	if c.targets.has("arc_advisor"):
		var showroom=apps.action(rows,"弧光 4S · 民用车首付 10% 提车",func():apps.phone.open("arcline"))
		showroom.name="VisitArcline"
	apps.text(rows,"两轮车   ·   101 车库取车，营业至第四天",16,MINT)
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
		apps.text(desk,"车库内无线充电，驶近自动升帘。高速转弯先点刹。" if key=="board" else "车库前取车，停稳后队友按 E 坐后座。加油站 02 岛东侧补油。",16)
		if Round.assignment(c.public,key):
			apps.text(desk,"%s  ·  骑满 %d m，在%s停稳。全队首趟 ¥%d，平稳到达另加 ¥%d。"%[item.title,int(item.distance),item.to,item.pay,Round.CLEAN_BONUS],16,apps.MUTED)
		var online=c.phone_power.voice_online()
		for unit in fleet:
			if Round.kind(unit)!=key: continue
			var v=c.rides.vehicles.get(unit)
			var busy=v!=null and (v.occupied() or c.rides.service.busy(unit))
			var hint="使用中" if busy else "调出车库" if fleet[unit].park.is_empty() else "免费调回"
			var manage=c.rides.local_manager(unit)
			var controls=apps.row(desk)
			controls.add_theme_constant_override("separation",6)
			var recall=apps.action(controls,Round.label(unit)+"  ·  "+(hint if manage else "队友用车"),submit.bind(unit,"recall"))
			recall.name="Recall_"+unit
			recall.disabled=busy or not online or not manage
			if manage:
				var spray=apps.action(controls,"喷漆",workshop.bind(unit))
				spray.size_flags_horizontal=Control.SIZE_SHRINK_END
				spray.custom_minimum_size.x=78; spray.name="Paint_"+unit
				spray.disabled=busy or not online or c.rides.riders.has(c.game.multiplayer.get_unique_id())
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
