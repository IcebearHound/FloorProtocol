extends RefCounted
const Action=preload("res://scripts/action_ui.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const POWER_LIMIT=600.
const POWER_PER_CELL=90.
const Slot=preload("res://scripts/campaign/inventory_slot.gd")
const QuietHud=preload("res://scripts/campaign/quiet_hud.gd")
var c
var selected=0
var slots: HBoxContainer
var buttons=[]
var order=[]
var quick=[]
var settings=ConfigFile.new()
var cached_contents={}
var context="layout"
var bag_buttons=[]
var quick_buttons=[]
var icon_cache={}
var cached_phone_task=""
var layout_path="user://inventory-layout.cfg"
var initialized=false
var quiet_hud: RefCounted
var quiet_layout=false
var belt: Control
const Priority=preload("res://scripts/campaign/house_priority.gd")
const Sections=preload("res://scripts/campaign/pack_dividers.gd")
var prior:Dictionary={}
var unsaved=false
func setup(chapter,screen: Control):
	c=chapter; settings.load(layout_path)
	context="layout" if c.active else "facility"
	order=Array(settings.get_value(context,"bag",[])).duplicate(); quick=Array(settings.get_value(context,"quick",[])).duplicate(); quick.resize(6)
	if not settings.has_section_key(context,"quick"): quick[0]="phone"
	for i in range(6):
		if not quick[i] is String: quick[i]=""
	order=order.filter(func(x): return x is String)
	slots=HBoxContainer.new(); slots.position=Vector2(908,782); slots.add_theme_constant_override("separation",6); screen.add_child(slots)
	belt=preload("res://scripts/campaign/field_belt.gd").new()
	belt.mount(screen)
	for i in range(6):
		var b=make_slot("",0,i,"quick",Vector2(72,72)); b.mouse_filter=Control.MOUSE_FILTER_IGNORE; slots.add_child(b); buttons.append(b)
func contents() -> Dictionary:
	if c.active:
		var stock=Catalog.contents(c.public,c.game.multiplayer.get_unique_id())
		# An opened bank lives on the phone, not in the unopened stock.
		# Match the actual equip check, including the last charge in progress.
		var player=c.game.local_player
		if is_instance_valid(player):
			var count=player.inventory.amount("powerbank",player)
			if count>0: stock.powerbank=count
			else: stock.erase("powerbank")
		if not c.phone_power.dropped(): stock.phone=1
		if Priority.issued(c.public.get("five_day",{})): stock.brass_seal=1
		return stock
	var out={}; var p=c.game.local_player
	if is_instance_valid(p):
		for key in p.inventory.ORDER:
			if p.inventory.amount(key,p)>0: out[key]=p.inventory.amount(key,p)
	return out
func item_title(key: String) -> String:
	if key=="powerbank":
		var player=c.game.local_player
		if not is_instance_valid(player): return "充电宝"
		var uses=c.phone_power.remaining_uses(player)
		return "充电宝 · 可充 %d 次"%uses if uses>0 else "充电宝 · 本次用完"
	if c.active and key=="parcel" and str(c.public.get("cargo",{}).get("item","")).begins_with("civic:"):
		return c.State.Civic.JOBS[str(c.public.cargo.item).trim_prefix("civic:")].parcel
	return Catalog.title(key) if c.active else preload("res://scripts/inventory.gd").NAMES.get(key,Catalog.title(key))
func receipt_title(key: String) -> String:
	return item_title(key)
func handling_left() -> float:
	if not c.active or c.nutrition_cooldowns.is_empty(): return 0.
	var end=c.nutrition_cooldowns.get(c.game.multiplayer.get_unique_id(),0.)
	return maxf(0.,float(end)-float(c.public.total_time))

func has_inventory_use(key: String,after_handling: bool=false) -> bool:
	if not c.active:
		# Drop has its own button and G. Secondary fire must never strand
		# the mission case when a player means to examine it.
		if key=="case": return false
		var player=c.game.local_player
		if not is_instance_valid(player): return false
		if key=="terminal": return player.battery>0.
		if key=="tool": return player.role==1 or player.battery<100.
		if c.game.guidance.campaign_facility():
			if key=="aid": return preload("res://scripts/campaign/facility_care.gd").needed(player)
			if key=="battery": return player.battery<=85
			if key=="lure": return c.game.state.noise_at<=0 and not c.game.state.noise_active
			if key=="detector": return player.emf_until<=0 and player.battery>=5
		return true
	# For hands-only equipment, the old Use path merely printed a sentence.
	# Keep all actual Use/equip entry points; surface the actual action here.
	if key=="paper_map": return not c.handbook.phone.needs_phone("map")
	if key in ["phone","blueprint","flashlight","powerbank","drone","drone_cell"]: return true
	if c.public.get("stage","")!="home": return false
	var p=c.game.local_player
	if not is_instance_valid(p) or p.downed or c.Household.carrying(c.public,p.peer_id): return false
	# The server's timer survives an interrupted pour. The local bottle
	# mesh can disappear early or linger until the next drawn frame.
	if not after_handling and handling_left()>0: return false
	if key=="rattle": return true
	if Catalog.Food.DEFINITIONS.has(key):
		return c.Nutrition.useful(c.public.get("nutrition",{}).get(str(p.peer_id),{}),key)
	if key=="battery": return float(c.public.power)<POWER_LIMIT
	return Catalog.DEFINITIONS.get(key,{}).has("heal") and p.health<p.max_health()
func use_places_in_hand(key: String) -> bool:
	# These use buttons already draw or stow the prop. Opening an app,
	# unlike drawing the handset, is a distinct action.
	return key in ["flashlight","powerbank","rattle"] or not c.active and key=="fuse"
func notes_caption(key: String) -> String:
	if c.active:
		if key=="brass_seal": return "全队共用一枚"
		var spec=Catalog.DEFINITIONS.get(key,{})
		if spec.has("heal"): return "每份    生命 +%d"%spec.heal
		if Catalog.Food.DEFINITIONS.has(key):
			var facts=[]
			if spec.hunger>0: facts.append("饱食 +%d"%spec.hunger)
			if spec.hydration>0: facts.append("水分 +%d"%spec.hydration)
			if spec.has("boost"): facts.append("回体加速 %d 秒"%spec.boost)
			return "    ".join(facts)
		if key=="battery": return "每节    备用电 +%d"%POWER_PER_CELL
		if key=="phone" and not cached_phone_task.is_empty(): return "待办事项"
		if key=="powerbank": return "随身电源"
	return "使用方法"

func inventory_notes(key: String) -> String:
	if not c.active:
		if key=="battery": return "为监控终端补充 45% 电量。电量高于 85% 时保留电池。"
		if key=="terminal": return "打开值守台查看监控与雷达。安保室的固定终端不耗随身电量。"
		if key=="aid": return "H  快速包扎 · 恢复 40 生命，降低 40 身份暴露。没有急救包时，按 H 追踪急救站。"
		return preload("res://scripts/inventory.gd").DESCRIPTIONS.get(key,"")
	if key=="brass_seal": return Priority.seal_notes(c.public.five_day)
	if key=="phone": return cached_phone_task.trim_prefix("手机任务 · ") if not cached_phone_task.is_empty() else "按 Tab 查看消息、任务和地图。"
	if key=="powerbank":
		var left=item_title(key).trim_prefix("充电宝 · ")
		if c.phone_power.state().get("source","")=="bank": return left+"\n正在给手机充电。"
		if c.phone_power.docked(): return left+"\n手机留在了底座上。"
		if c.phone_power.level()>=99.9: return left+"\n手机已充满。"
		return left+"\n拿在手里，按 E 给手机充电。"
	if key=="hatch_bar" and preload("res://scripts/campaign/second_handle.gd").collected(c.public):
		return "把横杆压进亮起的销座。插销时会戴上东门的护腕，皮子厚的那面朝外。"
	if key=="rattle": return "空瓶里装了两颗螺母。先绕过墙角，再朝别处扔；趁追来的人循声转头，蹲下走。"
	if Catalog.DEFINITIONS.get(key,{}).has("heal"): return "受伤后在背包里双击或按 E 使用。生命已满时，留给下次。"
	if Catalog.Food.DEFINITIONS.has(key):
		var recovery="饱食和水分都达到 %d 点时，\n每秒恢复 %s 点生命。"%[c.Nutrition.RECOVERY_THRESHOLD,c.Nutrition.RECOVERY_HP_PER_SECOND]
		var action="在背包里双击或按 E "
		if key=="water": return action+"喝一瓶。身上没有响瓶时，会用空瓶做一个。\n"+recovery
		if key=="energy_drink":
			return action+"饮用。%d 秒内体力恢复加快 %d%%，效果结束后才能再喝。\n饥饿或缺水仍会限制体力上限。"%[Catalog.Food.DEFINITIONS[key].boost,Catalog.Food.RECOVERY_BONUS]
		if key=="energy_bar":
			return action+"吃一根。%d 秒内体力恢复加快 %d%%。已有加速时只补饱食，不延长倒计时。"%[Catalog.Food.DEFINITIONS[key].boost,Catalog.Food.RECOVERY_BONUS]
		if key=="compressed_biscuit": return action+"食用。不补水，长途出门记得带水。\n"+recovery
		if key in Catalog.Food.CANS: return action+"饮用，最多补到 100 点。\n"+recovery
		return action+("喝汤" if key=="food" else "食用")+"，最多补到 100 点。\n"+recovery
	if key.ends_with("_key"): return "住户交付的房门钥匙。前往对应房门使用，完成屋内委托后返回交接。"
	var cargo=str(c.public.get("cargo",{}).get("item",""))
	if key=="parcel" and cargo.begins_with("civic:"):
		return c.State.Civic.label(c.public,cargo.trim_prefix("civic:"))+"。\n按 G 放下，队友按 E 接手。"
	return load("res://scripts/campaign/item_introduction.gd").description(key,c.public)
func item_icon(key: String) -> Texture2D:
	var cache_key=context+":"+key
	if icon_cache.has(cache_key): return icon_cache[cache_key]
	var field=Catalog.Icons.field_texture(key)
	if field!=null:
		icon_cache[cache_key]=field; return field
	var survival=Catalog.survival_icon(key)
	if survival!=null:
		icon_cache[cache_key]=survival; return survival
	var path="res://assets/ui/items/"+key+".png"
	icon_cache[cache_key]=load(path) if not c.active and ResourceLoader.exists(path) else Catalog.icon(key)
	return icon_cache[cache_key]
func use(key: String):
	if key in ["drone","drone_cell"] and c.active: c.handbook.open("drone"); return
	if not c.active and not has_inventory_use(key): return
	if key=="phone": c.handbook.phone.select_phone(); return
	if key=="paper_map" and c.active and has_inventory_use(key):
		c.handbook.open("map"); return
	if key=="rattle" and c.active:
		var holder=c.game.local_player
		if not is_instance_valid(holder): return
		if c.panel.visible: equip("none" if holder.inventory.equipped==key else key)
		elif holder.inventory.equipped!=key: equip(key)
		else: c.request("five_cast")
		return
	if key=="blueprint" and c.active:
		var reader=c.game.local_player
		if not c.failure and not c.paused and is_instance_valid(reader) and not reader.downed and not reader.captured and not reader.hidden and not reader.traversing and reader.inventory.amount(key,reader)>0:
			c.five_day.underground.open_archive()
		return
	if key in ["flashlight","powerbank"]:
		var p=c.game.local_player
		if not is_instance_valid(p) or p.inventory.amount(key,p)<=0: return
		# Both handhelds share the physical equip path. Taking out a light
		# during a blackout must return movement just like taking out a tool.
		equip("none" if p.inventory.equipped==key else key)
		return
	if c.active: c.request("use_item",key)
	else: c.phone_facility.use_item(key)
# Numbered shortcuts can open apps. A deliberate bag draw only changes
# the held prop, even for the phone, drone, or an already held flashlight.
func take_in_hand(key: String):
	equip(key,true)

func equip(key: String,hand_only: bool=false):
	if not hand_only and key=="drone" and c.active: use(key); return
	var p=c.game.local_player
	if not is_instance_valid(p) or (key!="none" and p.inventory.amount(key,p)<=0): return
	if key=="phone":
		if not hand_only: c.handbook.phone.select_phone(); return
		if c.phone_power.away_from_dock():
			c.message("手机在充电座上，请靠近后再拿起。")
			return
		if c.phone_power.docked(): c.phone_power.request("pickup")
		c.handbook.phone.return_gear=""
	else: c.handbook.phone.stow_for_item(key)
	if c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="inventory": c.close_panel()
	if c.active: c.request("equip_item",key)
	else: c.game.request_action("inventory_equip",key)
func play(key: String):
	c.game.sound.ui(key,&"inventory")
func inventory_ready() -> bool:
	if c.game.phase!="playing" or not is_instance_valid(c.game.local_player): return false
	# A guest can receive the chapter before its identity-to-bag snapshot.
	# That temporary empty view is not an authoritative loss of ownership.
	if c.active and c.public.has("physical_items"):
		return c.public.physical_items.get("members",{}).has(str(c.game.multiplayer.get_unique_id()))
	return not c.active or not c.public.is_empty()
func organized() -> Array:
	# Stable within each cloth divider. Leave intentional shortcut order alone.
	var groups=[[],[],[],[],[]]
	for key in order:
		if key!="": groups[Sections.section(key)].append(key)
	var result=[]
	for row in groups: result.append_array(row)
	return result

func can_receive() -> bool:
	return order.size()<60 or order.has("")

func can_undo() -> bool:
	return not prior.is_empty() and prior.boot==c.boot_generation and prior.section==context and prior.after==order and prior.belt==quick

func arrange() -> bool:
	if not inventory_ready() or contents()!=cached_contents: return false
	if can_undo():
		order=prior.before
		prior={}
	else:
		var next=organized()
		if next==order: return false
		prior={"before":order.duplicate(),"after":next.duplicate(),"belt":quick.duplicate(),"section":context,"boot":c.boot_generation}
		order=next
	refresh_slots()
	save_layout()
	play("move")
	return true

func reconcile(refresh: bool=true):
	if not inventory_ready(): return
	var next_context="layout" if c.active else "facility"
	if context!=next_context:
		if initialized: save_layout()
		context=next_context
		order=Array(settings.get_value(context,"bag",[])).duplicate(); quick=Array(settings.get_value(context,"quick",[])).duplicate(); quick.resize(6)
		if not settings.has_section_key(context,"quick"): quick[0]="phone"
	var held=contents()
	order.resize(mini(order.size(),60))
	# Both arrays partition the same owned stacks. Migrate old shortcut copies
	# by preserving the quick slot and clearing its former backpack duplicate.
	# The shared socket key has a fixed pocket, outside the 60 personal
	# spaces. Never write a second, movable copy into the saved layout.
	var seen=["brass_seal"]
	for list in [quick,order]:
		for i in range(list.size()):
			if not list[i] is String or list[i] not in held or list[i] in seen: list[i]=""
			elif not list[i].is_empty(): seen.append(list[i])
	# Place a newly received original once. A later manual move, including
	# stowing it in the bag, survives refreshes and loading the saved layout.
	if c.active and "blueprint" in held and "blueprint" not in seen:
		var previous=quick[0]
		quick[0]="blueprint"
		seen.append("blueprint")
		if previous!="":
			var spare=quick.find("")
			if spare>=0: quick[spare]=previous
			else: seen.erase(previous) # Let the normal bag pass place it.
	for key in held:
		if key in seen: continue
		var empty=order.find("")
		if empty>=0: order[empty]=key
		else: order.append(key)
	if initialized and c.active: c.item_intro.retire_spent(cached_contents,held)
	cached_contents=held; initialized=true
	if not can_undo(): prior={}
	if refresh: refresh_slots()
	save_layout()
func save_layout():
	if not initialized: return
	# Keep an independent last-written snapshot: drag, sort and transfer
	# mutate the lists in place. Merely opening the bag should not write.
	if not unsaved and settings.get_value(context,"bag",[])==order and settings.get_value(context,"quick",[])==quick: return
	settings.set_value(context,"bag",order.duplicate()); settings.set_value(context,"quick",quick.duplicate())
	unsaved=settings.save(layout_path)!=OK
	if unsaved:
		push_warning("背包布局未写入，将在下次整理时重试。")
func assign(kind: String,index: int,data: Dictionary):
	var item=str(data.get("item",""))
	if item not in contents() or kind not in ["quick","bag"] or index<0 or index>=(6 if kind=="quick" else 60): return
	var source_kind=str(data.get("kind","quick" if item in quick else "bag"))
	if source_kind not in ["quick","bag"]: return
	var source=quick if source_kind=="quick" else order
	var source_index=int(data.get("index",source.find(item)))
	if source_index<0 or source_index>=source.size() or source[source_index]!=item: return
	if source_kind==kind and source_index==index: return
	var destination=quick if kind=="quick" else order
	while destination.size()<=index: destination.append("")
	var old=destination[index]; destination[index]=item; source[source_index]=old
	prior={}
	refresh_slots(); save_layout(); play("move")
func return_to_bag(index: int):
	if index<0 or index>=quick.size() or quick[index].is_empty(): return
	var empty=order.find("")
	if empty<0: empty=order.size()
	assign("bag",empty,{"item":quick[index],"kind":"quick","index":index})
func quick_transfer(kind: String,index: int):
	if kind=="quick":
		return_to_bag(index); return
	if kind!="bag" or index<0 or index>=order.size() or order[index].is_empty(): return
	var empty=quick.find("")
	if empty<0:
		c.message("快捷栏已满，请先腾出一个格子。")
		return
	assign("quick",empty,{"item":order[index],"kind":"bag","index":index})
func phone_task_reminder() -> String:
	if not c.active or not c.five_day.enabled(): return ""
	var tasks=[]
	for task in c.State.FiveDay.current(c.public).get("tasks",[]):
		if task.station in c.five_day.phone.STATIONS and c.State.FiveDay.available(c.public,task):
			tasks.append(c.State.FiveDay.find_task(c.public,str(task.id)))
	if tasks.is_empty(): return ""
	var hint="手机任务 · "+str(tasks[0].title)
	if tasks.size()>1: hint+="\n另有 %s 项手机任务"%(tasks.size()-1)
	return hint
func refresh_slots():
	cached_phone_task=phone_task_reminder()
	for list in [buttons,bag_buttons,quick_buttons]:
		for b in list:
			if not is_instance_valid(b): continue
			var items=quick if b.kind=="quick" else order
			var item=items[b.slot_index] if b.slot_index<items.size() else ""
			set_slot(b,item,int(cached_contents.get(item,0)),b.slot_index,b.kind)
			if b.kind=="bag": b.visible=b.slot_index<maxi(18 if b.pocket else 24,ceili(order.size()/6.0)*6)
	if not bag_buttons.is_empty() and is_instance_valid(c.handbook.phone.dividers):
		c.handbook.phone.dividers.apply(self)
		if is_instance_valid(c.handbook.phone.pack_lid): c.handbook.phone.pack_lid.reflect()
func make_slot(item: String,count: int,index: int,kind: String,dimensions: Vector2,lined:=false) -> Button:
	var b=Slot.new(); b.inventory=self; b.item=item; b.slot_index=index; b.kind=kind; b.custom_minimum_size=dimensions
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if kind=="quick": b.keycap(index)
	for spec in [["normal","normal"],["hover","hover"],["pressed","selected"],["focus","focus"],["disabled","normal"]]:
		b.add_theme_stylebox_override(spec[0],preload("res://scripts/campaign/inventory_skin.gd").slot(spec[1]))
	b.add_theme_font_size_override("font_size",13); b.add_theme_color_override("font_color",Color("cec8bf"))
	if lined: b.line_pocket()
	set_slot(b,item,count,index,kind)
	return b
func set_slot(b: Button,item: String,count: int,index: int,kind: String):
	var reminder=cached_phone_task if item=="phone" else ""
	var use_hint=not item.is_empty() and has_inventory_use(item)
	var signature=[context,item,count,index,kind,reminder,use_hint]
	if b.get_meta("slot_content",[])==signature and b.item==item: return
	b.set_meta("slot_content",signature)
	b.item=item; b.show_item(null if item.is_empty() else item_icon(item),count)
	b.show_task_reminder(reminder)
	b.tooltip_text="" if item.is_empty() else item_title(item)
	if b.pocket and kind=="bag" and item:
		b.tooltip_text+="  ·  单击选中"
		b.tooltip_text+="  ·  双击、E 或右键使用，T 拿取" if use_hint else "  ·  E 或 T 拿取"
	elif use_hint: b.tooltip_text+="  ·  右键使用"
	if kind=="quick" and not item.is_empty(): b.tooltip_text+="  ·  "+str(index+1)
	if not reminder.is_empty(): b.tooltip_text+="\n"+reminder
	if b.pocket:
		# The grid already labels each stack. Do not pop a second label over
		# the old focus when a number shortcut swaps two slots.
		b.accessibility_name=b.tooltip_text if item else ("空背包格" if kind=="bag" else "空快捷格 "+str(index+1))
		if kind=="quick" and item: b.accessibility_name+="  ·  收回背包"
		b.tooltip_text=""
	elif kind=="bag":
		Action.describe(b,b.tooltip_text if not item.is_empty() else "空背包格")
	elif kind=="quick" and b not in buttons:
		Action.describe(b,b.tooltip_text+"  ·  收回背包" if not item.is_empty() else "空快捷格 "+str(index+1))
func allows_food_right_click(item: String) -> bool:
	return c.active and c.game.phase=="playing" and c.public.get("stage","")=="home" and Catalog.Food.DEFINITIONS.has(item)
func bind_pocket(event: InputEventKey) -> bool:
	if c.modal_key!="handbook" or c.handbook.page!="inventory" or not c.panel.visible: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if not event.pressed or code<KEY_1 or code>KEY_6 or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed: return false
	if event.echo or c.get_viewport().gui_is_dragging() or c.handbook.phone.inventory_inspection.enlarged: return true
	var item=c.handbook.phone.selected_item
	if item.is_empty(): return true
	var dest=code-KEY_1
	# Reuse drag's ownership validation, atomic swap and persistent layout.
	assign("quick",dest,{"item":item})
	c.handbook.phone.refresh_inventory_detail()
	return true

func bag_input(event:InputEvent) -> bool:
	if c.modal_key!="handbook" or c.handbook.page!="inventory" or not c.panel.visible: return false
	if drop_selection(event): return true
	var toolbar=c.handbook.phone.pack_lid
	return is_instance_valid(toolbar) and toolbar.key_input(event)

func drop_selection(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo or not event.pressed or event.alt_pressed or event.is_command_or_control_pressed(): return false
	if (event.physical_keycode if event.physical_keycode else event.keycode)!=KEY_G: return false
	return drop_selected()

func can_drop(item: String) -> bool:
	if item=="brass_seal": return false
	if item not in ["phone","powerbank"]: return true
	var linked=c.phone_power.state().get("source","")=="bank"
	if item=="phone": return c.phone_power.carried() and not linked
	var p=c.game.local_player
	return not linked or (is_instance_valid(p) and p.inventory.amount(item,p)>1)

func drop_selected() -> bool:
	if c.modal_key!="handbook" or c.handbook.page!="inventory" or not c.panel.visible: return false
	var view=c.get_viewport()
	if view.gui_get_focus_owner() is LineEdit: return false
	var phone=c.handbook.phone
	if view.gui_is_dragging() or phone.inventory_inspection.enlarged: return true
	var item=phone.selected_item
	if can_drop(item) and contents().has(item): c.game.ground.send("ground_bag",item)
	return true

func input(event: InputEvent) -> bool:
	var night=not c.active and c.game.guidance.campaign_facility()
	if (c.active or night) and is_instance_valid(belt):
		if night and event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==KEY_N:
			return belt.advance(self,1,1.,Time.get_ticks_msec())
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return belt.turn(self,event,Time.get_ticks_msec()) or night
		if night and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.has_meta(&"field_pad"):
			var carrier=c.game.local_player
			if carrier.inventory.equipped=="tapes" and belt.allowed(c,carrier):
				use("tapes")
				return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and not c.game.ui_block and c.game.pointer.gameplay() and is_instance_valid(c.game.local_player):
		var held=c.game.local_player.inventory.equipped
		if held!="none" and held!="phone" and c.game.local_player.inventory.available(held,c.game.local_player):
			if night and not belt.allowed(c,c.game.local_player): return true
			use(held); return true
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if bind_pocket(event): return true
	if c.game.ui_block and not (c.modal_key=="handbook" and c.handbook.page not in ["inventory","fridge","setup","lock"] and not c.get_viewport().gui_get_focus_owner() is LineEdit and code>=KEY_1 and code<=KEY_6): return false
	if code>=KEY_1 and code<=KEY_6:
		selected=code-KEY_1
		if quiet_layout: quiet_hud.reveal(Time.get_ticks_msec())
		c.game.sound.ui("tab")
		equip("none" if quick[selected].is_empty() else quick[selected])
		return true
	if code==KEY_T:
		var key=use_target(c.game.local_player.inventory.equipped)
		if not key.is_empty() and key!="powerbank": use(key)
		return true
	return false
func tick():
	if not inventory_ready():
		slots.hide()
		if is_instance_valid(belt): belt.cancel()
		return
	if contents()!=cached_contents or context!=("layout" if c.active else "facility"): reconcile()
	elif phone_task_reminder()!=cached_phone_task: refresh_slots()
	if is_instance_valid(belt) and belt.visible: belt.tick(self,Time.get_ticks_msec())
	slots.visible=c.camera_install.key.is_empty() and not c.panel.visible and c.actions.talking.is_empty() and not c.rides.riders.has(c.game.local_player.peer_id)
	if quiet_layout!=c.enabled:
		quiet_layout=c.enabled
		if quiet_layout:
			if quiet_hud==null: quiet_hud=QuietHud.new()
			quiet_hud.install(slots,buttons,c.handbook.quickbar)
		else: quiet_hud.uninstall(slots,buttons,c.handbook.quickbar)
	var held_key=c.game.local_player.inventory.equipped
	var held_slot=quick.find(held_key)
	if held_slot>=0: selected=held_slot
	for list in [buttons,quick_buttons]:
		for b in list:
			if not is_instance_valid(b): continue
			var i=b.slot_index
			set_slot(b,quick[i],int(cached_contents.get(quick[i],0)),i,"quick")
			var active=i==held_slot and not quick[i].is_empty()
			if not b.has_meta("selected") or b.get_meta("selected")!=active:
				b.set_meta("selected",active)
				if b.pocket:
					b.set_meta("in_hand",active)
					b.queue_redraw()
				elif not quiet_layout:
					b.add_theme_stylebox_override("normal",preload("res://scripts/campaign/inventory_skin.gd").slot("selected" if active else "normal"))
	var footer_cue=quick_cue(held_key)
	if quiet_layout:
		if slots.visible:
			var notifications=c.services.notifications
			var banner=is_instance_valid(notifications.toast) and not notifications.toast_fading
			quiet_hud.update(self,held_key,held_slot,Time.get_ticks_msec(),banner,footer_cue)
	else:
		c.handbook.quickbar.text=str(footer_cue.label)+"   ·   B 背包   ·   TAB 手机"
		Action.draw_footer(c.handbook.quickbar,[footer_cue,Action.cue(&"bag","B"),Action.cue(&"phone","Tab")])
		c.handbook.quickbar.position=Vector2(680,858); c.handbook.quickbar.size=Vector2(680,22)
	attach_backpacks()
func quick_hint(held: String) -> String:
	return str(quick_cue(held).label)

func use_target(held: String) -> String:
	# An item from the main pocket is not bound to the last numbered slot.
	# T and the HUD must agree, especially when that slot contains medicine.
	if not c.active:
		# Nothing in the hand means nothing to use. Tab, H, X and Z
		# remain explicit actions even when an old slot still has stock.
		if held in ["","none"]: return ""
		var p=c.game.local_player
		return held if is_instance_valid(p) and p.inventory.available(held,p) else ""
	# A belt swap can precede tick()'s highlight update. Always resolve a
	# drawn item (including an unbound handset) from the hand itself.
	if held not in ["","none"]:
		return held if held=="rattle" or quick.has(held) or has_inventory_use(held) else ""
	# The wheel leaves the last number selected when stowing. T can still
	# open the phone or draw a prop, never spend a stowed supply.
	var shortcut=quick[selected]
	return shortcut if shortcut=="phone" or use_places_in_hand(shortcut) else ""

func quick_cue(held: String) -> Dictionary:
	var item=use_target(held)
	var player=c.game.local_player
	if item=="rattle":
		if held==item:
			if Action.Pad.active and not Action.Pad.cursor: return Action.cue(&"use","LMB+E","LT + RT 掷出响瓶","掷响瓶")
			return Action.cue(&"use","RMB|T","右键 / T 掷出响瓶","掷响瓶")
		return Action.cue(&"equip","T","T 拿出响瓶","拿出响瓶")
	if held=="paper_map" and c.active and has_inventory_use(held): return Action.cue(&"read","T","T 展开纸质地图","展开地图")
	if held=="blueprint" and player.inventory.amount(held,player)>0: return Action.cue(&"read","RMB","右键展开旧检修图纸")
	if held=="powerbank":
		# The dial owns both connection and countdown. E returns to the scene
		# while charging, even when the battery stays in hand.
		return Action.cue(&"")
	if item=="powerbank":
		return Action.cue(&"equip",str(selected+1),"按快捷栏数字键拿出充电宝")
	if item=="flashlight":
		return Action.cue(&"light_toggle","F","F 开关手电筒") if held==item else Action.cue(&"equip","T","T 拿出手电筒")
	if not item.is_empty():
		var title=item_title(item)
		if not c.active:
			if not has_inventory_use(item): return Action.cue(&"held","",title,title)
			if item=="fuse": return Action.cue(&"equip","T","T 收起保险丝","收起保险丝")
			if item=="tapes": return Action.cue(&"use","RMB|T","右键 / T 回放原带","回放原带")
			if item=="badge": return Action.cue(&"use","Q","按住 Q 出示工作证","出示证件")
			if held==item and item in ["aid","lure","battery","tool","detector"]:
				return Action.cue(&"use","RMB|T","右键 / T 使用 "+title,title)
			return Action.cue(&"use","T","T 使用 "+title,title)
		if allows_food_right_click(item) and has_inventory_use(item):
			var id=Catalog.Food.verb(item)
			return Action.cue(id,"RMB|T" if held==item else "T",("右键 / T 使用 " if held==item else "T 使用 ")+title,title)
		if (Catalog.DEFINITIONS.get(item,{}).has("heal") or item=="battery") and has_inventory_use(item):
			return Action.cue(&"use","T","T 使用 "+title,title)
	# The held object name is real state, not a function label.
	if held not in ["none","blueprint"] and not quick.has(held) and cached_contents.get(held,0)>0:
		return Action.cue(&"held","","手中 · "+item_title(held),item_title(held))
	if item.is_empty() and (not c.active or not quick[selected].is_empty()): return Action.cue(&"")
	return Action.cue(&"empty_slot") if item.is_empty() else Action.cue(&"","",item_title(item),item_title(item))
func attach_backpacks():
	for p in c.game.players.values():
		if p.has_node("CarriedBackpack"): continue
		var n=preload("res://scripts/carried_backpack.gd").new(); n.name="CarriedBackpack"; n.player=p; p.add_child(n)
static func use_item(model,key: String) -> String:
	if preload("res://scripts/campaign/nutrition_rules.gd").FOODS.has(key): return preload("res://scripts/campaign/nutrition_rules.gd").consume(model,1,key)
	if key=="defibrillator": return "面向倒地同伴，按住 E 三秒。你没带起搏器时，可以用对方随身的那台。"
	if key in ["drone","drone_cell"]: return load("res://scripts/campaign/item_introduction.gd").description(key,model.data)
	if key=="spiderbot": return "到充电座部署机器狗，然后通过手机遥控。"
	if key in ["dirty_laundry","clean_laundry"]: return "待洗衣物在洗衣店机器前按 E 使用；洗净衣物请面对面交还 202 小陈。"
	if key not in Catalog.DEFINITIONS: return "这个物品需要在对应地点使用。"
	if key in ["radio","parcel","water_cargo"]: return "对准放置点使用 E，搬运物品使用 G 放下。"
	if model.data.stage not in ["home"]: return "当前阶段请按现场流程交接物资。"
	if key=="camera": return "对准底座按 E 取景，回车安装。"
	if key=="parts": return "对准配电箱或工作台使用。"
	if key=="battery":
		if model.data.power>=POWER_LIMIT: return "备用电源已满。"
		if not model.spend(key): return "背包没有电池。"
		var previous=float(model.data.power)
		model.data.power=minf(POWER_LIMIT,previous+POWER_PER_CELL)
		return "已换入电池，备用电力 +%d。"%(floori(model.data.power)-floori(previous))
	if model.data.health>=model.Progression.health(model.data): return "状态良好，保留这份补给。"
	if not model.spend(key): return "背包里没有这份补给。"
	model.data.health=mini(model.Progression.health(model.data),model.data.health+int(Catalog.DEFINITIONS[key].get("heal",0)))
	return "已使用"+Catalog.title(key)+"，健康恢复到 %s。"%model.data.health
