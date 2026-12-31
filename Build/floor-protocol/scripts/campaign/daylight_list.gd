extends RefCounted
## A household receipt, not a second quest log. Nothing here can file a task.
const Cover=preload("res://assets/night_round/prepared.png")
const Marks=preload("res://scripts/campaign/wayfinding.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Plan=preload("res://scripts/campaign/house_priority.gd")
const Work=preload("res://scripts/campaign/five_day_workflow.gd")

# Motion packets do not always change the story revision. Refresh the open
# sheet only when a displayed value changes, not on each step of the robot.
static func live_status(c) -> Dictionary:
	var device=c.public.spiderbot
	var home=c.five_day.preparation.robot_home(device)
	var shut=0
	for key in Work.DOOR_KEYS:
		if c.five_day.reinforcement.opening(key)<=.025: shut+=1
	var system=c.five_day.preparation.surveillance
	var reserve=c.public.five_day.world.get("preparation",{})
	var enough=system.power_warning(reserve,c.public.cameras.size()).is_empty()
	var online=system.required().all(func(key): return c.public.cameras.has(key) and system.Household.camera_online(c.public,key))
	return {"home":home,"charge":floori(device.battery) if home else 0,"shut":shut,
		"crew":c.game.players.size(),"enough":enough,"online":online}

static func rows(c) -> Array:
	var f=c.public.five_day
	var done=f.done
	var prep=c.five_day.preparation
	var live=live_status(c)
	var required=prep.surveillance.required()
	var installed=required.filter(func(key): return c.public.cameras.has(key)).size()
	var panes=int(done.has("board_west_front"))+int(Work.bank_done(done))
	var connected=done.has("power") and f.world.get("preparation",{}).get("backup_connected",false)
	var cameras="安装机位  %d / %d"%[installed,required.size()]
	if done.has("cameras") and installed==required.size():
		cameras="厨房接备用电源" if not connected else "厨房补电 · 至少 3 分钟" if not live.enough else "检查离线机位"
	var ready=live.home and live.charge>=Plan.MIN_ROBOT
	var charge="放上车库充电座 · %d%%"%int(Plan.MIN_ROBOT)
	if live.home: charge="充至 %d%% · 当前 %d%%"%[int(Plan.MIN_ROBOT),live.charge]
	elif c.public.spiderbot.get("paired",false) and not c.public.spiderbot.get("packed",true): charge="回座充至 %d%%"%int(Plan.MIN_ROBOT)
	var supplies="每人面包、饮水各两份"
	if done.has("food"): supplies="补足饮水"
	elif done.has("water"): supplies="补足面包"
	var box=f.world.get("reserve",{})
	var stock="卫生间 · 存入口粮"
	var needs=prep.reserve.targets(c.public)
	var goods=box.get("goods",{})
	if goods.get("bread",0)>=needs.bread and goods.get("water",0)>=needs.water:
		stock="存入医疗包和便携电源"
		if box.get("gear",{}).get("medical_kit",false) and box.get("gear",{}).get("portable_power",false):
			var missing=needs.parts-goods.get("parts",0)
			stock="补齐维修材料 × %d"%missing if missing>0 else "放好收音机并装电池" if not box.get("radio_cell",false) else "在卫生间封箱"
	return [
		["route","出门路线","确认南侧人行门开放",done.has("route")],
		["parcel","应急设备","到驿站取件" if done.has("order") else "手机预约，驿站领取",done.has_all(["order","pickup"])],
		["meal","过夜口粮",supplies,done.has_all(["food","water"])],
		["window","封窗","西卧北窗 ＋ 一组联动帘" if panes==0 else "再拉一组联动帘" if not Work.bank_done(done) else "拉下西卧北窗木帘",done.has("windows")],
		["cctv","联防监控",cameras,done.has("cameras") and connected and live.enough and live.online],
		["alarm","楼下警报","按住 E 试响 3 秒",done.has("alarm")],
		["radio","一楼储备箱",stock,done.has("cache")],
		["robot","机器狗",charge,ready],
		["door","关好入口","已关 %d / %d"%[live.shut,Work.DOOR_KEYS.size()],live.shut==Work.DOOR_KEYS.size()],
	]

static func show_list(apps):
	var c=apps.c
	var lines=rows(c)
	var complete=lines.filter(func(line): return line[3]).size()
	var page=VBoxContainer.new()
	page.name="DaylightChecklist"
	page.add_theme_constant_override("separation",9)
	c.panel_body.add_child(page)
	var art=TextureRect.new()
	art.name="Dusk"
	art.texture=Cover
	art.expand_mode=TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.accessibility_name="做足准备"
	page.add_child(art)
	var heading=apps.row(page)
	apps.text(heading,"第四天  /  入夜前清单",20,Glass.INK)
	var total=apps.text(heading,"%02d / %02d"%[complete,lines.size()],20,Glass.APRICOT)
	total.autowrap_mode=TextServer.AUTOWRAP_OFF
	total.size_flags_horizontal=Control.SIZE_SHRINK_END
	var rail=HBoxContainer.new()
	rail.add_theme_constant_override("separation",4)
	page.add_child(rail)
	for line in lines:
		var segment=ColorRect.new()
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.custom_minimum_size.y=4
		segment.color=Glass.APRICOT if line[3] else Glass.LIFTED
		segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rail.add_child(segment)
		var row=apps.row(page)
		row.name="Check_"+line[0]
		row.add_theme_constant_override("separation",9)
		var icon=TextureRect.new()
		icon.texture=Marks.icon(line[0])
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(23,23)
		icon.modulate=Glass.APRICOT if line[3] else Glass.BLUE
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var label=apps.text(row,line[1],18,Glass.MUTED if line[3] else Glass.INK)
		label.custom_minimum_size.x=94
		label.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var note=apps.text(row,"已就绪" if line[3] else line[2],16,Glass.APRICOT if line[3] else Glass.MUTED)
		note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		if line[3]:
			var tick=TextureRect.new()
			tick.texture=Glass.glyph("tick")
			tick.modulate=Glass.APRICOT
			tick.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			tick.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tick.custom_minimum_size.x=19
			tick.mouse_filter=Control.MOUSE_FILTER_IGNORE
			row.add_child(tick)
	if complete==lines.size():
		apps.text(page,"上楼后关好卧室门，各自上床休息。",17,Glass.BLUE)
