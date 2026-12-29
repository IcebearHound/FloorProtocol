extends RefCounted
## Optional orders have their own ledger and visitor; story tasks never consume it.
const Carton=preload("res://scripts/campaign/post_carton.gd")
const Print=preload("res://scripts/campaign/parcel_print.gd")
const Accounts=preload("res://scripts/campaign/phone_accounts.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Market=preload("res://scripts/campaign/phone_market.gd")
const SHIPPING=2
const EXPRESS=88
const Route=preload("res://scripts/campaign/airlift_route.gd")
var flights=Route.new()
var flight_status: Label
var flight_order=0
const RUSH="five_express_box"
# v1 orders retain their original unit prices, including equipment refunds.
const LEGACY={"water":2,"food":2,"bread":3,"battery":2,"parts":2,"aid":2,"camera":3,"powerbank":8,"spiderbot":12}
const ACTOR="optional_courier"
const PICKUP="five_extra_pickup"
const PACKAGE="five_extra_package"
const WAIT_SECONDS=18.0
const OBSERVE_SECONDS=1.2
const WINDOWS=["D2-02","D2-03","D3-02","D3-03","D4-02"]
const AISLES={"补给":["water","bread","battery","drone","parts","powerbank","camera","spiderbot"],
	"餐食":["food","dumplings","noodle_soup","pizza","sandwich","muffin","curry"],
	"医护":["bandage","aid","medicine","defibrillator"]}
const GOODS=AISLES["补给"]+AISLES["餐食"]+AISLES["医护"]
var aisle="补给"
var rush_box: Node3D
var rush_label: Label3D
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var parcel: Node3D
var label: Label3D
var carried: Node3D
var grip
var carried_id=""
var carried_label: Label3D
var station_parcel: Node3D
var station_label: Label3D
var reader: Label3D
var observed={}

static func initial() -> Dictionary:
	return {"cart":{},"revision":0,"serial":0,"orders":[],"visit":{}}
static func state(data: Dictionary) -> Dictionary:
	if not data.five_day.has("delivery"): data.five_day["delivery"]=initial()
	return data.five_day.delivery
static func selling(data: Dictionary) -> bool:
	return data.get("stage","")=="home" and int(data.day)<5 and data.five_day.has("order")
static func operating(data: Dictionary) -> bool:
	return data.get("stage","")=="home" and int(data.day)<5
static func total_owned(data: Dictionary,item: String) -> int:
	return int(data.supplies.get(item,0))+int(data.five_day.get("world",{}).get("reserve",{}).get("goods",{}).get(item,0))
static func available(data: Dictionary,item: String,extra: int=1) -> bool:
	if item not in GOODS: return false
	var s=state(data); var count=total_owned(data,item)+int(s.cart.get(item,0))+extra
	for row in s.orders:
		if row.status not in ["claimed","refunded"]: count+=int(row.goods.get(item,0))
	if item=="spiderbot": return not data.spiderbot.get("owned",false) and count<=1
	return count<=12
static func add(model,item: String) -> String:
	if not selling(model.data): return "普通网购次晨到驿站；首单核验后可下单，第五天停供。已付订单与停供退款记录保留。"
	if not available(model.data,item): return "已有物资、购物车与待领取货物合计已达上限；机器狗已有时无需重复购买。"
	var s=state(model.data); s.cart[item]=int(s.cart.get(item,0))+1; s.revision+=1
	return "已加入额外订单购物车，尚未扣款。"
static func remove(model,item: String) -> String:
	var s=state(model.data)
	if not s.cart.has(item): return "购物车已经更新。"
	s.cart[item]-=1
	if s.cart[item]<=0: s.cart.erase(item)
	s.revision+=1; return "已移除一件。"
static func checkout(model,revision: String,express: bool=false) -> String:
	var d=model.data; var s=state(d)
	if not selling(d): return "现在不再接普通外地订单；已付货物与社区现货记录仍保留。"
	if not revision.is_valid_int() or int(revision)!=int(s.revision): return "队友已修改购物车，请核对后再付款。"
	if s.cart.is_empty(): return "购物车为空。"
	if s.orders.size()>=60: return "订单记录已满，请使用已有物资。"
	var cost=total(s.cart,express)
	for item in s.cart:
		if not available(d,item,0): return "已有物资或待取货数量已变化，请调整购物车。"
	# The first torch and fixed camera/glass order remain affordable.
	if int(d.funds)-cost<39 and needs_lamp(d): return "请留出首晚手电筒的 ¥39。"
	if int(d.funds)<cost: return "余额不足，含运费合计 ¥%s。"%cost
	s.serial+=1; d.funds-=cost
	var number="HY-EX-%s-%03d"%[str(d.five_day.codes.order),int(s.serial)]
	s.orders.append({"id":s.serial,"number":number,"day":int(d.day),"delivery_day":int(d.day)+(0 if express else 1),"goods":s.cart.duplicate(),"paid":cost,"tariff":3 if express else 2,"express":express,"status":"express" if express else "ordered","attempts":0,"payer_wallet":model.wallet_actor})
	s.cart={}; s.revision+=1
	if express: Route.dispatch(s.orders.back(),d.total_time)
	if not d.has("wallet_log"): d.wallet_log=[]
	d.wallet_log.append({"day":d.day,"title":("无人机急送 · " if express else "网购 · ")+number+"（含运费）","delta":-cost,"balance":d.funds})
	if d.wallet_log.size()>100: d.wallet_log.pop_front()
	mirror_checkpoint(model,-cost)
	if express: return "已付 ¥%d（含无人机急送 ¥%d）· %s 从驿站起飞，约 8 秒到达住宅上空。"%[cost,EXPRESS,number]
	return "订单 "+number+" 已付款 ¥%s；第%s天到驿站，默认自提。需送到门口请用原通讯录预约，来访仍需核验。"%[cost,int(d.day)+1]
static func order(data: Dictionary,id: int) -> Dictionary:
	for row in state(data).orders:
		if int(row.id)==id: return row
	return {}
static func arrive(model) -> bool:
	var changed=false; var d=model.data
	for row in state(d).orders:
		if row.status=="ordered" and int(d.day)>=int(row.delivery_day): row.status="station"; changed=true
	return changed
static func describe(goods: Dictionary) -> String:
	var names=[]
	for key in goods: names.append(Catalog.title(key)+" ×"+str(goods[key]))
	return "、".join(names)
static func claim(model,row: Dictionary) -> String:
	if not operating(model.data): return "当前配送与驿站领取已停止。未领取的额外订单含运费退款。"
	if row.is_empty() or row.status not in ["station","door","express"]: return "没有可以领取的订单；无需重复付款。"
	var d=model.data; var equipment_credit=0; var granted=row.goods.duplicate()
	for item in row.goods:
		if item=="spiderbot" and d.spiderbot.get("owned",false):
			equipment_credit=unit_price(row,"spiderbot"); granted.erase(item)
		if item!="spiderbot" and total_owned(d,item)+int(row.goods[item])>12: return "共用库存已满，订单原样保留，腾出空间后再领取。"
		var cp=d.get("checkpoint",{})
		if item!="spiderbot" and cp.has("five_day") and total_owned(cp,item)+int(row.goods[item])>12: return "这批物资暂无法全部收妥，请先完成当前行动再来领取；货物继续为你保留。"
	if equipment_credit>0:
		if not refund(model,row,equipment_credit,"已有设备抵扣 "): return "设备款未能退回，货物保留在原处。"
		row["equipment_credit"]=equipment_credit
	for item in granted:
		if item=="spiderbot": d.spiderbot.owned=true; d.spiderbot.packed=true
		else: d.supplies[item]=int(d.supplies.get(item,0))+int(granted[item])
	row.status="claimed"; mirror_checkpoint(model,0,granted)
	var receipt=describe(granted)+" 已放进共用物资" if not granted.is_empty() else ""
	if equipment_credit>0: receipt+=(" · " if not receipt.is_empty() else "")+"已有机器狗，¥%s 已原路退回"%equipment_credit
	return receipt
# A teammate can collect the order. Both duplicate equipment credits and
# cancellations belong to the original buyer, never to the hands at the desk.
static func refund(model,row: Dictionary,amount: int,reason: String) -> bool:
	var payer=str(row.get("payer_wallet",""))
	if payer.is_empty(): payer=model.local_wallet_token
	var states=[model.data]
	if model.data.get("checkpoint",{}).has("five_day"): states.append(model.data.checkpoint)
	var title=reason+str(row.number)
	if payer.is_empty():
		# A pre-wallet save still has a single communal balance.
		for data in states:
			data.funds+=amount
			if not data.has("wallet_log"): data.wallet_log=[]
			data.wallet_log.append({"day":data.day,"title":title,"delta":amount,"balance":data.funds})
			if data.wallet_log.size()>100: data.wallet_log.pop_front()
		return true
	# A retry can have a different balance. Stage only the affected wallets;
	# a refused credit must not consume the goods or credit either one twice.
	var pending=[]
	for data in states:
		var staged={"day":data.day,"personal_wallets":{}}
		var saved=data.get("personal_wallets",{}).get(payer)
		if saved!=null: staged.personal_wallets[payer]=saved.duplicate(true)
		if not Accounts.credit(staged,payer,amount*100,title) or not Accounts.valid(staged): return false
		pending.append(staged.personal_wallets[payer])
	for i in states.size():
		if not states[i].has("personal_wallets"): states[i].personal_wallets={}
		states[i].personal_wallets[payer]=pending[i]
	return true

static func mirror_checkpoint(model,funds_delta: int=0,goods: Dictionary={}):
	# Keep paid entitlements through a later story retry without changing its
	# event, actor positions or story completion. Unclaimed goods remain real.
	var cp=model.data.get("checkpoint",{})
	if not cp.has("five_day"): return
	model.settle_wallet()
	# Money can cross wallets via gifts, shared collateral or a transfer.
	# A paid checkpoint must not restore one half of that transaction.
	if not model.wallet_actor.is_empty():
		for key in ["personal_wallets","watch_round","gifts","gift_serial","upgrades"]:
			if model.data.has(key):
				var value=model.data[key]
				cp[key]=value.duplicate(true) if value is Array or value is Dictionary else value
	var ledger=state(model.data).duplicate(true); ledger.visit={}
	for row in ledger.orders:
		if row.status in ["queued","reserved","door"]: row.status="station"
	cp.five_day["delivery"]=ledger
	if model.wallet_actor.is_empty(): cp.funds=int(cp.funds)+funds_delta
	if funds_delta!=0 and not model.data.get("wallet_log",[]).is_empty():
		if not cp.has("wallet_log"): cp.wallet_log=[]
		cp.wallet_log.append(model.data.wallet_log[-1].duplicate(true))
		if cp.wallet_log.size()>100: cp.wallet_log.pop_front()
	for item in goods:
		if item=="spiderbot": cp.spiderbot.owned=true; cp.spiderbot.packed=true
		else: cp.supplies[item]=int(cp.supplies.get(item,0))+int(goods[item])
	if cp.five_day.get("world",{}).has("actors"):
		cp.five_day.world.actors.erase(ACTOR)
		var hunts=cp.five_day.world.get("door_hunts",{})
		if ACTOR in hunts.get("home_door",{}).get("keys",[]): hunts.erase("home_door")
static func public_ledger(ledger: Dictionary) -> Dictionary:
	var view=ledger.duplicate(true)
	view.get("visit",{}).erase("mimic")
	for row in view.get("orders",[]): row.erase("payer_wallet")
	return view
static func unit_price(row: Dictionary,item: String) -> int:
	return int(LEGACY.get(item,-1)) if not row.has("tariff") else int(Catalog.DEFINITIONS[item].price)
static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("cart") is Dictionary or not value.get("orders") is Array or not value.get("visit") is Dictionary: return false
	if value.orders.size()>60: return false
	for field in ["revision","serial"]:
		if not integer(value.get(field),0,100000): return false
	if not valid_goods(value.cart,true): return false
	var seen=[]
	for row in value.orders:
		if not row is Dictionary or not integer(row.get("id"),1,100000) or row.id in seen or row.id>value.serial: return false
		seen.append(row.id)
		if not row.get("number") is String or not row.number.begins_with("HY-EX-") or not valid_goods(row.get("goods"),false): return false
		if row.has("tariff") and row.tariff!=2 and row.tariff!=3: return false
		if row.get("tariff")==3:
			var stamp=row.get("flight_at")
			if not row.get("express",false)==true or not (stamp is float or stamp is int) or not is_finite(stamp) or stamp<0: return false
		elif row.has("flight_at") or row.get("status")=="airborne": return false
		var express=row.get("express",false)
		if not express is bool or (express and not row.has("tariff")): return false
		if express:
			if row.get("status") not in ["express","claimed","refunded","airborne"]: return false
		elif row.get("status") not in ["ordered","station","queued","reserved","door","claimed","refunded"]: return false
		if not integer(row.get("day"),1,4) or row.get("delivery_day")!=row.day+(0 if express else 1) or not integer(row.get("attempts"),0,10000): return false
		if not integer(row.get("paid"),2,1000000): return false
		var paid=(EXPRESS if row.get("tariff")==3 else 50) if express else SHIPPING
		for item in row.goods:
			if unit_price(row,item)<0: return false
			paid+=unit_price(row,item)*int(row.goods[item])
		if int(row.paid)!=paid: return false
		if row.has("payer_wallet") and (not row.payer_wallet is String or row.payer_wallet.length() not in [0,64]): return false
		if row.has("equipment_credit") and (row.status!="claimed" or row.equipment_credit!=unit_price(row,"spiderbot") or not row.goods.has("spiderbot")): return false
		if row.has("station_examined") and not row.station_examined is bool: return false
	var visit=value.visit
	if not visit.is_empty():
		if not integer(visit.get("order"),1,100000) or visit.order not in seen or not visit.get("mimic") is bool: return false
		if not visit.get("examined") is bool or not visit.get("checked") is bool or not visit.get("event") is String or visit.event not in WINDOWS: return false
	return true
static func integer(value: Variant,low: int,high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=low and value<=high
static func valid_goods(value: Variant,empty: bool) -> bool:
	if not value is Dictionary or value.size()>GOODS.size() or (not empty and value.is_empty()): return false
	for item in value:
		if item not in GOODS or not integer(value[item],1,1 if item=="spiderbot" else 12): return false
	return true

func setup(world):
	w=world; c=w.c
	var desk=c.targets.parcel_desk; var at=desk.global_position-c.ORIGIN+Carton.SCALE_CENTER+Vector3.UP*.124
	var approach=desk.get_parent().to_global(desk.get_meta("approach",desk.position))-c.ORIGIN
	w.anchor(PICKUP,"额外订单 · 驿站自提",at,approach)
	var doorstep=w.visitors.doorstep()
	# Separate from both the mandatory delivery and a possibly hostile visitor.
	var rush=w.visitors.doorstep(true)
	w.anchor(RUSH,"无人机急送",rush-Vector3.UP*.19,rush+Vector3(0,-.3,1))
	c.targets[RUSH].get_child(0).shape.size=Vector3(.52,.4,.35)
	rush_box=Carton.order(.5); w.root.add_child(rush_box)
	rush_box.position=rush-Vector3.UP*.259
	rush_box.rotation.y=PI
	rush_label=Print.new().attach(rush_box,false,"无人机急送",.5)
	w.anchor(PACKAGE,"预约包裹",doorstep-Vector3.UP*.19,doorstep+Vector3(0,-.3,1))
	c.targets[PACKAGE].get_child(0).shape.size=Vector3(.52,.4,.35)
	parcel=Carton.order(.5); w.root.add_child(parcel)
	parcel.position=doorstep-Vector3.UP*.259
	label=Print.new().attach(parcel,false,"HY-EX-0000-000",.5)
	station_parcel=Carton.order(.45); w.root.add_child(station_parcel)
	station_parcel.position=at
	c.targets[PICKUP].get_child(0).shape.size=Vector3(.47,.43,.34)
	var toward=approach-at
	station_parcel.rotation.y=atan2(-toward.x,-toward.z)
	station_label=Print.new().attach(station_parcel,false,"HY-EX-0000-000",.45)
	if c.game.authority: state(c.model.data)
func restore(): flights.clear(); rush_box=null; rush_label=null; reader=null; parcel=null; label=null; grip=null; carried=null; carried_id=""; carried_label=null; station_parcel=null; station_label=null; observed.clear()
func safe_window(data: Dictionary) -> bool:
	if not operating(data) or data.five_day.event not in WINDOWS: return false
	for key in data.five_day.get("world",{}).get("actors",{}):
		if key==ACTOR: continue
		var actor=data.five_day.world.actors[key]
		if actor.get("chasing",false): return false
		# Delivery windows start on D2. Completed D1 actors may retain a
		# historical departure pose beside the side window in older saves.
		if (key in ["fake_courier","real_courier","hospital_logistics"] or str(key).begins_with("group_")) and actor.get("phase","") not in ["left","departed"]: return false
	return true
func dispatch(model,id: int) -> String:
	var d=model.data; var s=state(d); var row=order(d,id)
	if not operating(d): return "第五天配送暂停；已付订单保留，不扣掉真实货物。"
	if row.is_empty() or row.status!="station": return "该订单尚未到站、已经预约，或已领取。"
	if not safe_window(d) or not s.visit.is_empty():
		row.status="queued"; mirror_checkpoint(model)
		return "预约已登记，当前门口正在忙。将等主线来访结束后的白天安全时段依次送来；货物仍由驿站保管，可随时取消预约自提。"
	return launch(model,row)
func launch(model,row: Dictionary) -> String:
	var d=model.data; var s=state(d)
	if not s.visit.is_empty(): return "已有一位预约来访正在处理，请先核验、签收或拒收。"
	var rng=RandomNumberGenerator.new(); rng.randomize()
	var mimic=int(row.attempts)==0 and rng.randf()<.5
	row.attempts+=1; row.status="reserved"
	s.visit={"order":int(row.id),"mimic":mimic,"examined":false,"checked":false,"event":str(d.five_day.event),"box":"旧食品保温箱" if mimic else "灰纸箱"}
	w.spawn_actor(ACTOR,4,c.Layout.home_point(c,"Visitor")-c.ORIGIN+Vector3(0,0,5),"arriving")
	mirror_checkpoint(model)
	return "已用原通讯录预约 "+row.number+"。请在门内核对面单、实物与站点记录；开门本身不会自动签收。"
func phone_allowed(id: int) -> bool:
	var p=c.game.players.get(id)
	return is_instance_valid(p) and not p.downed and not p.hidden and not p.traversing and c.phone_power.online(id)
func reachable(id: int,key: String) -> bool:
	var p=c.game.players.get(id); var target=c.targets.get(key)
	var reach=2.2 if key in [PICKUP,PACKAGE,RUSH] else c.Reach.RANGE
	return is_instance_valid(p) and not p.downed and not p.hidden and not p.traversing and is_instance_valid(target) and c.Reach.accessible(p,target,reach)
func optical_props() -> Dictionary:
	var s=c.public.five_day.get("delivery",initial()); var visit=s.visit
	if visit.is_empty(): return {}
	var rows=s.orders.filter(func(row): return int(row.id)==int(visit.order))
	if rows.is_empty(): return {}
	return {"box":parcel,"label":label} if rows[0].status=="door" else {"box":carried,"label":carried_label}
func seeing_label(id: int,key: String,face: Label3D) -> bool:
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or not is_instance_valid(face) or not face.is_visible_in_tree() or not reachable(id,key): return false
	if p.local and c.game.ui_block: return false
	var eye=p.global_position+Vector3.UP*1.5; var direction=face.global_position-eye
	if direction.length_squared()<.01: return true
	var forward=Vector3(0,0,-1).rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var query=PhysicsRayQueryParameters3D.create(eye,face.global_position,9); query.exclude=[p.get_rid()]
	return forward.dot(direction.normalized())>.94 and p.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
func observe(delta: float) -> bool:
	var d=c.model.data; var s=state(d); var changed=false
	if not operating(d): observed.clear(); return false
	var rows=s.orders.filter(func(row): return row.status=="station")
	var first=rows[0] if not rows.is_empty() else {}
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,""))
		if token.is_empty(): continue
		var source="station/"+str(first.get("id",0))+"/"+token
		if not first.is_empty() and not first.get("station_examined",false) and seeing_label(int(id),PICKUP,station_label):
			observed[source]=float(observed.get(source,0))+clampf(delta,0,.25)
			if float(observed[source])>=OBSERVE_SECONDS: first["station_examined"]=true; changed=true
		else: observed.erase(source)
		if s.visit.is_empty() or s.visit.examined: continue
		var row=order(d,int(s.visit.order)); var actor=d.five_day.world.actors.get(ACTOR,{})
		if row.is_empty() or row.status not in ["reserved","door"] or actor.get("chasing",false) or actor.get("phase","") not in ["waiting","backing","leaving","left"]: continue
		var optical=w.visitors.peek.observing(int(id),"extra/"+str(row.id))
		var physical=row.status=="door" and seeing_label(int(id),PACKAGE,label)
		source="door/"+str(row.id)+"/"+token
		if optical or physical:
			observed[source]=float(observed.get(source,0))+clampf(delta,0,.25)
			if float(observed[source])>=OBSERVE_SECONDS:
				s.visit.examined=true; s.visit["observed"]=clue(d); c.model.fact("extra_waybill_"+str(row.id)+"_"+str(row.attempts),"现场面单",str(s.visit.observed)); changed=true
		else: observed.erase(source)
	return changed
