extends RefCounted
## Separate physical stock, conserved by host transactions at the lower bathroom.
# A02: against the tiled back wall, one hand's width clear of the washer.
# All three pieces of stored equipment share this floor and the same clear aisle.
const CASE_FLOOR=Vector3(-11.98,.477,-30.64)
const AISLE=CASE_FLOOR+Vector3(.03,.093,.88)
const GOODS={"bread":"乡村面包","water":"饮水","battery":"备用电池","parts":"维修材料"}
const GEAR={"medical_kit":"医疗包","portable_power":"便携电源"}
const EVAC_GEAR={"blueprint":"旧检修图纸","plate_rubbing":"铭牌拓印","medical_card":"医疗图示卡","well_tools":"检修工具箱"}
const CAPACITY=96
const Physical=preload("res://scripts/campaign/physical_items.gd")
const CACHE_EVENTS=["D4-02","D4-04","D5-04"]
var packing=preload("res://scripts/campaign/reserve_packing.gd").new()
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var locker
var kit: Node3D
var documents={}
var medical_card_at=Vector3.ZERO

func setup(world,box: Node3D):
	w=world; c=w.c; packing.clear(); documents.clear()
	locker=box
	kit=preload("res://scripts/campaign/field_clinic.gd").kit(.26); w.root.add_child(kit)
	var library=preload("res://scripts/asset_library.gd").new()
	kit.position=box.position+Vector3(-.101,box.LID+.002-library.bounds(kit).position.y,-.096)
	var papers=box.position+Vector3(-.191,box.LID+.003,.064)
	for key in ["blueprint","plate_rubbing","medical_card"]:
		if key=="medical_card":
			documents[key]=w.clinic.medical_card.paper; medical_card_at=papers+Vector3.UP*.006; continue
		var paper=library.instantiate("office/paper_single_sheet"); w.root.add_child(paper)
		var bounds=library.bounds(paper); paper.scale=Vector3.ONE*(.18/maxf(bounds.size.x,bounds.size.z))
		paper.position=papers+Vector3.UP*(documents.size()*.003)-bounds.get_center()*paper.scale
		documents[key]=paper

func visuals():
	if is_instance_valid(locker):
		locker.handles(packing.active() or c.modal_key=="five_lower_stock" and c.panel.visible or c.has_meta("physical_pickup"))
		locker.show_stock(c.public.five_day.world.get("reserve",{}).get("goods",{}))
	if is_instance_valid(kit): kit.visible=c.public.five_day.items.get("medical_kit",false) and c.public.five_day.world.get("reserve",{}).get("gear",{}).get("medical_kit",false)
	for key in documents:
		if key=="medical_card":
			var f=c.public.five_day; var active_care=f.event=="D5-07"; var ride=f.world.get("evacuation",{}).get("boarded",false) and f.event=="E-02"
			if not active_care and not ride:
				var stored=f.world.get("reserve",{}).get("gear",{}).get(key,false)
				if stored: w.clinic.medical_card.place("reserve",w.root,medical_card_at)
				elif w.clinic.medical_card.owner=="reserve": documents[key].hide()
			continue
		if is_instance_valid(documents[key]): documents[key].visible=c.public.five_day.world.get("reserve",{}).get("gear",{}).get(key,false)

func gear_names(view: Dictionary={}) -> Dictionary:
	var names=GEAR.duplicate()
	if view.is_empty(): view=c.model.data if c.game.authority else c.public
	if view.day>=5: names.merge(EVAC_GEAR)
	# During care the same case is reachable on the lid. Do not offer a
	# second copy through the reserve drawer, even on simultaneous inputs.
	if view.five_day.get("event","")=="D5-07": names.erase("medical_kit")
	if view.five_day.world.get("evacuation",{}).get("route",{}).get("source","")=="well_tools": names.erase("well_tools")
	return names

static func needs_connection(f: Dictionary) -> bool:
	return f.event=="D4-02" and not f.world.get("preparation",{}).get("backup_connected",false)

# D4-02 has a dedicated wiring task. Once the watch starts, a withdrawn
# unit can be seated again without repeating or minting that task.
static func reconnects(f: Dictionary) -> bool:
	return f.event in ["D4-03","D4-04"] and not f.world.get("preparation",{}).get("backup_connected",false)

