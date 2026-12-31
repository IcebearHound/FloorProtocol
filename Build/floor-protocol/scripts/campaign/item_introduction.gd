extends RefCounted
const Action=preload("res://scripts/action_ui.gd")
const Registry=preload("res://scripts/registry_skin.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Register=preload("res://scripts/campaign/resident_register.gd")
const DESCRIPTIONS={
	"drone":"手机「载具与设备」里按 F 装货。\n队友对准无人机按 E 接货。\n07 号箱、捐赠帆布也能飞到交接点按 F 送达。\n底座在家门口，收回后可移到车库前。",
	"drone_cell":"在手机「载具与设备」点换电。\n换一块就满电，飞行中也能换。",
	"defibrillator":"靠近倒地同伴，按住 E 三秒。\n用掉一台，同伴恢复一半生命。\n你没带时也能用同伴身上那台。",
	"parcel":"核对面单，送到一楼 101 给张阿姨签收。\n搬运途中按 G 放下，队友按 E 接手。",
	"water_cargo":"搬到厨房工作台入库，背包里才会有三份饮水。\n整箱也可转交社区。",
	"dirty_laundry":"202 小陈交来的待洗衣物。带到洗衣店，在洗衣机前按 E 清洗。",
	"clean_laundry":"衣物已经洗净。带回 202，当面交还小陈并领取报酬。",
	"radio":"放在卫生间洗衣机旁的联络点。\n自带电池，能换个频段核对消息。",
	"spiderbot":"到二楼大卫生间的充电座部署。\n先查窗边继电器，再开窗放出去。\n遥控到室外检修点，下楼收回。\n带回底座上传报告。",
	"flashlight":"按快捷格的数字键，或按 B 从背包里拿出。\n按 F 开关灯。",
	"parts":"维修材料，可用于更换配电箱熔断片或加固家门。",
	"battery":"可为备用电源、摄像头及检修机器狗补充电力。",
	"camera":"在摄像头安装座部署，通过手机或家用电脑查看实时画面。"
}
const STORY_DESCRIPTIONS={
	"radio":"拿在手里，对准一楼卫生间的储备箱按 E 放回。\n还没装电池的话，箱里或背包里留一节。",
	"parts":"卷帘门或内门坏了，把材料拿在手里。\n对准破损处修补。",
	"battery":"对准机器狗，按左键换电池。\n在厨房物资台按左键，给备用电源补电。\n每次用一节。",
	"fixed_alarm":"先接好厨房备用电源。\n对准楼下标记按 E 拿出警报器。\n按住 E 测试 3 秒。\n夜里可从手机监控里开。自带电池，停电也能响。",
	"repair_pliers":"打开弱电柜，对准周师傅按 E 拿出。\n拿在手里，再按 E 递给他。\n每人一把，只能捡自己的。修好后自动收回。",
	"parcel":"张阿姨：「先放你家，别放101门口。」\n拿在手里搬，按 G 放下，队友可接手。\n收起后，按 B 选中包裹再拿出。",
	"window_boards":"应急板束。拿在手里，对准破损侧窗按住 E 安装。",
	"replacement_glass":"先清理碎玻璃。\n对准窗框按 E 拿出新玻璃。\n按住 E 换上。",
	"laundry_ticket":"04 号 · 外套放洗衣机，帆布到对面自取。",
	"dirty_sheet":"对准 04 号洗衣机按 E 拿出外套。\n再按 E 放进去。",
	"cloth":"要捐布，等来人退开再开门。\n对准绿箱按 E 拿出帆布。\n再按 E 放进去，回屋关好前门。",
	"returned_coat":"衣领上缝着我的名字。外头干了，两只袖子里还有水。",
	"wedge":"后巷拉绳关门时用一枚。\n老周给的是橡胶楔，只挡得住几秒。",
	"spiderbot":"对准车库充电座按 E 放下，按 R 遥控。\n开回座旁松开方向键，自动靠正充电。\n睡前停回座上，至少充到 60%。停电接备用电源。\n对准机器狗按 E 收起，按左键换电池。\n手机「载具与设备」可查电量、召回、装卸货。",
	"portable_power":"充电：对准厨房备餐台的墙插，按 E 拿出。\n按住 E，等五格灯全亮。\n供电：接到厨房物资台。\n提手下写着「铃一响，就别出脚步声。」",
	"tester":"后巷配电箱里有周师傅留的测试接点。\n先确认断路，再换线路模块。",
	"strap":"应急包里的备用固定带。\n和帆布、线路模块分开放。按 B 可拿出。",
	"alley_module":"先完成后巷的断路检查。\n对准配电箱按住 E 更换。\n直接从背包取用，不必先拿出来。",
	"repair_stock":"每扇门用一组。按 E 开关门，对准门框装配件。\n前门先关好，按住 R 安装。\n其余三扇按住左键安装：\n后门、卷帘门先开，车库内门先关。\n合严后自动落锁。",
	"well_bypass":"看铭牌的 BP 编号，选同号模块。\n对准插座按住 E 装好。\n看黄把手旁的小窗。显示「到位」再转红轮锁门。",
	"well_toolbox":"检修完带回一楼卫生间。\n对准储备箱按 E 存放。\n清晨撤离时记得取走。",
	"evac_toolbox":"按 G 放下，空手按 E 接手。\n独自带伤过浅水桥，蹲下靠近栏杆，按左键扶栏慢行。",
	"hatch_brace":"黄环横杆可加固卫生间的盖板。\n对准盖板按住 E，消耗一组维修材料。\n储备箱还得留一组装锁销。\n也可以不装，直接集合。",
	"hatch_bar":"握住红把横杆，对准亮起的销座。\n按住 E 插销。储备箱里要有一组维修材料。",
	"camera":"对准安装座按 E 拿出摄像头。\n再按 E 取景，按回车安装，Esc 取消。\n手机或家用电脑都能看画面。",
	"medical_kit":"受伤时，照护士给的图示卡处理。\n想提前存好，拿在手里，\n对准一楼卫生间的储备箱按 E。",
	"sealed_file":"槐荫里影像室的旧底片。蜡封完好。\n放到旧屋门外的木桌上，记得回头看看。",
	"clinic_crate":"拿稳箱子，对准医院用品车按 E 放上车。\n箱子放稳后，按住 E 握把推车。",
	"medical_card":"受伤时照图处理，记下受伤时间。\n按 Tab 打开手机「记录与核验」，\n在「回拨与资料」点「医院图示卡」。",
	"medical_record":"记录了受伤时间和包扎情况。\n到车站医务交接处，把这张卡交给医护人员。",
	"contaminated_parcel":"家门口有两个垃圾桶，选一个。\n抬起桶盖，把包裹扔进去。\n按 G 放下，队友按 E 接手。",
	"blueprint":"拿在手里，右键展开图纸。\n看清岔口两边各通到哪里。",
	"plate_rubbing":"从井底铭牌拓下来的。\n带上原图，核对维护入口的段号。",
	"dirty_canvas":"对准红筐按 E 放下帆布。",
	"care_kit":"对准绿灯按 E 放下医疗包。夹在包上的敷料会一起放好。",
	"care_dressing":"放在医疗包旁，拆开前保持密封。",
	"care_water":"照料时对准伤者按 E 递水，也可以先放在台面上。",
	"paper_map":"手机没电了也能用。\n在背包里点「展开纸质地图」，找商铺和回家的路。"
}
const TAKE_OUT=["sealed_file","parcel","dirty_sheet","returned_coat","repair_pliers","window_boards","flashlight","portable_power","repair_stock","camera","alley_module","tester","strap","wedge","cloth","clinic_crate","medical_kit","medical_card","blueprint","plate_rubbing","spiderbot","well_bypass","hatch_brace","hatch_bar","dirty_canvas","care_kit","care_dressing","care_water","well_toolbox","evac_toolbox"]
# First-time handoffs which need an explicit equip choice on arrival. The
# larger TAKE_OUT list still governs every selectable item in a grouped receipt.
const IMMEDIATE=["well_bypass","repair_pliers","window_boards","portable_power","well_toolbox","evac_toolbox","clinic_crate","parcel","dirty_sheet","alley_module","repair_stock","spiderbot","hatch_brace","hatch_bar","dirty_canvas","care_kit","care_dressing","care_water"]
const PASSIVE_MS=3600
const FOUND=Color("95dfc3")
var c
var pending=[]
var current={}
var shown={}
var boot=-1
var recent={}
var until=0
var grip: Control
var pickup: PanelContainer
var pickup_stack: VBoxContainer
var selected_key=""
var equip: Button
var receipt_dismiss: Button
var receipt_bag: Button
var receipt_grid: GridContainer
var tiles: Dictionary={}

func visible_caption_id() -> int:
	if not c.active or not c.panel.visible or c.modal_key!="item_intro": return 0
	return int(current.get("caption_id",0))

func tick():
	if boot!=c.boot_generation:
		boot=c.boot_generation; shown.clear(); recent.clear(); until=0
		if is_instance_valid(grip): grip.clear()
		if is_instance_valid(pickup): pickup.hide()
	if is_instance_valid(grip): grip.refresh(c,Time.get_ticks_msec())
	if not c.active and not c.phone_facility.active():
		pending.clear(); current={}; recent.clear(); until=0
		if is_instance_valid(pickup): pickup.hide()
		return
	var now=Time.get_ticks_msec()
	if is_instance_valid(pickup):
		if now>=until: recent.clear()
		pickup.visible=not recent.is_empty() and unobstructed()
		if pickup.visible: pickup.modulate.a=smoothstep(0.,340.,until-now)
	if pending.is_empty() or c.failure or c.paused or c.panel.visible or c.actions.mandatory(): return
	var first: Dictionary=pending.front()
	var rows=[first]
	var serial=int(first.get("caption_id",0))
	var facility=bool(first.get("facility",false))
	if str(first.get("key",""))!="journal":
		for i in range(1,pending.size()):
			var next: Dictionary=pending[i]
			if str(next.get("key",""))=="journal" or bool(next.get("facility",false))!=facility or int(next.get("caption_id",0))!=serial: break
			rows.append(next)
	var count=rows.size()
	rows=merge_rows(rows)
	# These are physical transfers, not newly discovered inventory.
	# Keep unrelated loot in the same receipt. The original documents
	# reappear with the toolbox when it changes hands; they aren't new.
	if not facility:
		var event=c.public.get("five_day",{}).get("event","")
		if event=="D5-07":
			rows=rows.filter(func(row): return row.get("reserve",false) or row.key not in ["dirty_canvas","care_kit","care_dressing","care_water","medical_card"])
		elif event in ["E-01","E-02"] and rows.any(func(row): return row.key=="evac_toolbox"):
			rows=rows.filter(func(row): return row.key not in ["evac_toolbox","blueprint","plate_rubbing","medical_card"])
		if rows.is_empty():
			for _i in count: pending.pop_front()
			return
	if rows.any(func(row): return row.get("reserve",false)): c.game.sound.ui("move")
	# A single playable prop goes straight into custody. No panel, mouse
	# capture or default equip. Mixed deliveries retain their selection tray.
	if rows.size()==1 and not facility and rows[0].key in IMMEDIATE and not rows[0].get("stowed",false) and is_instance_valid(c.game.local_player) and c.game.local_player.inventory.equipped!=rows[0].key:
		for _i in count: pending.pop_front()
		if not is_instance_valid(grip):
			grip=preload("res://scripts/campaign/pickup_grip.gd").new()
			c.panel.get_parent().add_child(grip)
			if is_instance_valid(c.icon_hints): c.icon_hints.take_receipt=grip
		grip.offer(rows[0],item_title(rows[0]),Catalog.ui_icon(rows[0].key),now)
		grip.refresh(c,now)
		if is_instance_valid(pickup): pickup.hide()
		shown[rows[0].key]=true
		return
	var featured=first_primary(rows)
	var modal=str(first.get("key",""))=="journal" or not featured.is_empty()
	if modal:
		# Bound D2/D4 utterances get the existing caption lane; free-standing
		# conversations or unrelated captions must never be closed by loot.
		if not c.actions.talking.is_empty(): return
		var box=c.actions.textbox
		if is_instance_valid(box) and box.is_visible_in_tree() and serial!=int(box.identity): return
	for _i in count: pending.pop_front()
	if not modal:
		show_passive(rows,now)
		return
	current=first.duplicate(true)
	current["entries"]=rows
	for row in rows:
		shown[str(row.key)]=true
	selected_key=featured
	build()

func merge_rows(rows: Array) -> Array:
	var by_key={}
	for entry in rows:
		var key=str(entry.key)
		if by_key.has(key): by_key[key].count=int(by_key[key].count)+int(entry.get("count",1))
		else: by_key[key]=entry.duplicate(true)
	return by_key.values()

func first_primary(rows: Array) -> String:
	# The attendant has already placed the pack in our hands. Keep the
	# contents visible in the pickup rail without interrupting the line.
	if is_instance_valid(c.game.local_player) and c.game.local_player.inventory.equipped=="portable_power" and rows.any(func(row): return row.key=="portable_power" and int(row.get("caption_id",0))>0):
		return ""
	for key in IMMEDIATE:
		if shown.has(key): continue
		var player=c.game.local_player
		if is_instance_valid(player) and player.inventory.equipped==key: continue
		if rows.any(func(row):return str(row.key)==key and not row.get("facility",false) and not row.get("stowed",false)) and can_take(key): return key
	return ""

func can_take(key: String) -> bool:
	if not c.active or key not in TAKE_OUT: return false
	var p=c.game.local_player
	return is_instance_valid(p) and not p.downed and not p.hidden and not p.captured and p.inventory.amount(key,p)>0

func unobstructed() -> bool:
	if is_instance_valid(grip) and grip.visible: return false
	var p=c.game.local_player
	if c.panel.visible or c.game.ui_block or c.failure or c.paused or not c.actions.talking.is_empty() or not is_instance_valid(p) or p.downed or p.captured or p.hidden: return false
	var box=c.actions.textbox
	return not (is_instance_valid(pickup) and is_instance_valid(box) and box.is_visible_in_tree() and pickup.get_global_rect().intersects(box.get_global_rect()))

# A fast handoff or deposit can spend a prop before its receipt fades.
# Remove only the spent rows; the others keep the original deadline.
func retire_spent(previous: Dictionary,held: Dictionary):
	if recent.is_empty(): return
	var count=recent.size()
	for key in recent.keys():
		if int(previous.get(key,0))>0 and int(held.get(key,0))<=0: recent.erase(key)
	if count==recent.size(): return
	if recent.is_empty(): pickup.hide()
	else: draw_passive()

func show_passive(rows: Array,now: int):
	if now>=until: recent.clear()
	for entry in rows:
		var key=str(entry.key)
		var row: Dictionary=recent.get(key,entry.duplicate(true))
		if recent.has(key): row.count=int(row.get("count",0))+int(entry.get("count",1))
		recent[key]=row
	until=now+PASSIVE_MS
	draw_passive()
	pickup.modulate.a=1.

func draw_passive():
	if not is_instance_valid(pickup):
		pickup=PanelContainer.new(); pickup.name="PickupReceipt"; pickup.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var bg=receipt_surface(Color("0b1215e6"),FOUND,0)
		bg.set_border_width_all(0); bg.border_width_right=2
		bg.content_margin_left=10; bg.content_margin_right=10; bg.content_margin_top=6; bg.content_margin_bottom=6
		pickup.add_theme_stylebox_override("panel",bg)
		c.panel.get_parent().add_child(pickup)
		pickup.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		pickup.grow_horizontal=Control.GROW_DIRECTION_BEGIN; pickup.grow_vertical=Control.GROW_DIRECTION_END
		# At least nine 18 px characters beside the icon and the change.
		pickup.custom_minimum_size.x=272
		pickup.minimum_size_changed.connect(pickup.reset_size)
		pickup.offset_left=-pickup.custom_minimum_size.x-32; pickup.offset_right=-32; pickup.offset_top=416; pickup.offset_bottom=416
		pickup_stack=VBoxContainer.new(); pickup_stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pickup_stack.add_theme_constant_override("separation",4)
		pickup.add_child(pickup_stack)
	for child in pickup_stack.get_children():
		pickup_stack.remove_child(child); child.queue_free()
	var keys=recent.keys()
	var limit=5 if keys.has("wedge") and keys.has("portable_power") else 4
	for i in mini(limit,keys.size()):
		var entry: Dictionary=recent[keys[i]]
		var row=HBoxContainer.new(); row.name="Pickup_"+str(entry.key); row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",9)
		pickup_stack.add_child(row)
		row.add_child(item_icon(entry,34))
		var title=receipt_type(item_title(entry),18)
		title.custom_minimum_size.x=162
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		row.add_child(title)
		# This is the gain, not the live stock shown beside the H key.
		var amount=int(entry.get("count",1))
		row.accessibility_name=("从储备箱取回%s，增加 %d" if entry.get("reserve",false) else "获得%s，增加 %d")%[title.text,amount]
		var quantity=receipt_type("+%d"%amount,21,FOUND)
		quantity.name="Delta"
		quantity.add_theme_font_override("font",Registry.INDEX)
		quantity.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; row.add_child(quantity)
		if i==limit-1 and keys.size()>limit:
			pickup_stack.add_child(receipt_label("另 %s 种 · 背包可查"%(keys.size()-limit),14))
	pickup.reset_size()
	pickup.visible=unobstructed()

func show_journal():
	current={"key":"journal","count":1}; build()
static func description(key: String,view: Dictionary) -> String:
	if view.has("five_day") and STORY_DESCRIPTIONS.has(key):
		var f: Dictionary=view.five_day
		if key in ["blueprint","plate_rubbing"] and f.get("items",{}).get(key,false):
			var section=str(f.get("codes",{}).get("section",""))
			if not section.is_empty(): return "维护段 "+section+"\n"+STORY_DESCRIPTIONS[key]
		return STORY_DESCRIPTIONS[key]
	return DESCRIPTIONS.get(key,"可在背包中查看和使用，也可存入卫生间储备柜。")
func take_out(key: String):
	if c.modal_key!="item_intro" or not c.panel.visible: return
	if not current.get("entries",[current]).any(func(row): return str(row.key)==key and not row.get("facility",false)) or not can_take(key): return
	c.close_panel()
	c.campaign_inventory.equip(key)

func item_title(entry: Dictionary) -> String:
	var title=c.campaign_inventory.receipt_title(str(entry.key))
	var cargo=str(entry.get("cargo",""))
	if cargo.begins_with("civic:"): title=c.State.Civic.JOBS[cargo.trim_prefix("civic:")].parcel
	return title

func row_title(entry: Dictionary) -> String:
	return item_title(entry)+" ×"+str(entry.get("count",1))

func receipt_label(text: String,pt: int) -> Label:
	var label=c.label(text,pt)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

func item_icon(entry: Dictionary,extent: int) -> TextureRect:
	var icon=TextureRect.new(); icon.name="ItemIcon"
	var key=str(entry.key)
	icon.texture=c.campaign_inventory.item_icon(key) if entry.get("facility",false) else Catalog.ui_icon(key)
	icon.custom_minimum_size=Vector2(extent,extent)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR; icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return icon

static func receipt_surface(fill: Color, edge: Color, radius: int=6) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.bg_color=fill; style.border_color=edge
	style.set_border_width_all(1); style.set_corner_radius_all(radius)
	return style

func receipt_type(text: String,pt: int,ink: Color=Registry.INK) -> Label:
	var label=Label.new()
	Registry.type(label,Registry.BODY,pt,ink)
	label.text=text; label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func skin_receipt_controls(control: Button,choice: bool):
	var normal=receipt_surface(Color("#24272b") if choice else Color("#25282d"),Color("#3b4044"))
	normal.shadow_color=Color("#0a0c1080"); normal.shadow_size=2; normal.shadow_offset=Vector2(0,1)
	var hover=receipt_surface(Color("#30363b"),Color("#748087"))
	hover.shadow_color=normal.shadow_color; hover.shadow_size=3; hover.shadow_offset=Vector2(0,2)
	var selected=receipt_surface(Color("#342b2a"),Registry.RED)
	var pressed=receipt_surface(Color("#202329"),Color("#777e80"))
	if choice:
		# A held pointer can enter Button's pressed draw mode before the
		# release changes selected_key. Only the committed selection is warm.
		control.set_meta("receipt_idle_press",pressed)
		control.set_meta("receipt_selected_press",selected)
	else:
		# Move the button's text baseline by two pixels, never its hit rectangle.
		normal.content_margin_top=1; normal.content_margin_bottom=1
		hover.content_margin_top=1; hover.content_margin_bottom=1
		pressed.content_margin_top=5; pressed.content_margin_bottom=1
	var focus=receipt_surface(Color.TRANSPARENT,Color("#e0d7cb"))
	focus.set_border_width_all(2)
	control.add_theme_stylebox_override("normal",normal)
	control.add_theme_stylebox_override("hover",hover)
	control.add_theme_stylebox_override("pressed",pressed)
	control.add_theme_stylebox_override("hover_pressed",pressed)
	control.add_theme_stylebox_override("focus",focus)
	control.add_theme_stylebox_override("disabled",receipt_surface(Color("#1d2023"),Color("#363a41")))
	control.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if not choice:
		control.add_theme_font_override("font",Registry.BODY)
		control.add_theme_font_size_override("font_size",16)
		control.add_theme_color_override("font_color",Registry.INK)
		control.add_theme_color_override("font_hover_color",Color.WHITE)
		control.add_theme_color_override("font_focus_color",Color.WHITE)
		control.add_theme_color_override("font_pressed_color",Registry.INK)
		control.add_theme_color_override("font_disabled_color",Color("#909597"))

func press_item_visual(icon: TextureRect,held_down: bool):
	if icon.has_meta("receipt_press"):
		var previous=icon.get_meta("receipt_press") as Tween
		if is_instance_valid(previous): previous.kill()
	icon.pivot_offset=icon.size*.5
	var pulse=icon.create_tween()
	pulse.set_trans(Tween.TRANS_CUBIC); pulse.set_ease(Tween.EASE_OUT)
	pulse.tween_property(icon,"scale",Vector2(.94,.94) if held_down else Vector2.ONE,.075 if held_down else .13)
	icon.set_meta("receipt_press",pulse)

func tile(entry: Dictionary,compact: bool) -> Button:
	var key=str(entry.key); var control=Button.new(); control.name="ReceiptItem_"+key; control.toggle_mode=true
	control.custom_minimum_size=Vector2(88,90 if compact else 112); control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	control.tooltip_text=row_title(entry)
	skin_receipt_controls(control,true)

	var icon=item_icon(entry,0); control.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left=8; icon.offset_right=-8; icon.offset_top=3; icon.offset_bottom=-30
	control.button_down.connect(press_item_visual.bind(icon,true))
	control.button_up.connect(press_item_visual.bind(icon,false))

	# Quantities have their own lane and never participate in name wrapping.
	var count=receipt_type("×"+str(int(entry.get("count",1))),14)
	count.name="ItemQuantity"; count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var chip=receipt_surface(Color("#171a1e"),Color("#3b4044"),4)
	chip.content_margin_left=5; chip.content_margin_right=5
	count.add_theme_stylebox_override("normal",chip)
	count.custom_minimum_size=Vector2(32,23)
	var badges=HBoxContainer.new(); badges.name="QuantityLane"; badges.mouse_filter=Control.MOUSE_FILTER_IGNORE
	badges.alignment=BoxContainer.ALIGNMENT_END
	control.add_child(badges); badges.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	badges.offset_left=8; badges.offset_right=-8; badges.offset_top=8; badges.offset_bottom=31
	badges.add_child(count)

	var label=receipt_type("检修机器狗" if key=="spiderbot" else item_title(entry),16)
	label.name="ItemName"; label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.clip_text=true; label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	control.add_child(label); label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.anchor_top=1; label.offset_top=-32; label.offset_bottom=-5; label.offset_left=7; label.offset_right=-7
	control.pressed.connect(select_item.bind(key))
	tiles[key]=control
	return control

func receipt_stack(name: String) -> VBoxContainer:
	var stack=VBoxContainer.new(); stack.name=name; stack.add_theme_constant_override("separation",10)
	c.panel_body.add_child(stack)
	# The receipt-specific surface must never survive into another modal.
	var panel: PanelContainer=c.panel
	var prior=panel.get_theme_stylebox("panel")
	var surface=receipt_surface(Color("#191c20f8"),Color("#3d3f42"),8)
	surface.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel",surface)
	stack.tree_exiting.connect(func():
		if is_instance_valid(panel) and panel.get_theme_stylebox("panel")==surface: panel.add_theme_stylebox_override("panel",prior)
	)
	return stack

func grouped_receipt(rows: Array) -> VBoxContainer:
	var stack=receipt_stack("GroupedReceipt")
	c.panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var header=HBoxContainer.new(); header.name="ReceiptHeader"; stack.add_child(header)
	var title=receipt_type("领取物品",23); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var types=receipt_type("%s 种"%rows.size(),14,Registry.MUTED)
	types.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; header.add_child(types)
	# Only the items can scroll. Keep the header and actions in the outer stack.
	var list=ScrollContainer.new(); list.name="ReceiptList"; list.follow_focus=true
	list.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_vertical=Control.SIZE_EXPAND_FILL; stack.add_child(list)
	# Five tools fit one row. Balance larger deliveries (six becomes 3 + 3).
	var lines=ceili(rows.size()/5.0)
	receipt_grid=GridContainer.new(); receipt_grid.name="ReceiptItems"
	receipt_grid.columns=ceili(float(rows.size())/lines)
	receipt_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	receipt_grid.add_theme_constant_override("h_separation",8); receipt_grid.add_theme_constant_override("v_separation",8)
	list.add_child(receipt_grid)
	for entry in rows: receipt_grid.add_child(tile(entry,lines>1))
	return stack

func select_item(key: String):
	selected_key=key
	for item in tiles:
		var card: Button=tiles[item]
		var selected=item==key
		card.set_pressed_no_signal(selected)
		var surface: StyleBox=card.get_meta("receipt_selected_press" if selected else "receipt_idle_press")
		card.add_theme_stylebox_override("pressed",surface)
		card.add_theme_stylebox_override("hover_pressed",surface)
	if is_instance_valid(equip):
		equip.name="TakeOut_"+key
		equip.disabled=not can_take(key)
		equip.focus_neighbor_top=equip.get_path_to(tiles[key]) if tiles.has(key) else NodePath()
		link_receipt_focus(receipt_dismiss)

func link_receipt_focus(close: Button):
	# Tab remains the campaign phone shortcut; use deliberate directional GUI focus.
	close.focus_neighbor_left=close.get_path_to(equip if not equip.disabled else receipt_bag)
	close.focus_neighbor_top=close.get_path_to(tiles[selected_key]) if tiles.has(selected_key) else NodePath()
	equip.focus_neighbor_right=equip.get_path_to(close)
	equip.focus_neighbor_left=equip.get_path_to(receipt_bag)
	receipt_bag.focus_neighbor_right=receipt_bag.get_path_to(equip if not equip.disabled else close)
	receipt_bag.focus_neighbor_top=receipt_bag.get_path_to(tiles[selected_key]) if tiles.has(selected_key) else NodePath()
	if tiles.is_empty(): return
	var items=tiles.values()
	var columns=receipt_grid.columns
	for index in items.size():
		var button: Button=items[index]
		if index%columns>0: button.focus_neighbor_left=button.get_path_to(items[index-1])
		if index%columns<columns-1 and index+1<items.size(): button.focus_neighbor_right=button.get_path_to(items[index+1])
		if index>=columns: button.focus_neighbor_top=button.get_path_to(items[index-columns])
		button.focus_neighbor_bottom=button.get_path_to(items[index+columns] if index+columns<items.size() else close if equip.disabled else equip)

func receipt_button(id: StringName,title: String,submit: Callable) -> Button:
	var button=Button.new()
	skin_receipt_controls(button,false)
	button.custom_minimum_size=Vector2(136,44)
	if Action.bind(button,id,title): Action.show_title(button)
	else: button.text=title
	button.pressed.connect(submit)
	return button

func add_receipt_actions(stack: VBoxContainer):
	var actions=HBoxContainer.new(); actions.name="ReceiptActions"; actions.add_theme_constant_override("separation",8); stack.add_child(actions)
	receipt_bag=receipt_button(&"bag","打开背包",func(): c.handbook.open("inventory"))
	receipt_bag.name="ReceiptOpenBackpack"
	var space=Control.new(); space.mouse_filter=Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	equip=receipt_button(&"equip","拿在手里",func(): take_out(selected_key))
	receipt_dismiss=receipt_button(&"bag","收进背包",c.close_panel)
	receipt_dismiss.name="ItemIntroDismiss"
	actions.add_child(receipt_bag); actions.add_child(space)
	actions.add_child(equip); actions.add_child(receipt_dismiss)

func build():
	if current.is_empty() or c.actions.mandatory(): return
	if is_instance_valid(pickup): pickup.hide()
	c.actions.finish(); c.handbook.phone.reset_layout(); c.clear_panel()
	c.modal_key="item_intro"; c.ui.show(); c.panel.show(); c.game.ui_block=true; c.game.pointer.suspend()
	var rows=current.get("entries",[current])
	var journal=str(current.key)=="journal"
	var stack: VBoxContainer=c.panel_body
	tiles={}; receipt_grid=null; equip=null; receipt_bag=null; receipt_dismiss=null
	if journal:
		var book=Register.new()
		book.install(c)
		return
	if rows.size()==1:
		stack=receipt_stack("SingleReceipt")
		var entry: Dictionary=rows[0]
		var row=HBoxContainer.new(); row.name="ReceiptSingle"; row.add_theme_constant_override("separation",14); stack.add_child(row)
		row.add_child(item_icon(entry,76))
		var lines=VBoxContainer.new(); lines.size_flags_vertical=Control.SIZE_SHRINK_CENTER; lines.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(lines)
		var title=receipt_type(row_title(entry),22)
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; lines.add_child(title)
		if str(entry.key)=="well_bypass": lines.add_child(receipt_type("核对铭牌上的 BP 编号。",16,Registry.MUTED))
	else:
		stack=grouped_receipt(rows)
	add_receipt_actions(stack)
	var close=receipt_dismiss
	select_item(selected_key if not selected_key.is_empty() else str(rows[0].key))
	focus_receipt.call_deferred(close)
	var scroll=c.panel_body.get_parent() as ScrollContainer
	scroll.set_deferred("scroll_vertical",0)
	# The caption continues to belong to the original textbox; keep the
	# receipt stable while its controls first settle, and never restart audio.
	layout_receipt(close)
	close.item_rect_changed.connect(layout_receipt.bind(close),CONNECT_DEFERRED)
	if visible_caption_id()>0: c.actions.layout_receipt_caption()

func focus_receipt(dismiss: Button):
	if is_instance_valid(dismiss) and dismiss.is_visible_in_tree() and not dismiss.is_queued_for_deletion() and c.modal_key=="item_intro":
		dismiss.grab_focus()

func layout_receipt(dismiss: Button):
	if not is_instance_valid(c) or c.is_queued_for_deletion() or not is_instance_valid(dismiss) or dismiss.is_queued_for_deletion() or c.modal_key!="item_intro" or not dismiss.is_visible_in_tree(): return
	var panel=c.panel; var body=c.panel_body
	if not panel.is_ancestor_of(body) or not body.is_ancestor_of(dismiss): return
	var scroll=body.get_parent() as ScrollContainer
	var margin=scroll.get_parent() as MarginContainer
	if margin==null: return
	var screen=panel.get_parent().size
	var width=minf(728,screen.x-48)
	var chrome=panel.get_theme_stylebox("panel").get_minimum_size().y+margin.get_theme_constant("margin_top")+margin.get_theme_constant("margin_bottom")
	# The list contributes no minimum height to the stack. Give it its natural
	# height up to the caption-safe limit; only the grid yields space there.
	var content_height=body.get_combined_minimum_size().y
	if is_instance_valid(receipt_grid): content_height+=receipt_grid.get_combined_minimum_size().y
	var height=clampf(content_height+chrome,166,350)
	var bound=visible_caption_id()>0
	panel.size=Vector2(width,height)
	panel.position=Vector2((screen.x-width)*.5,66) if bound else Vector2(44,maxf(140,screen.y-height-138))
