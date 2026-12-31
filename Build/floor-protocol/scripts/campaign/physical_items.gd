extends RefCounted
## Custody adapters share the existing quest objects; loose items use saved token bags.
const Reach=preload("res://scripts/interaction_reach.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const AirPower=preload("res://scripts/campaign/drone_power.gd")
const Freight=preload("res://scripts/campaign/drone_freight.gd")
const CatalogPath="res://scripts/campaign/item_catalog.gd"
const STARTER_RATIONS={"food":2,"water":2}
const TITLES={"sealed_file":"封存档案箱","evac_toolbox":"撤离工具箱","clinic_crate":"密封医疗用品箱","repair_pliers":"电线钳","window_boards":"应急板束","well_bypass":"备用电源模块","well_toolbox":"检修工具箱","hatch_brace":"备用横杆","hatch_bar":"最终横杆","contaminated_parcel":"封好的污染包","cloth":"干净帆布","laundry_ticket":"4号取衣票","dirty_sheet":"待洗外套","returned_coat":"04 号外套","paper_map":"纸质地图","portable_power":"便携电源","tester":"测电笔","strap":"固定带","wedge":"门楔","medical_kit":"密封医疗包","medical_card":"医疗记录卡","medical_record":"已填写伤情记录","blueprint":"旧检修图纸","plate_rubbing":"铭牌拓印","repair_stock":"四门固定配件","alley_module":"备用线路模块","replacement_glass":"替换玻璃","fixed_alarm":"固定警报器","care_kit":"床边医疗包","care_dressing":"密封敷料","care_water":"床边饮水","dirty_canvas":"污染帆布"}
const ASSETS={"evac_toolbox":"well_toolbox","clinic_crate":"insulated_box","cloth":"canvas","dirty_sheet":"canvas","returned_coat":"canvas","dirty_canvas":"canvas","laundry_ticket":"medical_card","paper_map":"blue_folder","portable_power":"portable_power","tester":"power_tester","strap":"fixed_strap","wedge":"door_wedge","medical_kit":"medical_kit","medical_card":"medical_card","medical_record":"medical_card","blueprint":"blue_folder","plate_rubbing":"blue_folder","repair_stock":"frame_bolt","alley_module":"lighting_module","replacement_glass":"replacement_glass","fixed_alarm":"fixed_alarm","well_toolbox":"well_toolbox","hatch_brace":"hatch_brace_pipe","hatch_bar":"hatch_brace_pipe","care_kit":"medical_kit","care_dressing":"sealed_dressing","care_water":"water","contaminated_parcel":"insulated_box"}
const GRANTS={"D1-02/parcel":{},"D1-05/flashlight":{},"D3-03/pack":{},"D4-02/food":{},"D1-05/paper_map":{"paper_map":1},"D2-01/receive":{"replacement_glass":1},"D2-02/ticket":{"laundry_ticket":1,"dirty_sheet":1},"D2-02/cloth":{"cloth":1},"D2-03/power":{"portable_power":1,"tester":1,"strap":1,"alley_module":1,"wedge":2},"D3-02/cargo":{"clinic_crate":1},"D3-02/kit":{"medical_kit":1,"medical_card":1},"D3-05/materials":{"repair_stock":4},"D4-02/pickup":{"fixed_alarm":1},"D5-02/folder":{"blueprint":1},"D5-03/rubbing":{"plate_rubbing":1},"D5-07/record":{"medical_record":1}}
const REQUIRED={"D2-01/entry_camera":"camera","D2-01/side_camera":"camera","D4-04/repair_shutter":"parts","D4-04/repair_inner":"parts","D1-03/board":"window_boards","D1-02/store":"parcel","D2-01/glass":"replacement_glass","D2-02/load":"dirty_sheet","D2-04/module":"alley_module","D2-04/wedge":"wedge","D2-03/charge":"portable_power","D3-01/place":"cloth","D3-02/trolley":"clinic_crate","D3-05/front_fit":"repair_stock","D3-05/back_fit":"repair_stock","D3-05/shutter_fit":"repair_stock","D3-05/inner_fit":"repair_stock","D3-06/dispose":"contaminated_parcel","D4-02/power":"portable_power","D4-02/alarm":"fixed_alarm","D5-04/bar":"hatch_brace","D5-06/pin":"hatch_bar","E-02/route":"blueprint","E-02/medical":"medical_record"}
# A first press can ready the player's own part. A second press (or hold)
# still has to pass the normal physical handoff/installation checks.
const READY_HERE=["D1-02/store","D1-03/board","D2-01/glass","D2-02/load","D2-03/charge","D3-01/place","D3-02/trolley","D3-06/dispose","D4-02/power","D4-02/alarm"]
const CONSUME=["D2-01/glass","D2-02/load","D2-04/module","D2-04/wedge","D3-01/place","D3-02/trolley","D3-05/front_fit","D3-05/back_fit","D3-05/shutter_fit","D3-05/inner_fit","D4-02/power","D4-02/alarm","E-02/medical"]
const CARE={"medical_kit":"care_kit","dressing":"care_dressing","water":"care_water","dirty_canvas":"dirty_canvas"}
# Loose story parts with a mandatory handoff or reserve slot. Not a list of
# all rewards: food, tools, consumables and personal equipment stay put.
const STORY_CUSTODY=[
	"sealed_file","replacement_glass","laundry_ticket","dirty_sheet","cloth","wedge","alley_module","portable_power",
	"clinic_crate","medical_kit","medical_card","repair_stock","fixed_alarm","radio",
	"blueprint","plate_rubbing","medical_record",
]

static func _clear_saved_hand(data: Dictionary,owner: String,item: String):
	var hand=data.get("members",{}).get(owner,{}).get("personal_inventory",{})
	if hand.get("equipped","")==item: hand.equipped="none"

# The aggregate includes every saved bag but excludes everything put down
# or loaded. Ordinary drone cargo, unlike a car boot, needs its own pilot.
static func field_stock(data: Dictionary,item: String,include_freight: bool=true) -> int:
	var count=int(data.get("supplies",{}).get(item,0))
	var ledger=data.get("physical_items",{})
	var online=ledger.get("members",{}).values()
	var bags=ledger.get("bags",{})
	if not online.is_empty() and bags.size()>online.size():
		for owner in bags:
			if owner not in online: count-=int(bags[owner].get(item,0))
	if include_freight:
		count+=preload("res://scripts/campaign/fleet_load.gd").stock(data,item)
		for owner in ledger.get("airlift",{}):
			if owner not in online and ledger.airlift[owner].get("load","")==item: count-=1
	return maxi(0,count)

# During collection, only the actual kits issued at the desk (or taken
# back out of the case) are team property. Never claim a private stack
# from a pre-receipt save: the counter can still sell the shortfall.
const REPAIR_NIGHTS=["D4-02","D4-03","D4-04"]
static func record_parts(data: Dictionary,owner: String,delta: int):
	if data.get("five_day",{}).get("event","") not in REPAIR_NIGHTS or owner.length()!=64 or delta==0: return
	var ledger=data.get("physical_items",{})
	if not ledger.get("bags",{}).has(owner): return
	var book=ledger.get("repair_issues",{})
	var amount=clampi(int(book.get(owner,0))+delta,0,6)
	if amount>0: book[owner]=amount
	else: book.erase(owner)
	if book.is_empty(): ledger.erase("repair_issues")
	else: ledger.repair_issues=book

static func _parts_with(ledger: Dictionary,owner: String) -> int:
	var count=int(ledger.bags[owner].get("parts",0))
	if ledger.get("airlift",{}).get(owner,{}).get("load","")=="parts": count+=1
	return count

static func _repair_credit(data: Dictionary,owner: String) -> int:
	var ledger=data.physical_items
	var issued=int(ledger.get("repair_issues",{}).get(owner,0))
	if data.five_day.event=="D4-02": return issued
	# Older sealed saves have no receipts. Only a gain since this watch's
	# checkpoint can be a withdrawal. A damaged checkpoint is not evidence.
	var start=data.get("checkpoint")
	if not start is Dictionary or not start.get("five_day") is Dictionary or start.five_day.get("event")!=data.five_day.event: return issued
	var prior=start.five_day
	for key in ["world","reserve","goods","parts"]:
		if not prior is Dictionary: return issued
		prior=prior.get(key)
	if not (prior is int or prior is float) or not is_finite(prior) or prior<1 or prior>96 or floor(prior)!=prior: return issued
	var removed=int(prior)-int(data.five_day.world.reserve.goods.parts)
	if removed<=issued: return issued
	var old=start.get("physical_items")
	if not old is Dictionary or not old.get("bags") is Dictionary or not old.bags.get(owner) is Dictionary: return issued
	var before=old.bags[owner].get("parts",0)
	if not (before is int or before is float) or not is_finite(before) or before<0 or before>10000 or floor(before)!=before: return issued
	var air=old.get("airlift",{})
	if not air is Dictionary or not air.get(owner,{}) is Dictionary: return issued
	return maxi(issued,mini(removed,_parts_with(ledger,owner)-_parts_with(old,owner)))

static func _repair_shortfall(data: Dictionary) -> int:
	var f=data.five_day
	if f.event not in REPAIR_NIGHTS: return 0
	var world=f.get("world",{})
	var needed=6
	if f.event=="D4-02":
		if not data.physical_items.has("repair_issues"): return 0
	else:
		# Six real kits were sealed before watch. Keep two for the final
		# cache and only the repairs that have not already spent a kit.
		if not world.get("reserve",{}).get("goods",{}).has("parts"): return 0
		needed=2
		for key in ["shutter","inner"]:
			if not world.get("recovery",{}).get(key,false) and not f.get("done",{}).has("repair_"+key): needed+=1
		for key in ["back","side"]:
			if preload("res://scripts/campaign/five_day_workflow.gd").patch_needed(data,key): needed+=1
	return maxi(0,needed-int(world.get("reserve",{}).get("goods",{}).get("parts",0))-field_stock(data,"parts"))

# The first parcel and separately bought cameras share a stack. Only
# reclaim the shortfall for the two unfinished mounts, never a spare.
static func _parcel_shortfall(data: Dictionary,online: Array) -> int:
	var day=data.five_day
	var done=day.get("done",{})
	if day.event!="D2-01" or not done.has("receive"): return 0
	var ledger=data.physical_items
	var needed=2-int(done.has("entry_camera"))-int(done.has("side_camera"))
	for token in online:
		needed-=int(ledger.bags[token].get("camera",0))
	# Loose units and shared vehicle holds are still accessible. A camera
	# on a drone (unlike mission freight) needs its pilot to unload it.
	needed-=preload("res://scripts/campaign/fleet_load.gd").stock(data,"camera")
	for owner in ledger.get("airlift",{}):
		if owner not in online and ledger.airlift[owner].get("load","")=="camera": needed+=1
	return maxi(0,needed)

# Call only with the full host roster, never while binding individual peers.
# A numeric slot in an old checkpoint can now belong to someone else.
static func reclaim_story_items(c,returned=null) -> bool:
	if not c.game.authority or not c.member_tokens.has(1): return false
	var data=c.model.data
	if data.get("stage","")!="home" or not data.has("five_day"): return false
	var day=data.five_day
	if day.get("event","").is_empty() or day.get("world",{}).get("evacuation",{}).get("boarded",false): return false
	var online=c.member_tokens.values()
	for token in online:
		if not token is String or token.length()!=64: return false
	# Bind live ids and finish any one-time flag migration before moving
	# existing counts. Never regenerate stock from the number of open tasks.
	reconcile(c,1)
	var host=c.member_tokens[1]
	var bags=data.physical_items.bags
	var destination=bags[host]
	var moved=false
	# Old duplicated hospital crates could also have been dropped before
	# saving. A loaded or delivered cart owns the only shipment.
	var clinic=day.get("world",{}).get("clinic",{})
	if clinic.get("crate_loaded",false) or clinic.get("delivered",false):
		var ground=data.physical_items.get("ground",{})
		for key in ground.keys():
			if ground[key].item!="clinic_crate": continue
			ground.erase(key)
			data.physical_items.ground_serial=int(data.physical_items.get("ground_serial",0))+1
			moved=true
	# During the D4 loan a departing installer must not strand the team's
	# remaining cameras in an offline bag. Never issue replacements for them.
	var loan=day.event=="D4-02" and day.get("done",{}).has("order")
	var shortfall=_parcel_shortfall(data,online)
	var custody=STORY_CUSTODY+["camera"] if loan or shortfall>0 else STORY_CUSTODY
	var repairs=_repair_shortfall(data)
	for owner in bags:
		if owner in online: continue
		var source=bags[owner]
		var limit=mini(repairs,_repair_credit(data,owner)) if repairs>0 else 0
		var recover=custody+["parts"] if limit>0 else custody
		# A departed pilot keeps the airframe, not the team's only part.
		# Move it into the same return path as the contents of their bag.
		var craft=data.physical_items.get("airlift",{}).get(owner,{})
		var payload=craft.get("load","")
		var unpack=payload in recover
		if payload=="camera" and not loan: unpack=shortfall>int(source.get("camera",0))
		if payload=="parts": unpack=limit>int(source.get("parts",0))
		if unpack:
			source[payload]=int(source.get(payload,0))+1
			if data.supplies.has(payload): data.supplies[payload]+=1
			craft.load=""
		for item in recover:
			var count=int(source.get(item,0))
			if item=="camera" and not loan:
				count=mini(count,shortfall)
				shortfall-=count
			if item=="parts":
				count=mini(count,limit)
				repairs-=count
				record_parts(data,owner,-count)
			if count<=0: continue
			destination[item]=int(destination.get(item,0))+count
			if count<int(source[item]):
				source[item]=int(source[item])-count
			else:
				source.erase(item)
				_clear_saved_hand(data,owner,item)
			if returned!=null: returned.append({"key":item,"count":count,"flow":"return"})
			moved=true
	# The garage drill requires the one packed robot. A deployed robot or
	# the special "ground" holder belongs to the world, not a departed peer.
	var robot=data.get("spiderbot",{})
	var holder=str(robot.get("inventory_holder",""))
	if robot.get("owned",false) and robot.get("packed",false) and holder.length()==64 and holder not in online:
		robot.inventory_holder=host
		_clear_saved_hand(data,holder,"spiderbot")
		if returned!=null: returned.append({"key":"spiderbot","count":1,"flow":"return"})
		moved=true
	if moved: data.revision=int(data.get("revision",0))+1
	return moved

# A mixed legacy save can already contain a bag or a ground record.
# Those are stronger evidence than a flag, including an exhausted stack.
static func _restore_flag_item(ledger: Dictionary,inventory: Dictionary,item: String,count: int=1):
	if Freight.aboard(ledger,item): return
	for saved in ledger.bags.values():
		if saved.has(item): return
	for row in ledger.get("ground",{}).values():
		if row.item==item: return
	inventory[item]=count

static func grants(view: Dictionary,path: String) -> Dictionary:
	# The paid order owns this optional line in presentation, handoff and
	# flag-only save migration. The receipt itself still grants two cameras.
	if path=="D2-01/receive" and not view.get("five_day",{}).get("order",{}).get("glass",false): return {}
	if path=="D2-03/power":
		# In pre-04 saves the pair was already issued at the laundry.
		var ledger=view.get("physical_items",{})
		var kit=GRANTS[path].duplicate()
		if Freight.aboard(ledger,"wedge"): kit.erase("wedge")
		for items in ledger.get("bags",{}).values():
			if int(items.get("wedge",0))>0: kit.erase("wedge")
		for row in ledger.get("ground",{}).values():
			if row.item=="wedge": kit.erase("wedge")
		return kit
	if path=="D4-02/pickup":
		# A new bedroom reopens collection for cameras, not another fixed
		# alarm. Check both the installed unit and saved custody (even offline).
		var preparation=view.get("five_day",{}).get("world",{}).get("preparation",{})
		if preparation.get("alarm_tested",false): return {}
		if Freight.aboard(view.get("physical_items",{}),"fixed_alarm"): return {}
		for row in view.get("physical_items",{}).get("ground",{}).values():
			if row.item=="fixed_alarm": return {}
		for inventory in view.get("physical_items",{}).get("bags",{}).values():
			if int(inventory.get("fixed_alarm",0))>0: return {}
	if path=="D5-03/rubbing":
		# A legacy interrupted repair may have cleared its task flag but
		# retained the original rubbing in another member's saved custody.
		var reserve=view.get("five_day",{}).get("world",{}).get("reserve",{}).get("gear",{})
		if reserve.get("plate_rubbing",false): return {}
		for row in view.get("physical_items",{}).get("ground",{}).values():
			if row.item=="plate_rubbing": return {}
		for inventory in view.get("physical_items",{}).get("bags",{}).values():
			if int(inventory.get("plate_rubbing",0))>0: return {}
	return GRANTS.get(path,{})
static func _ledger(data: Dictionary) -> Dictionary:
	if not data.has("physical_items"): data.physical_items={"bags":{},"members":{}}
	return data.physical_items
static func bag(data: Dictionary,token: String) -> Dictionary:
	var bags=_ledger(data).bags
	if not bags.has(token): bags[token]={}
	return bags[token]

# A delivery can be the first thing a late joiner owns in a checkpoint.
# Materialize the same opening balance as an ordinary first registration.
static func opening_rations(data: Dictionary,owner: String) -> Dictionary:
	if owner.is_empty() or data.get("physical_items",{}).get("bags",{}).has(owner): return {}
	return STARTER_RATIONS if data.get("five_day",{}).get("starter_rations",false) and data.stage=="home" else {}

static func member_bag(data: Dictionary,owner: String) -> Dictionary:
	var opening=opening_rations(data,owner)
	var kit=bag(data,owner)
	for item in opening:
		kit[item]=opening[item]
		data.supplies[item]+=opening[item]
	return kit

static func errand_item(event: String,task_id: String) -> String:
	if event=="D1-01" and task_id=="pliers": return "repair_pliers"
	return REQUIRED.get(event+"/"+task_id,"")

# A live errand can lead to an item that has been put down. Reuse the same
# public ledger as the G/E transfer, never add a second pickup or a station.
static func loose(view: Dictionary,peer: int,item: String,from=Vector3.ZERO) -> Dictionary:
	var ledger=view.get("physical_items",{})
	var rows=ledger.get("ground",{})
	if item.is_empty() or rows.is_empty(): return {}
	var token=ledger.get("members",{}).get(str(peer),"")
	if token.is_empty() or int(ledger.get("bags",{}).get(token,{}).get(item,0))>0: return {}
	var best={}
	var d=INF
	for id in rows:
		var row=rows[id]
		if row.item!=item or row.region!="home" or row.get("owner",token)!=token: continue
		var point=Vector3(row.at[0],row.at[1],row.at[2])
		var distance=from.distance_squared_to(point)
		if distance<d:
			d=distance
			best={"id":id,"at":point,"item":item}
	return best

# Shared by the field prompt and a refused press. The public roster, not
# an offline bag or a former peer id, identifies a possible handoff.
static func custody_hint(view: Dictionary,peer: int,item: String,title: String) -> String:
	if int(owned(view,peer).get(item,0))>0: return ""
	var f=view.get("five_day",{})
	if item=="portable_power" and f.get("event","") in ["D2-03","D4-02"] and f.get("world",{}).get("reserve",{}).get("gear",{}).get(item,false):
		return title+"在一楼卫生间 · 左键打开储备箱取回"
	var ledger=view.get("physical_items",{})
	if not loose(view,peer,item).is_empty(): return title+"在地上 · 按 E 捡回"
	for id in ledger.get("members",{}):
		if int(id)!=peer and int(owned(view,int(id)).get(item,0))>0:
			return title+"在队友那儿 · 请他拿出后对准你按 E"
	for owner in ledger.get("airlift",{}):
		var craft=ledger.airlift[owner]
		if craft.get("load","")!=item: continue
		var pilot=ledger.get("members",{}).find_key(owner)
		if item not in Freight.STORY and pilot==null: continue
		if craft.get("phase","") in AirPower.STOPPED:
			if pilot==str(peer): return title+"在无人机上 · 对准机身按 E 收机"
			if item not in Freight.STORY: return title+"在无人机上 · 请机主按 E 收机取货"
		if item in Freight.STORY: return title+"在无人机上 · 对准机身按 E 取回"
		return title+"在无人机上 · 请操控者卸货后再捡起"
	for key in ledger.get("freight",{}):
		for row in ledger.freight[key]:
			if row.item!=item: continue
			var where=title+("在机器狗上" if key=="spiderbot" else "在车上")
			if f.get("event","")=="D4-04": return where+" · 手机「载具与设备」查货舱"
			return where+" · 到设备旁用手机卸货"
	return ""

static func sources(w):
	# The scene owns each grant. Do not build a second instance at the
	# interaction ray (for example a loose pane above a sealed carton).
	preload("res://scripts/campaign/till_handoff.gd").sync(w)
static func owned(view: Dictionary,id: int) -> Dictionary:
	# Reuse read-only defaults. Only the returned inventory must be mutable.
	const EMPTY={}
	const CARRIED=[["emergency_boards","held","window_boards"],["well_tools","taken","well_toolbox"],["hatch_brace","carried","hatch_brace"]]
	var state=view.get("physical_items",EMPTY); var token=str(state.get("members",EMPTY).get(str(id),""))
	var out=state.get("bags",EMPTY).get(token,EMPTY).duplicate()
	var robot=view.get("spiderbot",EMPTY)
	if robot.get("owned",false) and robot.get("packed",false) and robot.get("inventory_holder","")==token and not token.is_empty(): out.spiderbot=1
	var phone=view.get("phone_profiles",EMPTY).get(token,EMPTY)
	if int(phone.get("bank_uses",0))>0 or phone.get("source","")=="bank" or (not view.has("phone_profiles") and state.get("charged_banks",EMPTY).get(str(id),false)): out.powerbank=int(out.get("powerbank",0))+1
	var world=view.get("five_day",EMPTY).get("world",EMPTY)
	for spec in CARRIED:
		var row=world.get(spec[0],EMPTY)
		if row.get("mode","")==spec[1] and int(row.get("holder",0))==id: out[spec[2]]=1
	var cargo=world.get("cargo",EMPTY) if view.has("five_day") else view.get("cargo",EMPTY)
	if int(cargo.get("holder",0))==id and not cargo.get("stored",false): out["parcel" if cargo.get("item","parcel")!="water" else "water_cargo"]=1
	var night=world.get("night",EMPTY)
	if int(night.get("carrier",0))==id and night.get("wrapped",false) and not night.get("disposed",false): out.contaminated_parcel=1
	var bar=world.get("hatch_struggle",EMPTY)
	if bar.get("bar","")=="carried" and int(bar.get("holder",0))==id: out.hatch_bar=1
	for item in world.get("medical_care",EMPTY).get("supplies",EMPTY):
		var row=world.medical_care.supplies[item]
		if row.get("mode","")=="held" and row.get("holder","")==token and not token.is_empty(): out[CARE[item]]=1
	var evacuation=world.get("evacuation",EMPTY).get("route",EMPTY).get("cargo",EMPTY)
	if evacuation.get("mode","")=="held" and evacuation.get("holder","")==token and not token.is_empty():
		out.evac_toolbox=1
		for document in ["blueprint","plate_rubbing","medical_card"]:
			if world.get("reserve",EMPTY).get("gear",EMPTY).get(document,false): out[document]=1
	return out
# Prior five-day saves shared this optional commission's carrier with the
# courier. Move the one archived roll, never the current 101 parcel. A box
# left outside the old table boundaries is returned to the staffed shelf.
static func archive_custody(data: Dictionary):
	var cargo=data.get("cargo",{})
	if cargo.get("item","")!="civic:abandoned" or str(data.get("five_day",{}).get("event","")).is_empty(): return
	var job=data.get("civic_jobs",{}).get("abandoned",{})
	if job.get("step",0)!=1: return
	var token=str(cargo.get("token",""))
	if token.length()==64 and int(cargo.get("holder",0))>0:
		bag(data,token)["sealed_file"]=1
	else:
		job.step=0
	data.cargo={}
	data.revision=int(data.get("revision",0))+1

# The counter sells the first torch. Settle that purchase before issuing
# the remaining kits. A zero stack means it was already issued and moved
# (given away, put down or mounted); only a missing key is a new claim.
static func issue_flashlights(data: Dictionary,ledger: Dictionary):
	var f=data.get("five_day",{})
	if data.get("stage")!="home" or f.is_empty(): return
	if int(data.day)==1 and not (f.get("event","")=="D1-05" and f.get("done",{}).has("flashlight")) and "D1-05" not in f.get("history",[]): return
	var mounted=f.get("world",{}).get("medical_care",{}).get("mounted_flashlight",{})
	for owner in ledger.members.values():
		var kit=ledger.bags[owner]
		if owner.is_empty() or kit.has("flashlight"): continue
		if mounted.get("mounted",false) and mounted.token==owner:
			kit["flashlight"]=0
			continue
		kit["flashlight"]=1
		data.supplies["flashlight"]=int(data.supplies.get("flashlight",0))+1

# Only ordinary consumables are represented entirely by these bag counts.
# Cargo, a connected power bank and quest tools have their own custodians.
const CONSUMABLES=preload("res://scripts/campaign/food_catalog.gd").ITEMS+["battery","parts","camera","drone_cell","aid","medicine","bandage","defibrillator"]
static func release_spent(c,ledger: Dictionary):
	# The facility keeps a different inventory even while phone updates
	# reconcile residential stock. Model-only migrations have no live hands.
	if not c.get("active"): return
	var records=c.model.data.get("members",{})
	for id in c.member_tokens:
		var owner=c.member_tokens[id]
		var kit=ledger.bags[owner]
		var p=c.game.players.get(id)
		if is_instance_valid(p):
			var item=p.inventory.equipped
			if item in CONSUMABLES and int(kit.get(item,0))==0: p.inventory.equipped="none"
		var saved=records.get(owner,{}).get("personal_inventory",{})
		var previous=saved.get("equipped","")
		if previous in CONSUMABLES and int(kit.get(previous,0))==0: saved.equipped="none"

static func reconcile(c,actor: int=0):
	if not c.game.authority or c.member_tokens.is_empty(): return
	var token=str(c.member_tokens.get(actor,c.member_tokens.values()[0])); var data=c.model.data
	if actor==0 and not c.model.wallet_actor.is_empty(): token=c.model.wallet_actor
	if not data.get("cargo",{}).is_empty(): archive_custody(data)
	var ledger=_ledger(data)
	preload("res://scripts/campaign/fleet_load.gd").reconcile(data)
	var robot=data.get("spiderbot",{})
	if robot.get("owned",false) and robot.get("packed",false) and str(robot.get("inventory_holder","")).is_empty(): robot.inventory_holder=token
	ledger.members={}
	ledger.charged_banks={}
	var loan=data.get("five_day",{}).get("world",{}).get("repair_tool",{})
	for id in c.member_tokens:
		var owner=str(c.member_tokens[id])
		ledger.members[str(id)]=owner
		var kit=member_bag(data,owner)
		if data.has("five_day") and not owner.is_empty():
			# A personal tool, never a team stock delta. Only the lender's
			# copy is unavailable during the repair, including after reconnect.
			var lent=loan.get("mode","")=="repairing" and loan.get("operator_token","")==owner
			if lent: loan.operator=id
			var dropped=ledger.get("ground",{}).values().any(func(r): return r.item=="repair_pliers" and r.get("owner","")==owner)
			kit["repair_pliers"]=0 if lent or dropped else 1
		var phone=data.get("phone_profiles",{}).get(str(c.member_tokens[id]),{})
		ledger.charged_banks[str(id)]=int(phone.get("bank_uses",0))>0 or phone.get("source","")=="bank"
	# Quantities remain compatible with existing storage and quest spending.
	# Every change to shared totals is assigned to the actual transaction actor.
	var inventory=bag(data,token)
	for key in data.get("supplies",{}):
		var total=0
		for items in ledger.bags.values(): total+=int(items.get(key,0))
		var delta=int(data.supplies[key])-total
		# Legacy facility units have no owner. A join must not reserve them
		# for the first resident whose bag happens to be reconciled.
		if delta>0 and key=="defibrillator" and data.get("stage")=="facility": continue
		if delta>0: inventory[key]=int(inventory.get(key,0))+delta
		elif delta<0:
			var remaining=-delta
			for owner in [token]+ledger.bags.keys().filter(func(x): return x!=token):
				var items=ledger.bags[owner]; var take=mini(remaining,int(items.get(key,0))); items[key]=int(items.get(key,0))-take; remaining-=take
	if ledger.has("repair_issues"):
		if data.get("five_day",{}).get("event","") not in REPAIR_NIGHTS: ledger.erase("repair_issues")
		else:
			for owner in ledger.repair_issues.keys():
				var carried=_parts_with(ledger,owner)
				var issued=int(ledger.repair_issues[owner])
				if carried<issued: record_parts(data,owner,carried-issued)
	if data.supplies.has("drone") or ledger.has("airlift") or ledger.has("hangars"): AirPower.reconcile(ledger)
	issue_flashlights(data,ledger)
	release_spent(c,ledger)
	# A previous case withdrawal could erase D2's pickup under D4's wiring
	# key. Restore only a proven receipt; the attendant cannot issue it again.
	var story=data.get("five_day",{})
	if story.get("event","")=="D2-03" and story.get("done",{}).has("isolate") and not story.done.has("power"):
		if story.get("items",{}).get("portable_power",false) and story.get("world",{}).get("fuel",{}).get("collected",false):
			story.done.power=true
	# Migrate already acquired flag-only objects once, without duplicating them.
	if not ledger.has("migrated"):
		ledger.migrated=true
		for key in ["paper_map","cloth","portable_power","tester","strap","wedge","medical_kit","medical_card","blueprint","plate_rubbing","medical_record","fixed_alarm"]:
			var five=data.get("five_day",{}); var world=five.get("world",{})
			var stored=world.get("reserve",{}).get("gear",{}).get(key,false)
			var installed=(key=="portable_power" and world.get("preparation",{}).get("backup_connected",false)) or (key=="fixed_alarm" and world.get("preparation",{}).get("alarm_tested",false))
			if five.get("items",{}).get(key,false) and not stored and not installed: _restore_flag_item(ledger,inventory,key)
		var stock=int(data.get("five_day",{}).get("items",{}).get("repair_stock",0))
		if stock>0: _restore_flag_item(ledger,inventory,"repair_stock",stock)
		var five=data.get("five_day",{}); var world=five.get("world",{})
		if five.get("order",{}).get("status","")=="received" and grants(data,"D2-01/receive").has("replacement_glass") and not five.get("branches",{}).get("glass_repaired",false): _restore_flag_item(ledger,inventory,"replacement_glass")
		if five.get("event","")=="D2-02" and five.get("done",{}).has("ticket") and not five.done.has("load"):
			_restore_flag_item(ledger,inventory,"laundry_ticket")
			_restore_flag_item(ledger,inventory,"dirty_sheet")
		# In flag-only saves the fuel pack had no separate module flag.
		# Its receipt proves the spare only until the panel consumes it.
		var after_pickup=five.get("event","")=="D2-03" and five.get("done",{}).has("power")
		var before_swap=five.get("event","")=="D2-04" and not five.get("done",{}).has("module")
		if (after_pickup or before_swap) and five.get("items",{}).get("tester",false):
			_restore_flag_item(ledger,inventory,"alley_module")
		if world.get("clinic",{}).get("collected",false) and not world.clinic.get("delivered",false) and not world.clinic.get("crate_loaded",false): _restore_flag_item(ledger,inventory,"clinic_crate")
		for key in data.get("flags",{}):
			if key.ends_with("_key") and data.flags[key]: inventory[key]=1
		var laundry=data.get("neighbor_jobs",{}).get("laundry",{})
		if not laundry.get("paid",false):
			if laundry.get("completed",[]).size()==1: inventory.dirty_laundry=1
			if laundry.get("completed",[]).size()==3: inventory.clean_laundry=1
		if data.get("flags",{}).get("radio_location","")=="packed": _restore_flag_item(ledger,inventory,"radio")
	# One story crate is either carried, loaded or delivered. Repair old saves
	# which already persisted a duplicate before the migration guard existed.
	var clinic_state=data.get("five_day",{}).get("world",{}).get("clinic",{})
	if clinic_state.get("crate_loaded",false) or clinic_state.get("delivered",false):
		for owner in ledger.bags:
			var carried=ledger.bags[owner]
			if int(carried.get("clinic_crate",0))>0:
				carried.clinic_crate=0
				_clear_saved_hand(data,owner,"clinic_crate")
static func live(p) -> bool:
	return is_instance_valid(p) and not p.downed and not p.hidden and not p.traversing and not p.captured
# The lid and the story props share a shelf. Use the same allowlist for
# the first-person prompt and the host's hand-to-object check.
const RESERVE_PROPS={
	"D5-07":["five_care_kit","five_care_dressing","five_care_water","five_care_dirty"],
	"E-01":["five_evac_cargo"],
}

# The secondary action's proximity area can be in front of the handle at arm's length.
# Resolve the same real hit for the first-person prompt and host tool checks.
static func at_front_door(p,query: PhysicsRayQueryParameters3D,hit: Dictionary) -> Dictionary:
	if hit.is_empty() or not hit.collider is Area3D: return hit
	var zone=str(hit.collider.get_meta("campaign_target",""))
	if Layout.base_key(zone)!="visitor": return hit
	var precise=PhysicsRayQueryParameters3D.create(query.from,query.to,query.collision_mask)
	precise.collide_with_areas=true
	precise.exclude=[p.get_rid(),hit.collider.get_rid()]
	var behind=p.get_world_3d().direct_space_state.intersect_ray(precise)
	if behind.is_empty(): return hit
	var surface=behind.collider.get_meta("campaign_target",behind.collider.get_meta("door_target",""))
	return behind if surface==Layout.scoped(Layout.house_for_key(zone),"home_door") else hit

static func aimed(p,target: Node3D,range_limit: float=Reach.RANGE) -> bool:
	if not live(p) or not is_instance_valid(target): return false
	var target_key=str(target.get_meta("campaign_target",""))
	range_limit=Reach.limit_for(target_key,range_limit)
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var query=PhysicsRayQueryParameters3D.create(eye,eye+forward*range_limit,Passage.aim_mask(p)); query.collide_with_areas=true; query.exclude=[p.get_rid()]
	var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	# The cabinet's broad UI volume spans its open mouth. Ignore only that
	# interaction area, retaining every solid leaf, shelf and wall in the ray.
	if not hit.is_empty() and hit.collider is Area3D and target.has_meta("cabinet_proxy") and hit.collider.get_meta("campaign_target","")==target.get_meta("cabinet_proxy"):
		var excluded=query.exclude; excluded.append(hit.collider.get_rid()); query.exclude=excluded
		hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	# Match Chapter.query_aim for precise story props behind the original bath
	# and radio areas. Never exclude a solid, a door or an unrelated area.
	if Layout.base_key(target_key)=="home_door": hit=at_front_door(p,query,hit)
	if target_key.begins_with("five_") and p.get("game")!=null and p.game.get("campaign")!=null:
		var view=p.game.campaign.public
		var care=view.get("five_day",{})
		if view.get("stage","")=="home" and int(care.get("version",0))==2:
			var in_stock=target_key in RESERVE_PROPS.get(care.get("event",""),[])
			for _layer in (3 if in_stock else 2):
				if hit.is_empty() or not hit.collider is Area3D or hit.collider==target or target.is_ancestor_of(hit.collider): break
				var broad_key=str(hit.collider.get_meta("campaign_target",""))
				if broad_key not in ["bath","pipe"] and not (in_stock and broad_key=="five_lower_stock"): break
				var excluded=query.exclude; excluded.append(hit.collider.get_rid()); query.exclude=excluded
				hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider=hit.collider
		if collider==target or target.is_ancestor_of(collider) or collider.get_meta("campaign_target","")==target.get_meta("campaign_target","!"): return true
		if not target_key.is_empty() and collider.get_meta("door_target","")==target_key: return true
		# Never let an assisted request borrow another object's direct hit.
		if collider.has_meta("campaign_target") or collider.has_meta("interaction") or collider.has_meta("door_target"): return false
	# Recompute from this operator's accepted pose, including on the host.
	# Proximity-only door pulls and wide story cones aren't physical receipts.
	if p.get("game")==null: return false
	if not target_key.is_empty():
		var c=p.game.get("campaign")
		if not is_instance_valid(c) or c.targets.get(target_key)!=target: return false
		return c.assisted_aim(p,eye,forward,hit,range_limit,true)==target_key
	var station=str(target.get_meta("interaction",""))
	if station.is_empty() or not is_instance_valid(p.game.get("world")) or p.game.world.targets.get(station,{}).get("area")!=target: return false
	var focus=preload("res://scripts/interaction_focus.gd")
	var read_train: bool=station in focus.Train.FIELDS and range_limit==Reach.LOOK_RANGE
	return focus.facility(p,eye,query.to if hit.is_empty() else hit.position,Reach.RANGE if read_train else range_limit,read_train)==station
static func held(c,id: int,key: String) -> bool:
	var p=c.game.players.get(id)
	return live(p) and not p.inventory.bag_open and not p.monitor and p.inventory.equipped==key and int(owned(c.model.data,id).get(key,0))>0 and not p.inventory.busy(p)
# What would the next local E do? Loading a cart and drawing a part
# are taps; neither starts a timed job. Never consult model.data here:
# it belongs to the host and does not represent a guest's pocket.
static func before_hold(view: Dictionary,p,task: Dictionary) -> bool:
	var f=view.five_day
	var path=str(f.event)+"/"+str(task.id)
	if path=="D3-02/trolley":
		return not f.world.get("clinic",{}).get("crate_loaded",false)
	if path=="D2-04/module": return owned(view,p.peer_id).get("alley_module",0)<1
	if not path in READY_HERE: return false
	var item=REQUIRED[path]
	return p.inventory.equipped!=item or owned(view,p.peer_id).get(item,0)<1

static func task_guard(w,event: String,task: String,id: int) -> String:
	var key=REQUIRED.get(event+"/"+task,"")
	if event+"/"+task=="D5-07/comfort":
		if w.c.model.data.five_day.world.get("medical_care",{}).get("comfort_method","water")=="position": return ""
		key="care_water"
	if event+"/"+task=="D5-07/record":
		var data=w.c.model.data
		for token in data.get("physical_items",{}).get("bags",{}):
			if token!=str(w.c.member_tokens.get(id,"")) and int(data.physical_items.bags[token].get("medical_card",0))>0: return "原医疗卡在队友背包里，请先交回后填写。"
		if not held(w.c,id,"medical_card"): return "拿稳图示卡，对准急救台按住 E 填写。"
		if not aimed(w.c.game.players[id],w.action_target("medical_card")): return "靠近急救台，对准台面继续填写。"
		return ""
	if event+"/"+task=="D3-02/trolley":
		if not w.c.model.data.five_day.world.get("clinic",{}).get("crate_loaded",false): return "先拿出密封医疗箱，对准用品车按 E 放上车，再握住把手推车。"
		return ""
	var job=w.Rules.find_task(w.c.model.data,task)
	if key.is_empty():
		if GRANTS.has(event+"/"+task) and not aimed(w.c.game.players.get(id),w.action_target(str(job.get("station","")))): return "对准实际物品 / 领取处，靠近后按 E 领取。"
		return ""
	# The spare and the wedge are single-use parts fitted directly into an
	# aimed socket. They still come from this operator's real inventory.
	if event=="D2-04" and task in ["module","wedge"]:
		var p=w.c.game.players.get(id)
		if not live(p) or p.inventory.bag_open or p.monitor or p.inventory.busy(p): return "先腾出手。"
		if int(owned(w.c.model.data,id).get(key,0))<1:
			return "让带备用模块的人来换。" if task=="module" else "你没带门楔，直接跑回家！"
	elif not held(w.c,id,key):
		var title=load(CatalogPath).title(key)
		if int(owned(w.c.model.data,id).get(key,0))<=0: return "需要"+title
		if w.c.game.players[id].inventory.equipped==key: return "等手稳住，再试一次。"
		if event+"/"+task in READY_HERE: return "按 E 拿出"+title
		return "从背包拿出"+title
	if not aimed(w.c.game.players.get(id),w.action_target(str(job.get("station","")))): return "靠近并对准实际操作位置。"
	return ""
static func effect(w,event: String,task: String,id: int):
	var c=w.c; var token=str(c.member_tokens.get(id,"")); var inventory=bag(c.model.data,token); var path=event+"/"+task
	if path=="D3-02/cargo" and c.model.data.five_day.world.clinic.get("crate_loaded",false): return
	if GRANTS.has(path):
		var received=grants(c.model.data,path)
		for key in received: inventory[key]=int(inventory.get(key,0))+int(received[key])
	if path in CONSUME and path!="D3-02/trolley":
		var key=REQUIRED[path]; inventory[key]=maxi(0,int(inventory.get(key,0))-1)
	if path=="D2-02/load": inventory.laundry_ticket=0
	if path=="D4-02/power": w.preparation.reserve.state().gear.portable_power=true
	if path=="D5-07/record":
		inventory["medical_card"]=0
		w.preparation.reserve.state().gear.erase("medical_card")
	reconcile(c,id)
	# Installing or handing over the last copy empties the hand. Never
	# discard a surviving stack or another item selected during a team job.
	if REQUIRED.has(path) or path=="D5-07/record":
		var item="medical_card" if path=="D5-07/record" else REQUIRED[path]
		var player=c.game.players.get(id)
		if is_instance_valid(player) and player.inventory.equipped==item and int(owned(c.model.data,id).get(item,0))==0:
			player.inventory.equipped="none"
static func peer_target(c,p) -> int:
	if not live(p) or p.lost: return 0
	var eye=p.camera.global_position if p.local else p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var query=PhysicsRayQueryParameters3D.create(eye,eye+forward*2.5,Passage.sight(p)|Passage.peers(p)|4)
	var ignored: Array[RID]=[p.get_rid()]
	if c.public.get("five_day",{}).get("event","")=="D2-02":
		# A vanished resident's capsule still holds their place. The next
		# E at 04 must not hand the canvas to somebody under the water.
		for id in c.five_day.air.drums:
			var submerged=c.game.players.get(id)
			if submerged==p: return 0
			if is_instance_valid(submerged): ignored.append(submerged.get_rid())
	query.collide_with_areas=true; query.exclude=ignored
	var hit=p.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return 0
	for id in c.game.players:
		var other=c.game.players[id]
		if other!=p and live(other) and not other.lost and (hit.collider==other or other.is_ancestor_of(hit.collider)): return int(id)
	return 0
# An opened bank is a single remaining-use slot, not another sealed
# stack. Use the same constraint on the local prompt and host commit.
static func bank_refusal(source: Dictionary,receiver: Dictionary) -> String:
	if source.get("source","")=="bank": return "充电宝正在给手机充电，暂时不能递出。"
	if int(source.get("bank_uses",0))<=0: return "这块充电宝已经用完。"
	if int(receiver.get("bank_uses",0))>0 or receiver.get("source","")=="bank": return "队友手里的充电宝还没用完，暂时不能接这块。"
	return ""

static func patient_card(view: Dictionary,to: int) -> bool:
	var f=view.get("five_day",{})
	if f.get("event","")!="D5-07" or not f.get("done",{}).has("dress") or f.done.has("record"): return false
	var patient=str(f.injury.get("token",""))
	var target=str(view.get("physical_items",{}).get("members",{}).get(str(to),""))
	return patient==target if not patient.is_empty() and not target.is_empty() else int(f.injury.get("actor",0))==to

static func transfer(c,id: int,to: int,key: String) -> bool:
	if not c.game.authority or id==to or key in ["none","phone","repair_pliers"] or not c.member_tokens.has(id) or not c.member_tokens.has(to): return false
	if key=="medical_card" and patient_card(c.model.data,to): return false
	var p=c.game.players.get(id); var other=c.game.players.get(to)
	if not live(other) or not held(c,id,key) or peer_target(c,p)!=to: return false
	var world=c.model.data.get("five_day",{}).get("world",{})
	var row={}; var field="holder"; var token_field="token"; var moved_bank=false
	match key:
		"spiderbot":
			row=c.model.data.get("spiderbot",{})
			if not row.get("packed",false) or row.get("inventory_holder","")!=str(c.member_tokens[id]): return false
			row.inventory_holder=str(c.member_tokens[to]); field=""
		"window_boards": row=world.get("emergency_boards",{})
		"well_toolbox": row=world.get("well_tools",{})
		"hatch_brace": row=world.get("hatch_brace",{})
		"hatch_bar": row=world.get("hatch_struggle",{})
		"parcel","water_cargo": row=world.get("cargo",{}) if c.model.data.has("five_day") else c.model.data.get("cargo",{})
		"contaminated_parcel": row=world.get("night",{}); field="carrier"; token_field=""
		"evac_toolbox":
			var route=world.get("evacuation",{}).get("route",{})
			if route.get("support","") in [c.member_tokens[id],c.member_tokens[to]]: return false
			row=route.get("cargo",{})
			if row.get("holder","")!=str(c.member_tokens[id]) or owned(c.model.data,to).get("evac_toolbox",0)>0 or other.carrying_cargo(): return false
			row.holder=str(c.member_tokens[to]); field=""
		"care_kit","care_dressing","care_water","dirty_canvas":
			row=world.get("medical_care",{}).get("supplies",{}).get(CARE.find_key(key),{})
			if row.get("holder","")!=str(c.member_tokens[id]): return false
			if not c.five_day.medical_care.supplies.carried(str(c.member_tokens[to])).is_empty(): return false
			row.holder=str(c.member_tokens[to]); field=""
	if not row.is_empty() and not field.is_empty():
		if int(row.get(field,0))!=id or int(owned(c.model.data,to).get(key,0))>0 or other.carrying_cargo(): return false
		if not token_field.is_empty() and row.get(token_field,"")!=str(c.member_tokens[id]): return false
		row[field]=to
		if not token_field.is_empty(): row[token_field]=str(c.member_tokens[to])
	elif row.is_empty():
		var from=bag(c.model.data,str(c.member_tokens[id])); var destination=bag(c.model.data,str(c.member_tokens[to]))
		if int(from.get(key,0))<1:
			if key=="powerbank":
				var source=c.phone_power.ensure(id); var receiver=c.phone_power.ensure(to)
				var refusal=bank_refusal(source,receiver)
				if not refusal.is_empty():
					c.send_message(id,refusal,"activity")
					return false
				receiver.bank_uses=source.bank_uses; source.bank_uses=0; moved_bank=true
				c.phone_power.publish()
			elif key in ["blueprint","plate_rubbing","medical_card"] and owned(c.model.data,id).get("evac_toolbox",0)>0 and world.get("reserve",{}).get("gear",{}).get(key,false): world.reserve.gear.erase(key)
			else: return false
		else:
			if key=="drone":
				var ledger=c.model.data.physical_items
				var unit=AirPower.take(ledger,c.member_tokens[id])
				if unit.is_empty(): return false
				AirPower.stow(ledger,c.member_tokens[to],unit)
			if key=="parts" and int(c.model.data.physical_items.get("repair_issues",{}).get(c.member_tokens[id],0))>0:
				record_parts(c.model.data,c.member_tokens[id],-1)
				record_parts(c.model.data,c.member_tokens[to],1)
			from[key]-=1
		if not moved_bank: destination[key]=int(destination.get(key,0))+1
	# Receiving never equips automatically. Old held-work ownership is released.
	p.inventory.equipped="none"; p.inventory.begin(p,"interact")
	if c.model.data.has("five_day"):
		var f=c.model.data.five_day
		for task in f.holds.keys():
			if int(f.holds[task].get("actor",0))!=id: continue
			if load("res://scripts/campaign/five_day_rules.gd").shared_work(f.event,task):
				# A handoff can remove the required part, not the work already
				# done. Passing an unrelated item does not change the job.
				if REQUIRED.get(f.event+"/"+task,"")==key: f.holds[task].released=true
			elif f.event=="D5-07" and task=="record":
				f.holds.record.released=true # The ink belongs to the sheet, not the old hand.
			elif task!="dress": f.holds.erase(task)
	c.model.data.revision=int(c.model.data.get("revision",0))+1; c.public=c.model.public_view(); c.model.save_game(); c.sync_state()
	c.introduce_items(id,[{"key":key,"flow":"give"}])
	c.introduce_items(to,[{"key":key,"count":1}])
	return true
static func give_target(c,p) -> int:
	var item=p.inventory.equipped
	if item in ["none","phone","repair_pliers"] or p.inventory.bag_open or p.monitor: return 0
	var to=peer_target(c,p)
	if to==0 or int(owned(c.public,p.peer_id).get(item,0))<=0: return 0
	if item=="medical_card" and patient_card(c.public,to): return 0
	if item=="evac_toolbox":
		var route=c.public.five_day.world.evacuation.route
		var evac=c.five_day.evacuation
		if not route.support.is_empty() and route.support in [evac.identity(c.public,p.peer_id),evac.identity(c.public,to)]: return 0
	if item in CARE.values():
		var receiver=str(c.public.physical_items.members.get(str(to),""))
		var layout=c.public.five_day.world.medical_care.supplies
		if not c.five_day.medical_care.supplies.carried(receiver,layout).is_empty(): return 0
	return to

static func treating(c,to: int,key: String) -> bool:
	var f=c.public.get("five_day",{})
	if f.get("event","")!="D5-07" or key!="five_patient" or int(f.injury.get("actor",0))!=to: return false
	return (f.done.has("kit") and not f.done.has("dress")) or c.five_day.medical_care.comfort_ready(c.public)

static func input(c,event: InputEvent) -> bool:
	if not c.active or c.failure or c.paused or c.game.ui_block or not c.actions.talking.is_empty() or not c.game.pointer.gameplay(): return false
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if (event.physical_keycode if event.physical_keycode else event.keycode)!=KEY_E: return false
	var p=c.game.local_player; var to=give_target(c,p)
	if to>0:
		if treating(c,to,c.aim()): return false
		c.request("physical_give",p.inventory.equipped,str(to)); return true
	var legacy=legacy_action(c,c.aim())
	if not legacy.is_empty(): c.request(legacy[0],legacy[1],c.aim()); return true
	if not c.five_day.enabled(): return false
	var aimed_key=c.aim(); var w=c.five_day
	if aimed_key in c.door_keys(): return false
	if aimed_key=="spider_dock" and w.preparation.robot.can_unpack():
		c.campaign_inventory.equip("spiderbot"); return true
	var task=w.interaction.primary(aimed_key)
	if aimed_key==w.laundry.Rhythm.GLASS and w.laundry.Rhythm.running(c.public):
		w.laundry.try_glass(p)
		return true
	if aimed_key=="five_lower_stock":
		var selected=str(c.get_meta("physical_pickup",""))
		if not selected.is_empty(): c.remove_meta("physical_pickup"); c.request("physical_reserve",selected,aimed_key); return true
		var item=p.inventory.equipped; var reserve=w.preparation.reserve
		var gear="well_tools" if item=="well_toolbox" else item
		# A completed deposit can leave its old selection equipped. Only an
		# actually owned item may take E away from the current storage task.
		if int(owned(c.public,p.peer_id).get(item,0))>0:
			if gear in reserve.gear_names(): c.request("physical_reserve","gear_put:"+gear,aimed_key); return true
			if item=="radio": c.request("physical_reserve","radio",aimed_key); return true
			if item in reserve.GOODS: c.request("physical_reserve","put:"+item,aimed_key); return true
		if task.get("id","")=="cache" and reserve.packing.hold_at_latch(reserve): return true
	if task.is_empty(): return false
	var path=str(c.public.five_day.event)+"/"+str(task.id)
	if path in READY_HERE and p.inventory.equipped!=REQUIRED[path] and int(owned(c.public,p.peer_id).get(REQUIRED[path],0))>0:
		c.campaign_inventory.equip(REQUIRED[path]); return true
	if path=="D3-02/trolley" and not c.public.five_day.world.get("clinic",{}).get("crate_loaded",false): c.request("physical_clinic_load","",str(task.station)); return true
	if not GRANTS.has(path) and not REQUIRED.has(path): return false
	if path=="D5-07/record" and w.medical_care.wants_card(): return false
	if path in ["E-02/route","E-02/medical"]: return false # First E draws the document; the station owns both gestures.
	# The lower drawer first opens in the world. Its adapter only requests
	# the grant once the moving paper is reachable, not on the opening E.
	if task.id in ["entry_camera","side_camera"] or path=="D5-02/folder": return false
	if path in c.signatures.PICKUPS: return false # The desk owns the pen until the handoff.
	if task.mode=="hold": return false
	c.request("five_act",path,str(task.station)); return true
static func hint(c) -> String:
	var p=c.game.local_player
	if not is_instance_valid(p): return ""
	var to=give_target(c,p)
	if to>0 and treating(c,to,c.presentation_aim()): return ""
	if to>0:
		if p.inventory.busy(p): return "等手稳住再递给队友。"
		if p.inventory.equipped=="powerbank":
			var ledger=c.public.physical_items
			var owner=ledger.members.get(str(p.peer_id),"")
			if int(ledger.bags.get(owner,{}).get("powerbank",0))<=0:
				var refusal=bank_refusal(c.phone_power.state(p.peer_id),c.phone_power.state(to))
				if not refusal.is_empty(): return refusal
		return "[ E ] 递给队友："+load(CatalogPath).title(p.inventory.equipped)
	# This is read-only HUD work. Reuse the same camera-pose query as the
	# prompt, rather than scanning every district target a second time.
	var legacy=legacy_action(c,c.presentation_aim())
	if not legacy.is_empty():
		if legacy[0]=="spider":
			if legacy[1]=="dock":
				return "[ E ] 放上充电座" if c.phone_power.chargers_powered(c.public) else "[ E ] 部署机器狗"
			var prompt="[ E ] 收起机器狗"
			if c.five_day.enabled():
				if c.five_day.preparation.robot.link_ready() or c.five_day.preparation.robot.flat(): prompt+="  [ R ] 接入镜头"
				if c.five_day.preparation.can_swap_robot_cell(): prompt+="  [ 左键 ] 换电池 ×1"
			return prompt
		if legacy[0]=="radio":
			if c.presentation_aim()=="pipe" and c.five_day.enabled() and c.public.five_day.event in ["D5-05","D5-06","D5-07","E-01"]:
				if legacy[1]=="place":
					if p.inventory.equipped=="radio" and int(owned(c.public,p.peer_id).get("radio",0))>0: return "[ E ] 放回蓝牌收音机"
					return c.five_day.refuge_radio.recovery(c.public,p.peer_id).get("title","")
				if legacy[1]=="pack":
					if c.public.five_day.event=="E-01": return "[ 左键 ] 重听广播   [ E ] 收起收音机"
					return "[ E ] 收起收音机"
			return "[ E ] 放下收音机" if legacy[1]=="place" else "[ E ] 拿起收音机"
		return "[ E ] 交接物品"
	return ""
static func legacy_action(c,station: String) -> Array:
	var base=c.Layout.base_key(station)
	if base=="spiderbot" and not c.public.get("spiderbot",{}).get("packed",false): return ["spider","pack"]
	if base=="spider_dock" and c.public.get("spiderbot",{}).get("packed",false) and c.game.local_player.inventory.equipped=="spiderbot": return ["spider","dock"]
	if base=="portable_radio" and c.Domestic.radio_location(c.public,c.Layout.house_for_key(station))=="living": return ["radio","pickup"]
	if base=="pipe":
		var location=c.Domestic.radio_location(c.public,c.Layout.house_for_key(station))
		if location=="packed": return ["radio","place"]
		if location=="bathroom" and c.public.stage=="home":
			if station=="pipe" and c.five_day.enabled() and c.five_day.refuge_radio.in_use(c.public): return []
			return ["radio","pack"]
	if c.five_day.enabled(): return []
	if base.begins_with("neighbor_"):
		var index=int(base.trim_prefix("neighbor_"))
		if index>=0 and index<c.State.NEIGHBOR_REQUESTS.size() and not c.public.flags.get("help_"+str(index),false) and c.game.local_player.inventory.equipped==c.State.NEIGHBOR_REQUESTS[index][2]: return ["help",str(index)]
	var parsed=c.State.Jobs.parse_target(station)
	if not parsed.is_empty(): return ["job_work",station]
	for key in c.State.Jobs.JOBS:
		var job=c.State.Jobs.JOBS[key]
		if station==job.giver and c.State.Jobs.available(c.public,key) and not c.State.Jobs.done(c.public,key): return ["job_visit",key]
	var civic=c.State.Civic.parse_target(station)
	if not civic.is_empty() and c.State.Civic.JOBS[civic[0]].mode=="carry": return ["civic_work",station]
	for key in c.State.Civic.JOBS:
		if not c.State.Civic.SALES.has(station) and station==c.State.Civic.JOBS[key].giver and c.State.Civic.open(c.public) and not c.State.Civic.state(c.public,key).get("paid",false): return ["civic_visit",key]
	return []
static func legacy_guard(c,id: int,action: String,value: String,station: String) -> String:
	var key=""
	var archive=c.State.Civic.Archive
	if archive.handles(action,value) and c.five_day.enabled():
		var desk=c.targets.get(station)
		if not live(c.game.players.get(id)) or not is_instance_valid(desk) or not desk.is_visible_in_tree() or desk.collision_layer==0 or not aimed(c.game.players[id],desk): return "请靠近档案交接处。"
		if action=="civic_work" and value==archive.DESK and not held(c,id,archive.FILE): return "拿稳档案箱再放上去。"
		return ""
	if action=="help" and value.is_valid_int() and int(value)>=0 and int(value)<c.State.NEIGHBOR_REQUESTS.size(): key=c.State.NEIGHBOR_REQUESTS[int(value)][2]
	if action=="home_delivery": key="parcel"
	if action in ["home_unload","home_donate"]: key="water_cargo"
	if action=="civic_work":
		var parsed=c.State.Civic.parse_target(value)
		if not parsed.is_empty() and parsed[1]==1 and c.State.Civic.JOBS[parsed[0]].mode=="carry": key="parcel"
	if action=="job_work" and value=="job_laundry_1": key="dirty_laundry"
	if action=="job_visit" and value=="laundry" and c.model.data.get("neighbor_jobs",{}).get("laundry",{}).get("completed",[]).size()==3: key="clean_laundry"
	if action=="radio" and value=="pack" and station=="pipe" and c.five_day.enabled() and c.five_day.refuge_radio.in_use(c.model.data):
		return "收音机正在接收信号，暂时别收起。"
	if action=="radio" and value=="place": key="radio"
	if key.is_empty():
		if action in ["home_parcel","home_water","home_pickup","job_visit","job_work","civic_visit","civic_work","radio"] and not aimed(c.game.players.get(id),c.targets.get(station)): return "对准实际物品或交接人，靠近后按 E。"
		return ""
	if not held(c,id,key) or not aimed(c.game.players.get(id),c.targets.get(station)): return "从背包选中「"+load(CatalogPath).title(key)+"」，对准实际交接处按 E。"
	return ""
static func legacy_effect(c,id: int,before: Dictionary):
	if not c.member_tokens.has(id): return
	var inventory=bag(c.model.data,str(c.member_tokens[id])); var flags=c.model.data.get("flags",{})
	for key in flags:
		if key.ends_with("_key") and flags[key] and not before.get("flags",{}).get(key,false): inventory[key]=1
	if flags.get("radio_location","")!=before.get("flags",{}).get("radio_location",""):
		inventory.radio=1 if flags.get("radio_location","")=="packed" else 0
	var old=before.get("neighbor_jobs",{}).get("laundry",{}); var next=c.model.data.get("neighbor_jobs",{}).get("laundry",{})
	var steps=next.get("completed",[]).size()
	if steps!=old.get("completed",[]).size():
		inventory.dirty_laundry=1 if steps==1 else 0; inventory.clean_laundry=1 if steps==3 else 0
	if next.get("paid",false): inventory.clean_laundry=0
# The reticle, E dispatch and the host's second ray use the very same gate.
# Don't call aim_target() here: that ray looks past employees at the scenery.
static func facility_give_target(p,key: String) -> int:
	if key not in ["case","tapes","battery","aid","lure","fuse"]: return 0
	if not live(p) or p.monitor or p.revive_target or p.inventory.bag_open: return 0
	var g=p.game; var c=g.campaign
	if not is_instance_valid(c) or c.active or g.phase!="playing" or g.players.size()<2: return 0
	if p.inventory.equipped!=key or p.inventory.busy(p) or p.inventory.amount(key,p)<1: return 0
	if p.death_until>g.state.elapsed or g.subway.frozen() or g.state.get("grip",{}).get(p.peer_id,0.)>0.: return 0
	var to=peer_target(c,p)
	if to<=0: return 0
	var other=g.players[to]
	if other.death_until>g.state.elapsed: return 0
	if key not in ["case","tapes"] and other.inventory.amount(key,other)>=(2 if key=="fuse" else 3): return 0
	if c.enabled and c.vitals.target(p)!=null: return 0
	return to

static func facility_give(p,key: String,recipient: int=0) -> bool:
	if not live(p) or not p.game.authority: return false
	var to=facility_give_target(p,key)
	# The name shown on E is a constraint, never permission to bypass
	# the host's line of sight, inventory, capacity or rescue checks.
	if recipient!=0 and recipient!=to:
		if p.inventory.equipped==key: p.game.notify_player(p.peer_id,"没递出去。请对准能接收的队友再按 E。",3.)
		return false
	if to<=0: return false
	var c=p.game.campaign
	var other=p.game.players[to]
	if key=="case":
		p.game.state.case_carrier=to
		p.game.state.case_last_owner=to; p.game.state.case_handoffs=int(p.game.state.get("case_handoffs",0))+1
	elif key=="tapes":
		other.inventory.tape_ids.append(p.inventory.tape_ids.pop_front())
	else:
		p.inventory.counts[key]-=1; other.inventory.counts[key]=int(other.inventory.counts.get(key,0))+1
	p.inventory.equipped="none"; p.inventory.begin(p,"interact")
	# Save both inventories and the shared case in one rolling snapshot.
	if c.enabled and is_instance_valid(c.facility_story): c.facility_story.checkpoint()
	c.introduce_items(p.peer_id,[{"key":key,"flow":"give"}])
	c.introduce_items(to,[{"key":key,"flow":"receive"}])
	return true

# Book scans must be able to validate dropped items without constructing
# their renderer, held props or handset. Both regions use this ledger.
const GROUND_LIMIT=512
static func valid_ground(store: Dictionary) -> bool:
	var rows=store.get("ground",{})
	if not rows is Dictionary or rows.size()>GROUND_LIMIT: return false
	var serial=store.get("ground_serial",0)
	if not (serial is int or serial is float) or serial<0 or not is_finite(serial) or serial!=floor(serial): return false
	for id in rows:
		var row=rows[id]
		if not id is String or not id.is_valid_int() or int(id)<=0 or int(id)>serial or not row is Dictionary: return false
		if not row.get("item") is String or not row.item.is_valid_identifier() or row.item.length()>80 or row.item=="none": return false
		if not row.get("region") in ["home","intake","facility"] or not row.get("at") is Array or row.at.size()!=3: return false
		var yaw=row.get("yaw",0.)
		if not (yaw is int or yaw is float) or not is_finite(yaw): return false
		for n in row.at:
			if not (n is int or n is float) or not is_finite(n) or absf(n)>100000: return false
		if row.has("owner") and (not row.owner is String or row.owner.length()!=64): return false
		if row.has("charge"):
			# JSON decodes whole numbers as floats. Array.has compares types.
			if row.item!="powerbank" or not (row.charge is int or row.charge is float): return false
			if row.charge!=0 and row.charge!=1 and row.charge!=2: return false
		if row.item=="tapes" and not row.get("tape") is String: return false
	return true

static func valid(data: Dictionary) -> bool:
	if not data.has("physical_items"): return true
	var ledger=data.physical_items
	if not ledger is Dictionary or not valid_ground(ledger) or not ledger.get("bags") is Dictionary or not ledger.get("members") is Dictionary or ledger.bags.size()>64: return false
	for token in ledger.bags:
		if not token is String or token.length()!=64 or not ledger.bags[token] is Dictionary or ledger.bags[token].size()>128: return false
		for key in ledger.bags[token]:
			var amount=ledger.bags[token][key]
			if not key is String or not (amount is int or amount is float) or not is_finite(float(amount)) or amount!=floor(amount) or amount<0 or amount>10000: return false
	for id in ledger.members:
		if not id is String or not id.is_valid_int() or not ledger.members[id] is String or not ledger.bags.has(ledger.members[id]): return false
	var book=ledger.get("repair_issues",{})
	if not book is Dictionary: return false
	for owner in book:
		var n=book[owner]
		if not ledger.bags.has(owner) or not (n is int or n is float) or not is_finite(n) or n!=floor(n) or n<1 or n>6: return false
	return preload("res://scripts/campaign/fleet_load.gd").valid(data) and preload("res://scripts/campaign/drone_link.gd").valid(ledger)