func store_gear(key: String,id: int):
	if key=="portable_power" and needs_connection(c.model.data.five_day):
		c.send_message(id,"把便携电源接到厨房的备用线路，接好后会自动计入储备。"); return
	if key not in gear_names() or not c.model.data.five_day.items.get(key,false): return
	if state().gear.get(key,false): return
	var physical=preload("res://scripts/campaign/physical_items.gd")
	var item="well_toolbox" if key=="well_tools" else key
	if not physical.held(c,id,item) or not physical.aimed(c.game.players.get(id),c.targets.get("five_lower_stock")):
		c.send_message(id,"从背包选中「"+physical.TITLES.get(item,item)+"」，对准储备处按 E 存放。"); return
	if key!="well_tools": physical.bag(c.model.data,c.member_tokens[id])[item]=0
	if key=="well_tools":
		var tools=w.underground.tools_line.state()
		if tools.get("mode","")=="stored": return
		if tools.get("mode","")!="taken" or tools.holder!=id or tools.token!=c.member_tokens.get(id,"!"):
			c.send_message(id,"把工具箱带到这里，再放入储物处。"); return
		tools.mode="stored"; tools.holder=0; tools.token=""; tools.blocked=false
	state().gear[key]=true
	if key=="portable_power" and reconnects(c.model.data.five_day):
		w.preparation.surveillance.connect_power()
		c.send_message(0,"便携电源已接回备用线路。")

func state() -> Dictionary:
	var world=c.model.data.five_day.world
	if not world.has("reserve"): world["reserve"]={"goods":{},"gear":{},"radio_cell":false}
	return world.reserve

static func total(data: Dictionary,item: String) -> int:
	var f=data.get("five_day",{})
	var reserve=int(f.get("world",{}).get("reserve",{}).get("goods",{}).get(item,0))
	# Before lockdown, count recoverable cargo instead of selling it twice.
	# After the break-in, do not send the household outside for meals.
	if f.get("event","") in ["D4-02","D4-04"]:
		return reserve+Physical.field_stock(data,item,f.event=="D4-02")
	return reserve+int(data.supplies.get(item,0))

func amount(view: Dictionary={}) -> int:
	var goods=state().goods if view.is_empty() else view.five_day.world.get("reserve",{}).get("goods",{})
	var count=0
	for n in goods.values(): count+=int(n)
	return count

# The pin is installed from the shared box, never from a player's bag.
# Only reserve this one unit after lockdown. A shim can still use surplus.
static func earmarked(f: Dictionary,item: String) -> int:
	if item!="parts" or f.event not in ["D5-05","D5-06"]: return 0
	return 0 if f.world.get("hatch_struggle",{}).get("pin_spent",false) else 1

func transfer(item: String,deposit: bool,count: int=1):
	if item not in GOODS: return
	var from=c.model.data.supplies if deposit else state().goods
	var to=state().goods if deposit else c.model.data.supplies
	var quantity=mini(count,int(from.get(item,0)))
	if deposit: quantity=mini(quantity,CAPACITY-amount())
	else: quantity=mini(quantity,int(from.get(item,0))-earmarked(c.model.data.five_day,item))
	if quantity<=0: return
	from[item]=int(from.get(item,0))-quantity; to[item]=int(to.get(item,0))+quantity

