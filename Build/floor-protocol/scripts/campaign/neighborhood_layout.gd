extends RefCounted
## The authored neighbourhood is the authority for spatial data. Game systems
## resolve named anchors rather than assuming a particular apartment floor.
const SCENE="res://scenes/neighborhood/huaiyin_v6.scn"
const REVISION="huaiyin-v6"
const HOUSES=["HouseA"]
const HOME_KEYS=["bath_storage","journal","phone","pantry","bed","bath","pipe","vent","television","computer","wardrobe","fridge","portable_radio","spider_dock","home_door","bath_door","bedroom_door","hall_door","visitor"]
const CAMERA_NAMES={"entry":"门前","living":"客厅","elevator":"房屋北侧","backyard":"后院","south":"房屋西南侧","west":"房屋西侧"}
static func active(c) -> bool:
	return c.map_kind=="home" and is_instance_valid(c.map) and c.map.get_meta("layout_revision","") in ["v090-neighborhood","huaiyin-v6",REVISION]
static func base_key(key: String) -> String:
	if key=="bed_room_1" or key=="bed_room_2": return "bed"
	return key.get_slice(":",1) if key.begins_with("HouseB:") or key.begins_with("HouseA:") else key
static func scoped(house: String,key: String) -> String:
	return key if house=="HouseA" else house+":"+key
static func house_for_key(key: String) -> String:
	return "HouseB" if key.begins_with("HouseB:") else "HouseA"
static func balanced_assignments(peer_ids: Array) -> Dictionary:
	return stable_assignments(peer_ids,{})
static func night_locked(data: Dictionary) -> bool:
	return data.get("five_day",{}).get("event","") in ["D4-03","D4-04"]
static func valid_night_home(home: Variant,rooms: Array) -> bool:
	if not home is Dictionary or home.get("house","")!="HouseA": return false
	var slot=home.get("slot"); var room=home.get("room")
	if not (slot is int or slot is float) or not (room is int or room is float): return false
	if not (is_finite(float(slot)) and is_finite(float(room)) and float(slot)==floorf(float(slot)) and float(room)==floorf(float(room)) and int(slot)>=0 and int(slot)<8 and int(room)==int(slot)%3): return false
	# JSON room numbers are floats until campaign load normalizes the document.
	# Array.has/in compares Variant types, so compare legal numeric values here.
	return rooms.any(func(value): return (value is int or value is float) and float(value)==float(room))
static func valid_night_snapshot(intrusion: Variant) -> bool:
	if not intrusion is Dictionary: return false
	if not intrusion.has("night_housing"): return true
	var snapshot=intrusion.night_housing; var rooms=intrusion.get("rooms")
	if not snapshot is Dictionary or snapshot.size()>8 or not rooms is Array or rooms.size()>3: return false
	var found=[]
	for room in rooms:
		if not (room is int or room is float) or not is_finite(float(room)) or float(room)!=floorf(float(room)) or int(room)<0 or int(room)>2 or int(room) in found: return false
		found.append(int(room))
	var used=[]
	for token in snapshot:
		if not token is String or token.is_empty() or token.length()>64 or not valid_night_home(snapshot[token],found): return false
		var slot=int(snapshot[token].slot)
		if slot in used: return false
		used.append(slot)
	return true
static func night_housing(c) -> Dictionary:
	if not night_locked(c.model.data): return {}
	var intrusion=c.model.data.five_day.get("world",{}).get("intrusion",{})
	if intrusion.is_empty(): return {}
	var rooms=intrusion.get("rooms",[])
	if not rooms is Array: return {}
	if intrusion.get("night_housing") is Dictionary: return intrusion.night_housing
	# Legacy saves have no immutable attendance snapshot. Recover only identities
	# with an unambiguous saved bed in an already threatened room. An online
	# identity is direct evidence; conflicting historical occupants wait safely.
	var recovered={}; var used={}; var candidates={}
	var housing=c.model.data.get("housing",{})
	for id in c.game.players:
		var token=str(c.member_tokens.get(id,"")); var home=housing.get(str(id),{})
		if token.is_empty() or not valid_night_home(home,rooms) or used.has(int(home.slot)): continue
		recovered[token]=home.duplicate(true); used[int(home.slot)]=true
	for token in c.model.data.get("members",{}):
		var member=c.model.data.members[token]; var home=member.get("home",{})
		if recovered.has(token) or not valid_night_home(home,rooms) or used.has(int(home.slot)) or member.get("identity",{}).is_empty(): continue
		var slot=int(home.slot)
		if not candidates.has(slot): candidates[slot]=[]
		candidates[slot].append({"token":token,"home":home})
	for slot in candidates:
		if candidates[slot].size()==1:
			var row=candidates[slot][0]; recovered[row.token]=row.home.duplicate(true)
	intrusion["night_housing"]=recovered
	return recovered