func request(id: int,value: String,station: String):
	var d=c.model.data; var s=state(d); var verb=value.get_slice(":",0); var argument=value.get_slice(":",1); var response=""; var title="预约包裹"
	if verb in ["add","remove","checkout","express","dispatch","cancel","callback"] and not phone_allowed(id): c.send_message(id,"请用有电且联网的随身手机联系原站点。"); return
	if verb in ["add","remove","checkout","express"]:
		response=add(c.model,argument) if verb=="add" else remove(c.model,argument) if verb=="remove" else checkout(c.model,argument,verb=="express")
	elif verb=="rush":
		if station!=RUSH or not reachable(id,RUSH): c.send_message(id,"请到自家门外，靠近无人机急送纸箱。"); return
		var row=first_express(s)
		if row.is_empty() or str(int(row.id))!=argument: return
		title="急送签收 · "+str(row.number)
		response=claim(c.model,row)
	elif verb=="dispatch":
		arrive(c.model); response=dispatch(c.model,int(argument))
	elif verb=="cancel":
		var row=order(d,int(argument))
		if row.is_empty() or row.status!="queued": response="当前没有等待中的预约。到门口的来访请现场拒收。"
		else: row.status="station"; response="已取消等待中的预约，原货可到驿站自提。"; mirror_checkpoint(c.model)
	elif verb=="pickup":
		if not operating(d) or station!=PICKUP or not reachable(id,PICKUP): c.send_message(id,"请在开放的驿站柜台前领取订单。"); return
		var row=order(d,int(argument))
		if row.is_empty() or row.status!="station": c.send_message(id,"本单不在柜台待取。请先正常取消或拒收预约来访，原货随后回站。"); return
		var waiting=s.orders.filter(func(entry): return entry.status=="station")
		if waiting.is_empty() or int(waiting[0].id)!=int(row.id) or not row.get("station_examined",false): c.send_message(id,"先看清柜台上这只箱子的面单。"); return
		title="自提 · "+str(row.number)
		response=claim(c.model,row)
	elif verb in ["examine","reject","admit","callback","door_claim"]:
		if s.visit.is_empty(): c.send_message(id,"当前没有额外预约来访。"); return
		var visit=s.visit; var row=order(d,int(visit.order)); var actor=d.five_day.world.actors.get(ACTOR,{})
		var retained=not visit.mimic and row.status=="door" and actor.get("phase","") in ["waiting","leaving","left"]
		if not operating(d) or (visit.event!=d.five_day.event and not retained): c.send_message(id,"剧情与配送时段已更新，请关闭旧面板重新核对订单。"); return
		if row.status in ["claimed","refunded"] and verb!="callback": c.send_message(id,"该订单已经完成，不能再次领取或退回驿站。"); return
		if actor.get("chasing",false) and verb!="callback": c.send_message(id,"来人还在追。避开它的视线，躲好十秒。"); return
		if verb!="callback" and (station not in ["visitor","home_door",PACKAGE] or not reachable(id,station)): c.send_message(id,"请到原家门内侧或实际门边包裹前操作。"); return
		if actor.get("phase","") not in ["waiting","backing","leaving","left"]: c.send_message(id,"来人还在路上或危险尚未隔断，请先保持距离。"); return
		match verb:
			"examine": return # Only real sight or the native Q optical session records the waybill.
			"callback":
				visit.checked=true
				response="这单还在我手边。没派人去啊。" if visit.mimic else "派出去了。灰纸箱，写着 House，单号 "+row.number+"。"
				response+="\n"+describe(row.goods)
				c.model.fact("extra_callback_"+str(row.id)+"_"+str(row.attempts),"原通讯录 · 快递站",response)
			"reject":
				actor.chasing=false; actor.phase="leaving"; row.status="station"; response="货留在驿站了。可自提或再约，不用再付。"; mirror_checkpoint(c.model)
			"admit":
				if visit.mimic:
					if actor.phase!="waiting" or row.status!="reserved": return
					w.Hunt.admit(w,[ACTOR],id)
					response="门外那人冲进来了。真货还在驿站。"
				else:
					w.set_door("home_door",true,id)
					response="快递员：箱子放这儿了，我往后退，你自己核对。"
			"door_claim":
				if station!=PACKAGE or not reachable(id,PACKAGE): c.send_message(id,"请到门边实际灰纸箱前取件。"); return
				if visit.mimic or row.status!="door": c.send_message(id,"包装与订单不符，无法签收。本单真实货物仍在驿站。"); return
				if not visit.examined or not visit.checked: c.send_message(id,"请先查看面单并用原站点号码核对本次配送。"); return
				if actor.get("phase","") not in ["waiting","leaving","left"]: c.send_message(id,"先等快递员放下箱子并实际后退。"); return
				title="签收 · "+str(row.number)
				response=claim(c.model,row)
				if row.status=="claimed" and actor.get("phase","")!="left": actor.phase="leaving"
	else: return
	if verb=="callback":
		c.send_message(id,response,"parcel_callback")
		c.model.record_activity("驿站回电",response,id,station)
	elif verb=="reject":
		c.send_message(id,response,"parcel_return")
		c.model.record_activity("预约包裹",response,id,station)
	elif verb=="admit" and not s.visit.mimic:
		c.model.record_dialogue("快递员",response.trim_prefix("快递员："),id,station)
	else:
		# Shopping confirmations are receipts, not another actor's spoken line.
		c.send_message(id,response,"activity")
		c.model.record_activity(title,response,id,station)
	w.commit()
	if verb in ["express","rush"] and is_instance_valid(rush_box): refresh_express(state(d))
	if c.panel.visible and c.modal_key in [PICKUP,"visitor",PACKAGE]: c.open_panel(c.modal_key)
	elif c.panel.visible and c.modal_key=="handbook": c.handbook.open(c.handbook.page,false)