func request(id: int,value: String):
	if not c.game.authority or c.paused or c.failure or not c.member_tokens.has(id): return
	if w.request_context(id,"five_lower_stock").is_empty(): c.send_message(id,"请到一楼卫生间储物处存取。"); return
	var player=c.game.players.get(id)
	if not Physical.aimed(player,c.targets.get("five_lower_stock")) or player.revive_target!=0: return
	var data=c.model.data; var s=state()
	if value not in ["radio","store_all"] and value.get_slice_count(":")!=2: return
	var guided=value.begins_with("fill:")
	var key=value.get_slice(":",1); var count=0; var hand=""
	if guided:
		# Only the host decides the current shortfall, including changes made
		# by companions between selecting a checklist and placing a stack.
		var row=line_for(data,id,key)
		if row.is_empty() or row.amount<=0: return
		hand=row.item; count=row.amount
		if hand!="none" and not Physical.held(c,id,hand): return
		value="radio" if key=="radio" else ("put:" if key in GOODS else "gear_put:")+key
	var disconnected=false
	if value=="store_all":
		c.send_message(id,"对准储备箱，按住 E 补货，或左键开箱选一件。"); return
	elif value.begins_with("gear_put:"):
		if s.gear.get(key,false): return
		store_gear(key,id)
		if not s.gear.get(key,false): return
		hand="well_toolbox" if key=="well_tools" else key
	elif value.begins_with("put:"):
		if key not in GOODS or not Physical.held(c,id,key): return
		if amount()>=CAPACITY: c.send_message(id,"储备柜已满。先取出一些物资。"); return
		hand=key
		if not guided: count=int(Physical.owned(data,id).get(key,0))
		var before=int(s.goods.get(key,0))
		transfer(key,true,count)
		if key=="parts": Physical.record_parts(data,c.member_tokens[id],before-int(s.goods[key]))
	elif value.begins_with("take:"):
		if key not in GOODS or int(s.goods.get(key,0))<=0: c.send_message(id,"柜里已经没有这件物品了。"); return
		if int(s.goods[key])<=earmarked(data.five_day,key):
			c.send_message(id,"最后一组维修材料留给活地板锁销，插销时会用上。"); return
		transfer(key,false)
		if key=="parts": Physical.record_parts(data,c.member_tokens[id],1)
	elif value.begins_with("gear_take:"):
		if key not in gear_names() or not s.gear.get(key,false): return
		if key=="medical_card" and data.five_day.event=="D5-07" and data.five_day.done.has("dress") and w.medical_care.writer_id()!=id:
			c.send_message(id,"把图示卡留给负责记录的队友。"); return
		if key=="well_tools":
			var tools=w.underground.tools_line.state()
			if tools.get("mode","")!="stored" or str(c.member_tokens.get(id,"")).is_empty(): return
			tools.mode="taken"; tools.holder=id; tools.token=c.member_tokens[id]
		else: Physical.bag(data,c.member_tokens[id])[key]=1
		s.gear.erase(key)
		if key=="portable_power":
			var prep=data.five_day.world.get("preparation",{})
			disconnected=prep.get("backup_connected",false)
			if disconnected: prep.backup_connected=false
			# D2's identically named task is the one-time fuel-counter pickup.
			if data.five_day.event=="D4-02": data.five_day.done.erase("power")
	elif value=="radio":
		var location=c.Domestic.radio_location(data)
		if location=="living": c.send_message(id,"收音机在客厅电视柜上。"); return
		if location=="packed":
			if not Physical.held(c,id,"radio"): c.send_message(id,"先拿出收音机，对准储备处按 E 放置。"); return
			c.Domestic.act(c.model,"radio","place"); Physical.bag(data,c.member_tokens[id]).radio=0; hand="radio"
		elif s.radio_cell: return
		if not s.radio_cell:
			if int(s.goods.get("battery",0))>0: s.goods.battery-=1; s.radio_cell=true
			elif int(Physical.owned(data,id).get("battery",0))>0 and c.model.spend("battery"): s.radio_cell=true
			else: c.send_message(id,"收音机还缺一节电池。")
	else: return
	data.five_day.items.radio_battery=s.radio_cell
	# Save the actual recipient, not just the shared balance. Reconciliation
	# after the save would hand a guest's last withdrawal to the next loader.
	Physical.reconcile(c,id)
	if hand!="" and player.inventory.equipped==hand and (guided or int(Physical.owned(data,id).get(hand,0))==0): player.inventory.equipped="none"
	refresh(); w.commit()
	# Inventory changes already get one addressed, illustrated receipt.
	# Only a separate consequence belongs in the action lane.
	if disconnected:
		if reconnects(data.five_day): c.send_message(0,"监控电源已取出。拿在手里，对准一楼储备箱按 E 接回。")
		else: c.send_message(id,"备用供电已断开","activity")

func targets(view: Dictionary) -> Dictionary:
	var f=view.five_day; var portions=2*c.game.players.size()
	var needs={"parts":6 if f.event=="D4-02" else (1 if f.event=="D5-04" and f.branches.get("extra_bar",false) else 2)}
	for key in ["bread","water"]:
		# Keep surplus rations portable overnight. After the break-in, never
		# demand replacing what the team actually needed to eat or drink.
		needs[key]=portions if f.event=="D4-02" else mini(portions,total(view,key))
	return needs

static func missing_goods(view: Dictionary,id: int,key: String,gap: int,mine: int) -> String:
	if int(view.day)==4:
		var source=Physical.custody_hint(view,id,key,"")
		if not source.is_empty(): return source
	elif int(view.supplies.get(key,0))>mine: return "同伴携带"
	if view.five_day.event=="D4-02":
		return {"bread":"餐馆 / 便利店","water":"饮水机 / 便利店","parts":"驿站 / 便利店"}[key]
	return "还差 %d"%gap