static func night_admission(c,token: String) -> bool:
	if not night_locked(c.model.data): return true
	var snapshot=night_housing(c); var hashed=token.sha256_text()
	var rooms=c.model.data.five_day.get("world",{}).get("intrusion",{}).get("rooms",[])
	return snapshot.has(hashed) and valid_night_home(snapshot[hashed],rooms)
static func frozen_assignments(ids: Array,preferred: Dictionary) -> Dictionary:
	var result={}; var used=[]
	for id in ids:
		var home=preferred.get(str(id),{})
		if not valid_night_home(home,[0,1,2]) or int(home.slot) in used: continue
		result[str(id)]=home.duplicate(true); used.append(int(home.slot))
	return result
static func assignment(c,id: int) -> Dictionary:
	return c.public.get("housing",{}).get(str(id),balanced_assignments(c.game.players.keys()).get(str(id),{"house":"HouseA","slot":0,"room":0}))
static func stable_assignments(ids: Array,preferred: Dictionary) -> Dictionary:
	var ordered=ids.duplicate(); ordered.sort(); var result={}; var used=[]
	var capacity=[ceili(ordered.size()/3.0),ceili(maxi(0,ordered.size()-1)/3.0),floori(ordered.size()/3.0)]
	var counts=[0,0,0]
	for id in ordered:
		var old=preferred.get(str(id),{}); var slot=int(old.get("slot",-1)); var room=slot%3
		if old.get("house","")!="HouseA" or slot<0 or slot>=8 or slot in used or counts[room]>=capacity[room]: continue
		used.append(slot); counts[room]+=1; result[str(id)]={"house":"HouseA","slot":slot,"room":room}
	for id in ordered:
		if result.has(str(id)): continue
		for slot in 8:
			var room=slot%3
			if slot in used or counts[room]>=capacity[room]: continue
			used.append(slot); counts[room]+=1; result[str(id)]={"house":"HouseA","slot":slot,"room":room}; break
	return result
static func assign(c):
	if not c.game.authority: return
	preload("res://scripts/campaign/campaign_space.gd").migrate(c,c.model.data)
	var before=c.model.data.get("housing",{}).duplicate(true)
	var preferred=before.duplicate(true)
	for id in c.game.players:
		var saved=c.model.data.get("members",{}).get(c.member_tokens.get(id,""),{})
		if not preferred.has(str(id)) and saved.has("home"): preferred[str(id)]=saved.home
	preload("res://scripts/campaign/shared_home.gd").migrate(c.model.data)
	if night_locked(c.model.data):
		var snapshot=night_housing(c)
		for id in c.game.players:
			var token=c.member_tokens.get(id,"")
			if snapshot.has(token): preferred[str(id)]=snapshot[token]
		c.model.data.housing=frozen_assignments(c.game.players.keys(),preferred)
	else:
		c.model.data.housing=stable_assignments(c.game.players.keys(),preferred)
	if c.model.data.housing!=before:
		c.model.data.revision=int(c.model.data.get("revision",0))+1
		c.public.revision=c.model.data.revision
	var revision=str(c.map.get_meta("layout_revision",REVISION))
	if c.model.data.get("layout_revision","")!=revision:
		# Preserve carried goods and quest progress while relocating legacy floor
		# drops to the new arrival foyer, where they can always be recovered.
		var cargo=c.model.data.get("cargo",{})
		if not cargo.is_empty():
			var at=c.map.to_local(home_point(c,"EntryInside"))
			cargo.position=[at.x,at.y,at.z]
	c.model.data.layout_revision=revision
	c.model.data.companion_spawns={}
	for kind in preload("res://scripts/campaign/companion_rules.gd").KINDS:
		var at=c.map.to_local(companion_anchor(c,kind))
		c.model.data.companion_spawns[kind]=[at.x,at.y,at.z]
	c.public=c.model.public_view()
	for id in c.game.players:
		var old=before.get(str(id),{}); var next=assignment(c,id)
		if old.is_empty() or old==next: continue
		var p=c.game.players[id]
		if old.get("house","")!=next.house and (old.house=="HouseB" or contains_home(c,p.global_position,old.house)):
			c.rehouse_player(id,spawn(c,id))
		c.send_message(id,"入住分配已调整：卧室 %s · 休息位 %s。手机联机管理可查看。"%[int(next.room)+1,int(next.slot)+1])