func clue(data: Dictionary) -> String:
	var s=state(data); var row=order(data,int(s.visit.get("order",0)))
	if row.is_empty(): return "暂无包裹。"
	return "门外保温箱：旧食品面单，速冻披萨。来人：借个箱子装的，你先开门。\n你的订单："+describe(row.goods)+"；单号 "+row.number if s.visit.mimic else "灰纸箱：House · "+row.number+"。\n面单货物："+describe(row.goods)+"。快递员愿意放下箱子，退到门外小路等候。"
static func first_express(s: Dictionary) -> Dictionary:
	for row in s.get("orders",[]):
		if row.status=="express": return row
	return {}

func hint(key: String) -> String:
	if key==RUSH and operating(c.public):
		var row=first_express(c.public.five_day.get("delivery",{}))
		if not row.is_empty(): return "[ E ] 取无人机急送  ·  "+str(row.number)
	if key==PICKUP and operating(c.public):
		var boxes=c.public.five_day.get("delivery",initial()).orders.filter(func(row):return row.status=="station")
		if boxes.is_empty(): return "[ Q ] 查待取件"
		return ("[ E ] 取柜台包裹" if boxes[0].get("station_examined",false) else "看清纸箱面单")+"   [ Q ] 看取件联"
	if key==PACKAGE:
		var visit=c.public.five_day.get("delivery",{}).get("visit",{})
		if not visit.is_empty():
			return ("[ E ] 取门边包裹" if visit.get("examined",false) else "看清纸箱面单")+"   [ Q ] 核对面单"
	return ""