func manifest(view: Dictionary,id: int) -> Array:
	var f=view.five_day; var ready=f.event in CACHE_EVENTS
	var s=f.world.get("reserve",{"goods":{},"gear":{},"radio_cell":false})
	var owned=Physical.owned(view,id); var needs=targets(view)
	var rows=[]; var free=CAPACITY
	for n in s.goods.values(): free-=int(n)
	for key in GOODS:
		var reserved=earmarked(f,key)
		var goal=int(needs.get(key,0)) if ready else reserved
		var stock=int(s.goods.get(key,0)); var mine=int(owned.get(key,0)); var gap=maxi(0,goal-stock)
		var count=mini(free,mini(mine,gap)); free-=count
		var info={"bread":"口粮","water":"饮用与照料","battery":"手电与警报","parts":"门窗修补" if int(view.day)<5 else "盖板加固"}[key]
		if gap>0:
			if count>0: info="待存 × %d"%count
			elif free==0: info="柜满，先腾空位"
			else: info=missing_goods(view,id,key,gap,mine)
		elif reserved>0: info="锁销预留 1 组"
		elif goal>0: info="已备齐"
		rows.append({"key":key,"title":GOODS[key],"item":key,"stock":stock,"reserved":reserved,"goal":goal,"mine":mine,"amount":count,"info":info,"missing":gap>0})
	var names=gear_names(view)
	for key in names:
		var item="well_toolbox" if key=="well_tools" else key
		var stock=s.gear.get(key,false) and f.items.get(key,false)
		var mine=int(owned.get(item,0)); var info="已入柜" if stock else "随身携带" if mine>0 else "同伴携带" if f.items.get(key,false) else "尚未取得"
		var required=ready and (key in GEAR or f.event=="D5-04")
		var put=required and not stock and mine>0
		var disconnected=key=="portable_power" and needs_connection(f)
		if disconnected:
			info="取回后去厨房接电" if stock else "先到厨房接电"
			put=false
		elif key=="portable_power" and reconnects(f): info="取出再放回接电" if stock else "放回接电" if mine>0 else info
		elif key=="portable_power" and stock and f.world.get("preparation",{}).get("backup_connected",false): info="正在供电"
		elif put: info="待存"
		if not stock and mine==0 and int(view.day)<=4:
			var source=Physical.custody_hint(view,id,item,"")
			if not source.is_empty(): info=source
		rows.append({"key":key,"title":names[key],"item":item,"stock":int(stock),"goal":int(required),"mine":mine,"amount":int(put),"info":info,"missing":required and (not stock or disconnected)})
	var location=c.Domestic.radio_location(view); var placed=location=="bathroom"; var mine=int(owned.get("radio",0))
	var cell=int(s.goods.get("battery",0))>0
	var possible=cell or int(owned.get("battery",0))>0 or s.radio_cell
	var complete=placed and s.radio_cell
	var can_place=(placed or (location=="packed" and mine>0)) and possible and not complete
	var info="独立供电" if complete else "客厅电视柜" if location=="living" else "同伴携带" if not placed and mine==0 else "缺一节电池" if not possible else "放置收音机" if s.radio_cell else "装电池 × 1" if placed else "放置并装电池 × 1"
	if location=="packed" and mine==0 and int(view.day)<=4:
		var source=Physical.custody_hint(view,id,"radio","")
		if not source.is_empty(): info=source
	var hand="radio" if not placed else "none" if cell else "battery"
	rows.append({"key":"radio","title":"收音机","item":hand,"mine":mine,"stock":int(placed),"goal":int(ready),"amount":int(can_place and ready),"info":info,"missing":ready and not complete})
	return rows

func line_for(view: Dictionary,id: int,key: String) -> Dictionary:
	for row in manifest(view,id):
		if row.key==key: return row
	return {}

func first_gap(view: Dictionary,id: int) -> String:
	for row in manifest(view,id):
		if row.missing: return row.title+" · "+row.info
	if view.five_day.event=="D5-04" and int(view.supplies.get("flashlight",0))<1: return "手电随队携带，别锁进柜里。"
	return ""