static func house_node(c,house: String="HouseA") -> Node3D:
	return c.map.get_node_or_null("Buildings/"+house)
static func anchor(c,path: String,fallback: Vector3=Vector3.ZERO) -> Vector3:
	var n=c.map.get_node_or_null(path) if is_instance_valid(c.map) else null
	return n.global_position if n is Node3D else c.ORIGIN+fallback
static func companion_anchor(c,kind: String) -> Vector3:
	# Older baked neighbourhoods have only the original two pet markers.
	# Derive the third spawn from the boarding transform until re-authored.
	if kind=="shepherd" and not c.map.has_node("PetBoarding/shepherd"):
		var boarding=c.map.get_node_or_null("PetBoarding") as Node3D
		if boarding: return boarding.to_global(Vector3(3,.04,1.5))
	return anchor(c,"PetBoarding/"+kind)
static func home_point(c,key: String,house: String="HouseA") -> Vector3:
	return anchor(c,"Buildings/"+house+"/Gameplay/"+key)
static func spawn(c,id: int) -> Vector3:
	var home=assignment(c,id); var path="Buildings/"+home.house+"/Spawns/Slot"+str(home.slot)
	if c.map.has_node(path): return anchor(c,path)
	return anchor(c,"Buildings/"+home.house+"/Spawn")
static func bathroom_spawn(c,id: int) -> Vector3:
	var home=assignment(c,id)
	return anchor(c,"Buildings/"+home.house+"/Gameplay/BathroomSpawns/Slot"+str(home.slot))
static func occupied_houses(c) -> Array:
	var result=[]
	for id in c.game.players:
		var house=assignment(c,id).house
		if house not in result: result.append(house)
	return result
static func contains_home(c,pos: Vector3,house: String="") -> bool:
	for key in HOUSES if house.is_empty() else [house]:
		var n=house_node(c,key)
		if not n: continue
		var at=n.to_local(pos)
		var bounds: AABB=n.get_meta("home_bounds",AABB(Vector3(-7.6,-.2,-9.85),Vector3(15.2,3.1,19.65)))
		if bounds.has_point(at): return true
	return false
static func in_bathroom(c,pos: Vector3,house: String="HouseA") -> bool:
	var n=house_node(c,house)
	if not n: return false
	var bounds: AABB=n.get_meta("bathroom_bounds",AABB(Vector3(.65,-.2,-5.2),Vector3(6.8,2.95,2.8)))
	return bounds.has_point(n.to_local(pos))
static func resident_home(c,index: int) -> Vector3:
	return anchor(c,"Buildings/SixTwelve/Shopkeeper" if index==3 else "Buildings/NPCResidence/Resident"+str(index))
static func job_space(c,key: String,at: Vector3) -> bool:
	var target=c.targets.get(key)
	if not is_instance_valid(target) or not target.has_meta("work_building") or not target.has_meta("work_bounds"): return false
	var building=c.map.get_node_or_null(target.get_meta("work_building"))
	return building!=null and target.get_meta("work_bounds").has_point(building.to_local(at))
static func camera_label(key: String) -> String:
	if key in ["room0","room1","room2","garage","yard"]: return {"room0":"西卧室门外","room1":"南卧室门外","room2":"北卧室门外","garage":"车库出口","yard":"侧院"}[key]
	var home="B 栋" if key.begins_with("b_") else "A 栋"
	var location=key.trim_prefix("b_")
	return home+" · "+str(CAMERA_NAMES.get(location,location))
static func camera_allowed(key: String) -> bool:
	return CAMERA_NAMES.has(key)
static func camera_views(c) -> Dictionary:
	var result={}
	for home in HOUSES:
		var n=house_node(c,home)
		if not n: continue
		for m in n.get_node("CameraMounts").get_children():
			var key={"foyer":"entry","north":"elevator"}.get(str(m.name),str(m.name))
			if home=="HouseB": key="b_"+key
			var subject=n.to_global(m.get_meta("look_at"))
			var yaw=deg_to_rad(float(c.public.get("cameras",{}).get(key,{}).get("yaw",0)))
			result[key]=[m.global_position,m.global_position+(subject-m.global_position).rotated(Vector3.UP,yaw)]
	if c.five_day.enabled():
		var group=c.five_day.group_visit
		result.entry=[c.ORIGIN+group.CAMERA_AT,c.ORIGIN+group.CAMERA_LOOK]
		result.merge(c.five_day.preparation.surveillance.views())
	return result