func input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_E,KEY_Q]: return false
	var key=c.aim()
	if key not in [PICKUP,PACKAGE,RUSH] or hint(key).is_empty(): return false
	if key==RUSH:
		if code!=KEY_E: return false
		c.request("five_delivery","rush:"+str(int(first_express(c.public.five_day.delivery).id)),RUSH)
		return true
	if code==KEY_E:
		if key==PACKAGE: c.request("five_delivery","door_claim",PACKAGE)
		else:
			for row in c.public.five_day.get("delivery",initial()).orders:
				if row.status=="station": c.request("five_delivery","pickup:"+str(row.id),PICKUP); break
		return true
	if code==KEY_Q: c.open_panel(key); return true
	return false
func panel(key: String) -> bool:
	var s=c.public.five_day.get("delivery",initial())
	if key in [PICKUP,PACKAGE]:
		if not c.actions.gathering: preload("res://scripts/campaign/waybill_face.gd").new().open(self,key)
		return true
	if key!="visitor" or s.visit.is_empty(): return false
	if not c.actions.gathering:
		c.build_peephole()
		c.paragraph("先跟站里对一下单号。")
	var actor=c.public.five_day.world.actors.get(ACTOR,{})
	if actor.get("phase","")=="arriving": c.paragraph("脚步正在靠近，请稍等。")
	else:
		if s.visit.examined and not c.actions.gathering:
			# Display only observed text, never the host's hidden classification.
			c.paragraph(str(s.visit.get("observed","已看清，记录见手机。")))
		c.option("独立回拨原快递站号码","five_delivery","callback","phone")
		c.option("保持关门，拒收来访","five_delivery","reject",key)
	return true
