extends RefCounted
## A household receipt, not a second quest log. Nothing here can file a task.
const Cover=preload("res://assets/night_round/prepared.png")
const Marks=preload("res://scripts/campaign/wayfinding.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Run=preload("res://scripts/campaign/last_supply_run.gd")
const Work=preload("res://scripts/campaign/five_day_workflow.gd")

# Motion packets do not always change the story revision. Refresh the open
# sheet only when a displayed value changes, not on each step of the robot.
static func live_status(c) -> Dictionary:
	var prep=c.five_day.preparation
	var robot=prep.robot_step(c.public,c.game.multiplayer.get_unique_id())
	var pending=prep.open_entrances(c.public)
	var system=c.five_day.preparation.surveillance
	var reserve=c.public.five_day.world.get("preparation",{})
	var enough=system.power_warning(reserve,c.public.cameras.size()).is_empty()
	var online=system.required().all(func(key): return c.public.cameras.has(key) and system.Household.camera_online(c.public,key))
	return {"robot":robot,"pending":pending,"bedroom":prep.sleep.bedroom_blocker(c.public),"full":prep.stock_full(c.public),
		"crew":c.game.players.size(),"enough":enough,"online":online}

# Before collecting the equipment, none of the fitting jobs is open.
# A later camera top-up must not put the household back on the first list.
static func at_shops(f: Dictionary) -> bool:
	var prep=f.world.get("preparation",{})
	return not f.done.has("pickup") and not prep.get("stock_received",false) and not prep.has("supplement")

static func supplies_note(data: Dictionary,people: int) -> String:
	var f=data.five_day
	if not f.done.has("route"): return "每人面包、水各两份"
	var reserved=Run.at_desk(data,people) if Run.waiting(f) else 0
	var bread=Run.bread_gap(data,people)-reserved
	var water=people*2-Run.Reserve.total(data,"water")
	var parts=Run.parts_missing(data)
	var gaps=[]
	if bread>0: gaps.append("面包 ×%d"%bread)
	if water>0: gaps.append("水 ×%d"%water)
	if parts>0: gaps.append("维修件 ×%d"%parts)
	var lines=[]
	if reserved>0: lines.append("驿站领面包 ×%d"%reserved)
	if not gaps.is_empty(): lines.append("还缺"+"、".join(gaps))
	return "\n".join(lines) if not lines.is_empty() else "清点随身和箱内物资"

static func rows(c) -> Array:
	var f=c.public.five_day
	var done=f.done
	var parcel="手机预约，驿站领取" if not done.has("order") else "到驿站取件"
	if f.world.get("preparation",{}).has("supplement"): parcel="去驿站补领摄像头"
	var shopping=[
		["route","出门路线","问社区哪条路能走",done.has("route")],
		["parcel","应急设备",parcel,done.has_all(["order","pickup"])],
		["meal","过夜物资",supplies_note(c.public,c.game.players.size()),done.has_all(["food","water"])],
	]
	if at_shops(f): return shopping
	var prep=c.five_day.preparation
	var live=live_status(c)
	var required=prep.surveillance.required()
	var installed=required.filter(func(key): return c.public.cameras.has(key)).size()
	var panes=int(done.has("board_west_front"))+int(Work.bank_done(done))
	var connected=done.has("power") and f.world.get("preparation",{}).get("backup_connected",false)
	var cameras="安装机位  %d / %d"%[installed,required.size()]
	if done.has("cameras") and installed==required.size():
		cameras="厨房接备用电源" if not connected else "厨房补电 · 至少 3 分钟" if not live.enough else "检查离线机位"
	var doors="已关 %d / %d"%[Work.DOOR_KEYS.size()-live.pending.size(),Work.DOOR_KEYS.size()]
	if not live.pending.is_empty(): doors+=" · "+Work.CLOSE[live.pending[0]]
	var box=f.world.get("reserve",{})
	var stock="卫生间 · 存入口粮"
	var needs=prep.reserve.targets(c.public)
	var goods=box.get("goods",{})
	if goods.get("bread",0)>=needs.bread and goods.get("water",0)>=needs.water:
		stock="存入医疗包和便携电源"
		if box.get("gear",{}).get("medical_kit",false) and box.get("gear",{}).get("portable_power",false):
			var missing=needs.parts-goods.get("parts",0)
			stock="补齐维修材料 × %d"%missing if missing>0 else "放好收音机并装电池" if not box.get("radio_cell",false) else "在卫生间封箱"
	if live.full: stock="腾出四格或按 R 取消加强"
	return shopping+[
		["window","封窗","西卧北窗 ＋ 一组联动帘" if panes==0 else "再拉一组联动帘" if not Work.bank_done(done) else "拉下西卧北窗木帘",done.has("windows")],
		["cctv","联防监控",cameras,done.has("cameras") and connected and live.enough and live.online],
		["alarm","楼下警报","按住 E 试响 3 秒",done.has("alarm")],
		["radio","一楼储备箱",stock,done.has("cache") and not live.full],
		["robot","机器狗",live.robot.get("short",""),live.robot.is_empty()],
		["door","关好入口",doors,live.pending.is_empty()],
	]

static func show_list(apps):
	var c=apps.c
	var shopping=at_shops(c.public.five_day)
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
	apps.text(heading,"第四天  /  外出补给" if shopping else "第四天  /  入夜前清单",20,Glass.INK)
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
	if shopping:
		apps.text(page,"领回设备，再封窗、试警报，准备过夜。",17,Glass.BLUE)
	elif complete==lines.size():
		var bedroom=c.five_day.preparation.sleep.bedroom_blocker(c.public)
		apps.text(page,bedroom if not bedroom.is_empty() else "门都关好了，回各自的床上休息。",17,Glass.BLUE)
