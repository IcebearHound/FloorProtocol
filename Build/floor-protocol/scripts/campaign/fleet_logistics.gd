extends RefCounted
## Host-side handover. The wire carries a device key and intent, never
## a quantity, destination, owner token, charge or mass.
const LoadBay=preload("res://scripts/campaign/fleet_load.gd")
const Items=preload("res://scripts/campaign/item_catalog.gd")
const DOG=LoadBay.BOT

static func lock(c,key: String,data: Dictionary) -> String:
	if int(data.get("day",1))>=5: return "街区运送已结束"
	if key==DOG:
		var s=data.get(DOG,{})
		if s.get("destroyed",false): return "已失联"
		if not s.get("owned",true) or s.get("packed",true) or not s.get("paired",false) or not is_instance_valid(c.spiderbot.actor): return "请先在充电座部署机器狗"
		if LoadBay.reserved(data): return "任务专用托架 · 普通货物已退回"
		if data.get("window_transfer_active",false) or not c.spiderbot.window_transfer.is_empty() or s.speed>=.1: return "等机器狗停稳后再装卸"
	else:
		var ride=c.rides.vehicles.get(key)
		if ride==null: return "请先调出车辆"
		if ride.occupied() or ride.rolling(): return "停车下车后再装卸"
		if c.rides.service.busy(key): return "请先归还油枪"
	return ""

static func nearby(c,key: String,p) -> bool:
	var eye=p.global_position+Vector3.UP*(1.05 if p.crouching else 1.53)
	var body=c.spiderbot.actor if key==DOG else c.rides.vehicles[key].body
	var target=body.global_position+Vector3.UP*(.27 if key==DOG else .84 if LoadBay.kind(key)=="motorcycle" else .19)
	if LoadBay.kind(key)=="car":
		var v=c.rides.vehicles[key]
		var local=v.frame.affine_inverse()*p.global_position
		target=v.frame*Vector3(clampf(local.x,-.82,.82),.79,clampf(local.z,0.,v.footprint.end.z-.12))
	if absf(body.global_position.y-p.global_position.y)>.64 or eye.distance_to(target)>2.32: return false
	var test=PhysicsRayQueryParameters3D.create(eye,target,9,[p.get_rid(),body.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(test).is_empty()

static func remote(c,data: Dictionary,id: int) -> bool:
	var s=data.spiderbot
	if not c.spiderbot.local_link(id) or s.battery<=0.: return false
	var drivers=s.get("inputs",{})
	return drivers.is_empty() or drivers.has(str(id))

# Pick only a loose, ordinary package inside the real gripper's reach.
static func pickup(c,data: Dictionary,p) -> String:
	var actor=c.spiderbot.actor
	var at=actor.global_position+Vector3.UP*.26
	var forward=-actor.global_basis.z
	var best=""
	var reach=.95
	var rows=data.physical_items.get("ground",{})
	for id in rows:
		var row=rows[id]
		if row.region!="home" or not LoadBay.GRAMS.has(row.item) or row.has("owner") or row.has("charge") or row.has("unit"): continue
		var dest=c.game.ground.position(row)+Vector3.UP*.07
		var gap=at.distance_to(dest)
		if gap>=reach or absf(at.y-dest.y)>.4 or at.direction_to(dest).dot(forward)<.3: continue
		if not c.game.ground.line(p,at,dest).is_empty(): continue
		best=id; reach=gap
	return best

static func deposit(c,ledger: Dictionary,p,item: String) -> bool:
	var rows=ledger.get("ground",{})
	var dog=c.spiderbot.actor
	if rows.size()>=c.game.ground.LIMIT or c.five_day.seventh.inside(dog.global_position): return false
	var yaw=wrapf(dog.rotation.y,-PI,PI)
	var point=c.game.ground.landing_at(p,rows,item,dog.global_position+Vector3.UP*.28,yaw)
	if point.is_empty(): return false
	var serial=int(ledger.get("ground_serial",0))+1
	rows[str(serial)]={"at":point,"region":"home","item":item,"yaw":yaw}
	ledger["ground"]=rows; ledger["ground_serial"]=serial
	return true

static func request(c,id: int,key: String,detail: String):
	if not c.aircraft.available(id) or c.life_view.sleeping or not c.furniture.session(id).is_empty(): return
	var p=c.game.players[id]
	if p.lift_riding or p.dev_flying or p.dev_noclip or p.revive_target or not p.hold_key.is_empty() or p.monitor or p.carrying_cargo() or c.Household.carrying(c.public,id): return
	if p.inventory.busy(p) and p.inventory.action not in ["equip","bag"]: return
	var data=c.model.data
	if key!=DOG and not data.get("watch_round",{}).has(key): return
	var ledger=data.physical_items
	var verb=detail.get_slice(":",0)
	var item=detail.get_slice(":",1)
	if detail!="%s:%s:%d"%[verb,item,LoadBay.revision(data)]:
		c.send_message(id,"货单已更新，请重新选择。"); return
	if not LoadBay.GRAMS.has(item): return
	var blocked=lock(c,key,data)
	if blocked!="": c.send_message(id,blocked); return
	if verb in ["pick","drop"]:
		if key!=DOG or not remote(c,data,id) or not c.spiderbot.actor.grounded(): c.send_message(id,"检查机器狗的电量、连接和停放位置。"); return
	elif not nearby(c,key,p):
		c.send_message(id,"请走到设备旁，与自己的背包交接。"); return
	var rows=LoadBay.hold(data,key)
	var message=""
	match verb:
		"load","pick":
			if not LoadBay.fits(key,rows,item): c.send_message(id,"件数或载重已达上限。"); return
			if verb=="load":
				if not c.game.ground.remove(p,{"item":item}): c.send_message(id,"你的背包里没有这件货物。"); return
				if p.inventory.equipped==item and ledger.bags[c.member_tokens[id]].get(item,0)==0:
					p.inventory.equipped="none"
					c.remember_member(id,false)
			else:
				var target=pickup(c,data,p)
				if target=="" or ledger.ground[target].item!=item: c.send_message(id,"请对准前方一米内的货物。"); return
				ledger.ground.erase(target); ledger.ground_serial+=1
			rows.append({"item":item,"owner":c.member_tokens[id]})
			message="已装载 · "
		"take","drop":
			var i=rows.find_custom(func(entry): return entry.item==item)
			if i<0: return
			if verb=="take":
				if not c.game.ground.restore(p,{"item":item}): return
				message="已收入背包 · "
			else:
				if not deposit(c,ledger,p,item): c.send_message(id,"这里放不下，请将机器狗移到空地。"); return
				message="已放在机器狗旁 · "
			rows.remove_at(i)
		_: return
	if not ledger.has("freight"): ledger.freight={}
	if rows.is_empty(): ledger.freight.erase(key)
	else: ledger.freight[key]=rows
	LoadBay.changed(ledger)
	if key==DOG: c.spiderbot.mark_action(id,message+Items.title(item))
	c.send_message(id,message+Items.title(item))
	c.five_day.commit()