func end_hunt():
	var d=c.model.data; var s=state(d)
	d.five_day.world.actors[ACTOR].phase="leaving"
	if s.visit.is_empty(): return
	var row=order(d,int(s.visit.order))
	if row.status not in ["claimed","refunded"]: row.status="station"
	mirror_checkpoint(c.model)

func tick(delta: float):
	var d=c.model.data; var s=state(d); var changed=arrive(c.model)
	if operating(d) and Route.advance(s.orders,d.total_time):
		changed=true
		for peer in c.game.players: c.send_message(peer,"无人机已放下包裹 · 到家门垫旁按 E 取件","activity")
	if observe(delta): changed=true
	# An old save may retain a completed D1 departure stuck at the boarded
	# side window. Retire that past-day actor, never an active chase.
	if int(d.day)>=2:
		for key in ["aunt","repair"]:
			var old=d.five_day.world.actors.get(key,{})
			if old.get("phase","")=="leaving" and not old.get("chasing",false): old.phase="left"; changed=true
	if not s.visit.is_empty():
		var row=order(d,int(s.visit.order)); var actor=d.five_day.world.actors.get(ACTOR,{})
		if actor.get("chasing",false): pass # An event transition cannot cancel a live pursuit.
		elif not operating(d) or s.visit.event!=d.five_day.event:
			if operating(d) and not s.visit.mimic and row.status=="door" and not actor.get("chasing",false):
				# A delivered box stays on the real porch after the daytime event.
				if actor.get("phase","")!="left": actor.phase="left"; changed=true
			else:
				if row.status not in ["claimed","refunded"]: row.status="station"
				if not actor.is_empty(): actor.phase="left"; actor.chasing=false
				s.visit={}; changed=true
		elif actor.get("phase","")=="waiting" and s.visit.mimic and c.model.flag("home_door_open"):
			w.Hunt.opened(w,"home_door")
			if actor.chasing: changed=true
		elif actor.get("phase","")=="left":
			if row.status!="door":
				if row.status not in ["claimed","refunded"]: row.status="station"
				s.visit={}; changed=true
		if not s.visit.is_empty() and s.visit.examined: s.visit["observed"]=clue(d)
	if not operating(d):
		for row in s.orders:
			if row.status not in ["claimed","refunded"]:
				if not refund(c.model,row,int(row.paid),"配送停供退款 "): continue
				row.status="refunded"; mirror_checkpoint(c.model); changed=true
	elif s.visit.is_empty() and safe_window(d):
		for row in s.orders:
			if row.status=="queued": launch(c.model,row); changed=true; break
	if changed: w.commit()
