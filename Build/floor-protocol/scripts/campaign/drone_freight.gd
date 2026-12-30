extends RefCounted
## Only loose, transferable quest stock. Tethered props, personal documents,
## the 101 parcel and the hospital trolley retain their own carriers.
const STORY=["sealed_file","cloth","portable_power","alley_module","wedge","repair_stock","fixed_alarm"]
const LINEN="five_linen_drop"
const REACH=2.6

static func aboard(ledger: Dictionary,item: String) -> bool:
	for row in ledger.get("airlift",{}).values():
		if row.get("load")==item: return true
	return false

# The display and the host resolve the same destination. Only the host can
# accept a handoff, from its saved aircraft pose, never a client hit point.
static func station(c,view: Dictionary,item: String) -> String:
	var archive=c.State.Civic.Archive
	if item=="" or item==archive.FILE:
		var job=archive.state(view)
		if not archive.open(view) or job.get("paid",false): return ""
		if item=="" and job.get("step")==0: return archive.ROOM
		if item==archive.FILE and job.get("step")==1: return archive.DESK
	if item=="cloth":
		var f=view.five_day
		if f.event=="D3-01" and f.done.has("donate") and not f.done.has("place") and f.world.get("hospital_visit",{}).get("verified",false):
			return LINEN
	return ""

static func approach(c,p,view: Dictionary,item: String,at: Vector3) -> Dictionary:
	var key=station(c,view,item)
	if key=="": return {}
	var target=c.targets.get(key)
	if not is_instance_valid(target) or not target.is_visible_in_tree(): return {}
	var offset=target.global_position-at
	var range_xz=Vector2(offset.x,offset.z).length()
	if item=="" and offset.length()>6.: return {}
	var label="门外绿箱" if key==LINEN else "红灯下的档案箱" if item=="" else "廊下交接桌"
	var reason=""
	if key==LINEN and view.five_day.world.actors.get("hospital_logistics",{}).get("phase")!="backed_off":
		reason="等后勤人员退到台阶外"
	elif key==LINEN and not view.flags.get("home_door_open",false):
		reason="先打开前门"
	elif range_xz>1.05: reason="靠近"+label
	elif offset.y>-.28: reason="升到"+label+"上方"
	elif offset.y< -REACH: reason="降到交接点上方 2.6 米内"
	elif target.collision_layer==0 or not c.game.ground.line(p,at,target.global_position+Vector3.UP*.12).is_empty():
		reason="交接点被挡住了"
	return {"key":key,"label":label,"offset":offset,"reason":reason}

static func exchange(link,p,row: Dictionary,key: String):
	if row.get("phase")!="manual": return
	var c=link.c
	var id=p.peer_id
	var at=c.ORIGIN+link.point(row)
	var offer=approach(c,p,c.model.data,row.load,at)
	if offer.is_empty() or offer.key!=key:
		c.send_message(id,"交接点已变化，货物仍在原处。"); return
	if offer.reason!="": c.send_message(id,offer.reason); return
	var who={"id":id,"token":c.member_tokens[id],"station":key,"airlift":true,"online":c.game.players.keys()}
	if key==LINEN:
		who.station="linen_drop"
		c.five_day.finish_task("D3-01","place",who)
		return
	who["job_room_valid"]=c.Layout.active(c) and c.Layout.job_space(c,key,c.targets[key].global_position)
	var before=row.load
	c.model.act("civic_work",key,who)
	if before==row.load: c.send_message(id,"这里暂时不能交接档案箱。"); return
	c.send_message(id,"已接取 07 号箱 · 飞往廊下交接桌" if before=="" else "07 号箱已送达 · 回头看看暗房")
	c.five_day.commit()