func guard() -> String:
	var s=state()
	var needs=targets(c.model.data)
	if needs_connection(c.model.data.five_day): return "先把便携电源接到厨房的备用线路，再来封箱。"
	for key in ["bread","water"]:
		var gap=int(needs[key])-int(s.goods.get(key,0))
		if gap>0: return "一楼储备还差 %d 份%s。对准洗衣机旁的储备箱点左键。"%[gap,GOODS[key]]
	for key in GEAR:
		if not c.model.data.five_day.items.get(key,false) or not s.gear.get(key,false): return "请把"+str(GEAR[key])+"存入一楼卫生间储物处。"
	var minimum=needs.parts
	if int(s.goods.get("parts",0))<minimum: return "一楼储备还差 %d 组维修材料。按左键打开储备箱。"%(minimum-int(s.goods.get("parts",0)))
	match c.Domestic.radio_location(c.model.data):
		"living": return "收音机还在客厅电视柜上。把它带到一楼卫生间的储备箱旁。"
		"packed": return "请携带者拿出收音机，对准储备箱按 E 放回。"
	if not s.radio_cell: return "左键打开储备箱，点收音机装一节电池。"
	if c.model.data.five_day.event=="D5-04":
		for key in EVAC_GEAR:
			if not c.model.data.five_day.items.get(key,false) or not s.gear.get(key,false): return "请把"+str(EVAC_GEAR[key])+"放进一楼卫生间的储物处。"
		if w.underground.tools_line.state().get("mode","")!="stored": return "工具箱仍未放入卫生间。"
		if int(c.model.data.supplies.get("flashlight",0))<1: return "留一支手电随身带着。"
	return ""

func refresh():
	var f=c.model.data.five_day
	if f.event in ["D4-02","D4-04","D5-04"] and not guard().is_empty(): f.done.erase("cache"); f.items.bathroom_stock=false

func deposit_blocked() -> bool:
	if packing.active() or not str(c.get_meta("physical_pickup","")).is_empty(): return false
	var p=c.game.local_player
	var hand=p.inventory.equipped
	if not (hand in GOODS or hand=="portable_power") or int(Physical.owned(c.public,p.peer_id).get(hand,0))<1: return false
	return needs_connection(c.public.five_day) if hand=="portable_power" else amount(c.public)>=CAPACITY

func hint() -> String:
	if packing.active(): return ""
	var pickup=str(c.get_meta("physical_pickup",""))
	if not pickup.is_empty():
		var key=pickup.get_slice(":",1)
		return "[ E ] 取回"+str(GOODS.get(key,gear_names(c.public).get(key,key)))+"    [ 左键 ] 改选    [ Esc ] 取消"
	var p=c.game.local_player; var hand=p.inventory.equipped
	var gear="well_tools" if hand=="well_toolbox" else hand
	var equipped=int(Physical.owned(c.public,p.peer_id).get(hand,0))
	var options="[ 左键 ] 打开储备箱"
	if equipped>0:
		if hand in GOODS:
			var fit=mini(equipped,CAPACITY-amount(c.public))
			if fit<=0: return "[ E ] 存入"+GOODS[hand]+"    "+options
			return "[ E ] 存入"+GOODS[hand]+" × %d    "%fit+options
		if hand=="radio": return ("[ E ] 放回收音机" if c.public.five_day.world.reserve.radio_cell else "[ E ] 放置收音机并装电池")+"    "+options
		if gear=="portable_power" and reconnects(c.public.five_day): return "[ E ] 放回便携电源，接回监控    "+options
		if gear in gear_names(c.public): return "[ E ] 存入"+gear_names(c.public)[gear]+"    "+options
	var task=w.interaction.primary("five_lower_stock")
	if task.get("id","")=="cache":
		var ready=packing.available(self).size()
		if ready>0: return "[ 按住 E ] 补入 %d 项    [ 左键 ] 开箱"%ready
		var gap=first_gap(c.public,p.peer_id)
		if not gap.is_empty(): return options
		return "[ E ] 封箱    "+options
	return options

func panel():
	if c.actions.gathering: return
	if c.has_meta("physical_pickup"): c.remove_meta("physical_pickup")
	preload("res://scripts/campaign/reserve_sheet.gd").new().build(self)

static func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("goods") is Dictionary or not s.get("gear") is Dictionary or not s.get("radio_cell") is bool: return false
	var count=0
	for key in s.goods:
		var n=s.goods[key]
		if key not in GOODS or not (n is int or n is float) or not is_finite(float(n)) or n<0 or n!=floor(n): return false
		count+=int(n)
	for key in s.gear:
		if key not in GEAR and key not in EVAC_GEAR or not s.gear[key] is bool: return false
	return count<=CAPACITY