func move(body: CharacterBody3D,actor: Dictionary,delta: float):
	var s=state(c.model.data); var visit=s.visit
	if visit.is_empty(): actor.phase="left"; return
	var goal=c.Layout.home_point(c,"Visitor"); body.travel_speed=1.5
	if actor.phase=="arriving" and visit.mimic: goal.z+=.39
	if actor.phase in ["backing","leaving"]: goal+=Vector3(0,0,8 if actor.phase=="leaving" and not visit.mimic else 4)
	if actor.phase in ["arriving","backing","leaving"]:
		body.travel(c,goal,delta)
		if body.near(goal,.5):
			if actor.phase=="arriving":
				c.game.sound.spatial("door",body.global_position,-25)
				actor.phase="waiting" if visit.mimic else "backing"
				if not visit.mimic: order(c.model.data,int(visit.order)).status="door"
			elif actor.phase=="backing": actor.phase="waiting"; actor["delivery_wait_seconds"]=0.0
			else: actor.phase="left"
	else:
		body.moving=false
		if actor.phase=="waiting": body.rotation.y=PI
		if actor.phase=="waiting" and not visit.mimic:
			actor["delivery_wait_seconds"]=minf(WAIT_SECONDS,float(actor.get("delivery_wait_seconds",0))+clampf(delta,0,.25))
			if float(actor.delivery_wait_seconds)>=WAIT_SECONDS: actor.phase="leaving"
func refresh_express(s: Dictionary):
	var rush=first_express(s)
	rush_box.visible=operating(c.public) and not rush.is_empty()
	c.targets[RUSH].collision_layer=4 if rush_box.visible else 0
	if rush_box.visible: rush_label.text="急送 "+str(rush.number).right(8)

func flight_tick(dt: float):
	flights.draw(self,dt)
	if is_instance_valid(flight_status):
		var current=order(c.public,flight_order)
		if current.get("status")=="airborne":
			var t=Route.progress(current,c.public.total_time)
			flight_status.text="驿站起飞   →   住宅上空   ·   约 %d 秒"%ceili(Route.OVERHEAD-t) if t<Route.OVERHEAD else "正在降落   ·   约 %d 秒后可取"%maxi(1,ceili(Route.TOUCHDOWN-t))
		elif current.get("status")=="express" and c.panel.visible and c.modal_key=="handbook" and c.handbook.page=="shop":
			flight_status=null
			c.handbook.open("shop",false)

func visuals():
	if not is_instance_valid(parcel): return
	var s=c.public.five_day.get("delivery",initial()); var station=s.orders.filter(func(row):return row.status=="station")
	var visit=s.visit; var actor=c.public.five_day.world.actors.get(ACTOR,{})
	refresh_express(s)
	var door=not visit.is_empty() and s.orders.any(func(row):return int(row.id)==int(visit.order) and row.status=="door")
	c.targets[PICKUP].collision_layer=4 if operating(c.public) and not station.is_empty() else 0
	c.targets[PACKAGE].collision_layer=4 if operating(c.public) and door else 0
	parcel.visible=operating(c.public) and door
	if parcel.visible:
		var row=s.orders.filter(func(row):return int(row.id)==int(visit.order))[0]
		label.text=row.number
	station_parcel.visible=operating(c.public) and not station.is_empty()
	if station_parcel.visible: station_label.text=station[0].number
	# During a streamed load the desk arrives after the delivery anchors.
	if not is_instance_valid(reader): reader=c.map.get_node_or_null("Dispatch/Counter/Readout")
	if is_instance_valid(reader):
		var story=c.public.five_day
		var code=""
		# The display confirms the SMS only after the player opens it.
		# Other orders retain their full number on the actual shipping slip.
		if story.event=="D1-02" and story.done.has("sms") and not story.done.has("parcel"):
			code=str(story.codes.parcel)
		elif station_parcel.visible:
			code=str(station[0].number).right(8)
		if reader.text!=code: reader.text=code
	var body=w.actors.get(ACTOR)
	if is_instance_valid(body) and body.visible and not visit.is_empty():
		# The observed package description is part of the visible scene, not an
		# identity flag. Before examination both visitors have neutral UI labels.
		var kind="food" if visit.get("box","")=="旧食品保温箱" else "paper"
		var contents=kind+"/"+str(visit.order)
		if carried_id!=contents or not is_instance_valid(carried):
			if is_instance_valid(carried): carried.queue_free()
			carried=preload("res://scripts/campaign/five_day_assets.gd").instantiate("insulated_box") if kind=="food" else Carton.order(.5)
			body.add_child(carried)
			carried.position=Vector3(0,1.047,.376) if kind=="food" else Vector3(0,1.196,.376)
			if kind=="food": carried.rotation.x=-.14
			carried_id=contents
			var order_number=s.orders.filter(func(row):return int(row.id)==int(visit.order))[0].number
			carried_label=Print.new().attach(carried,kind=="food",order_number,.5)
			if not is_instance_valid(grip) or grip.actor!=body.avatar:
				grip=preload("res://scripts/campaign/linen_grip.gd").new()
				grip.bind(body.avatar,Vector3(.262,1.22,.32))
		carried.visible=not door and not actor.get("chasing",false) and actor.phase not in ["leaving","left"]
		if is_instance_valid(grip): grip.active=carried.visible

func product(apps,grid: GridContainer,item: String,data: Dictionary,count: int):
	var slot=VBoxContainer.new(); slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slot.add_theme_constant_override("separation",1); grid.add_child(slot)
	var title=Catalog.title(item)
	var price=Catalog.DEFINITIONS[item].price
	var button=apps.action(slot,"",c.request.bind("five_delivery","add:"+item,"phone_shop"))
	button.accessibility_name="加入："+title+" · ¥"+str(price)
	button.tooltip_text=button.accessibility_name
	button.icon=Catalog.ui_icon(item); button.expand_icon=true
	button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width",62)
	button.custom_minimum_size=Vector2(0,78)
	button.disabled=not apps.phone.online() or not available(data,item)
	if count>0: button.add_theme_stylebox_override("normal",apps.Glass.style("selected",8))
	var short_name={"powerbank":"充电宝","spiderbot":"检修机器狗"}.get(item,title)
	var caption=apps.text(slot,short_name,15); caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var controls=HBoxContainer.new(); slot.add_child(controls)
	controls.add_theme_constant_override("separation",2)
	if count>0:
		var less=apps.action(controls,"−",c.request.bind("five_delivery","remove:"+item,"phone_shop"))
		less.accessibility_name="移除："+title
		less.disabled=not apps.phone.online()
		less.custom_minimum_size=Vector2(32,34); less.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var amount=apps.text(controls,"×%s"%count if count>0 else "¥%s"%price,16,apps.ACCENT)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	amount.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var more=apps.action(controls,"+",c.request.bind("five_delivery","add:"+item,"phone_shop"))
	more.custom_minimum_size=Vector2(32,34); more.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	more.accessibility_name="再加一件"+title if count>0 else "加购"+title
	more.disabled=button.disabled
	if count>0:
		caption.text+="  ¥%s"%price
	elif item=="powerbank":
		caption.text+=" · 2 次"

func show_order(apps,row: Dictionary):
	var body=VBoxContainer.new()
	body.add_theme_constant_override("separation",6)
	c.panel_body.add_child(body)
	Market.Slip.new().stamp(body,row)
	if not operating(c.public): return
	if row.status=="airborne":
		var message=apps.text(body,"驿站无人机正在送货",16,apps.ACCENT)
		if not is_instance_valid(flight_status) or not flight_status.is_inside_tree() or int(row.id)>flight_order:
			flight_status=message; flight_order=int(row.id)
	elif row.status=="express":
		apps.text(body,"已到家门口  ·  对准急送箱按 E 取件",16,apps.ACCENT)
	elif row.status=="station":
		var choices=apps.row(body)
		var track=apps.action(choices,"导航自提",func():c.handbook.tracked_place=PICKUP; c.handbook.map_route_mode="task"; apps.phone.open("map",false),"map")
		track.accessibility_name="地图追踪自提 "+row.number
		var send=apps.action(choices,"预约送货",c.request.bind("five_delivery","dispatch:"+str(row.id),"phone"))
		send.accessibility_name="原站点预约送货 "+row.number
		send.disabled=not apps.phone.online()
	elif row.status=="queued":
		var cancel=apps.action(body,"取消预约，改为自提",c.request.bind("five_delivery","cancel:"+str(row.id),"phone"))
		cancel.accessibility_name="取消预约，改为自提 "+row.number

func render_shop(apps):
	var data=c.public; var s=data.five_day.get("delivery",initial())
	var live=selling(data)
	var newest=int(s.orders[-1].id) if not s.orders.is_empty() else 0
	var focus=int(s.visit.get("order",newest))
	if live and not s.cart.is_empty():
		var cost=total(s.cart)
		Market.Tray.new().fill(c.panel_body,s.cart,SHIPPING,cost)
		var available_cents=c.social.cents()
		var hold=needs_lamp(data)
		var enough=available_cents>=cost*100+(3900 if hold else 0)
		var text="次日自提   ·   支付 ¥%d"%cost
		if not enough:
			text="首晚手电筒需留 ¥39" if hold and available_cents>=cost*100 else "还差 "+Accounts.money(cost*100-available_cents)
		# Bind the revision shown in THIS tray. A later remote edit must not
		# silently retarget the click to a different team order.
		var button=apps.action(c.panel_body,text,c.request.bind("five_delivery","checkout:"+str(s.revision),"phone_shop"))
		button.accessibility_name="支付额外订单 ¥%s"%cost if enough else text
		button.theme_type_variation="PhonePrimary"
		button.disabled=not apps.phone.online() or not enough
		var rush_cost=total(s.cart,true)
		var express=apps.action(c.panel_body,"无人机急送 ¥%d   ·   共付 ¥%d"%[EXPRESS,rush_cost],c.request.bind("five_delivery","express:"+str(s.revision),"phone_shop"))
		express.name="ExpressCheckout"
		express.disabled=not apps.phone.online() or available_cents<rush_cost*100+(3900 if hold else 0)
	if focus>0:
		var featured=order(data,focus)
		if not featured.is_empty(): show_order(apps,featured)
	if not s.visit.is_empty():
		var verify=apps.action(c.panel_body,"回拨原驿站核验",c.request.bind("five_delivery","callback","phone"),"call")
		verify.accessibility_name="独立回拨本次预约的原快递站号码"
		if s.visit.get("observed","")!="": apps.text(c.panel_body,"现场记录："+str(s.visit.observed))
	if live:
		if s.cart.is_empty():
			var head=apps.row(c.panel_body)
			apps.text(head,"全队购物车",18,apps.ACCENT)
			var fare=apps.text(head,"自提 ¥%s  /  无人机 ¥%d"%[SHIPPING,EXPRESS],15,apps.MUTED)
			fare.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		apps.tabs(c.panel_body,AISLES.keys(),aisle,func(value): aisle=value; apps.phone.open("shop",false))
		if aisle=="补给":
			apps.text(c.panel_body,"飞行无人机  ·  快速航拍、悬停监控、运货。签收后打开手机「无人机」。",15,apps.MUTED)
		var grid=GridContainer.new(); grid.columns=3
		grid.add_theme_constant_override("h_separation",7); grid.add_theme_constant_override("v_separation",7)
		c.panel_body.add_child(grid)
		for item in AISLES[aisle]: product(apps,grid,item,data,int(s.cart.get(item,0)))
	elif operating(data):
		apps.text(c.panel_body,"首单核验后，可加购补给。",16,apps.MUTED)
	elif not s.orders.is_empty():
		apps.text(c.panel_body,"未领取的包裹已连同运费退款。",16,apps.MUTED)
	if s.orders.size()>1:
		apps.text(c.panel_body,"其他包裹",18,apps.ACCENT)
		for i in range(s.orders.size()-1,-1,-1):
			if int(s.orders[i].id)!=focus: show_order(apps,s.orders[i])

static func total(cart: Dictionary,express: bool=false) -> int:
	var cost=EXPRESS if express else SHIPPING
	for item in cart: cost+=int(Catalog.DEFINITIONS[item].price)*int(cart[item])
	return cost

static func needs_lamp(data: Dictionary) -> bool:
	return int(data.day)==1 and int(data.supplies.get("flashlight",0))<=0
