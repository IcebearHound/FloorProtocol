extends RefCounted
## Existing bedside objects move one at a time; host state owns their custody.
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Motion=preload("res://scripts/actor_motion.gd")
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
const KEYS={"medical_kit":"five_care_kit","dressing":"five_care_dressing","water":"five_care_water","dirty_canvas":"five_care_canvas"}
const NAMES={"medical_kit":"密封医疗包","dressing":"密封敷料","water":"饮水","dirty_canvas":"污染帆布"}
var _care: WeakRef
var care:
	get: return _care.get_ref() if _care else null
var homes={}
var clean_points={}
var resting_bases={}
func setup(owner):
	_care=weakref(owner)
	# Use the original hospital kit already in the bathroom reserve.
	var kit=care.w.preparation.reserve.kit
	if is_instance_valid(kit):
		care.models.medical_kit.queue_free(); care.models.medical_kit=kit
	var water=load("res://assets/nutrition/bottle.glb").instantiate(); care.w.root.add_child(water)
	var bounds=preload("res://scripts/asset_library.gd").new().bounds(water)
	water.scale=Vector3.ONE*(.22/maxf(.01,bounds.size.y)); care.models.water=water
	# Functional interaction height stays on care.surface. Physical supplies
	# use the actual washer top and exact transformed original mesh vertices.
	var top=care.lamp_support.end.y+.001
	for item in KEYS: resting_bases[item]=care.models[item].basis
	var stock=care.models.medical_kit.position
	var kit_box=mesh_bounds(care.models.medical_kit)
	var stock_floor=kit_box.position.y if is_instance_valid(kit) else top
	for row in [["medical_kit",stock],["dressing",stock+Vector3(.28,0,0)],["water",stock+Vector3(-.26,0,0)],["dirty_canvas",care.surface+Vector3(0,.02,0)]]:
		var model=care.models[row[0]]
		if row[0]!="medical_kit" or not is_instance_valid(kit):
			model.position=Vector3.ZERO; var b=mesh_bounds(model)
			var at=Vector3(row[1].x,stock_floor,row[1].z) if row[0]!="dirty_canvas" else row[1]
			model.position=at-Vector3(b.get_center().x,b.position.y,b.get_center().z)
		homes[row[0]]=model.position
		care.w.anchor(KEYS[row[0]],NAMES[row[0]],model.position+Vector3(0,.10,0),care.w.approach("pipe")-care.c.ORIGIN)
		care.c.targets[KEYS[row[0]]].get_child(0).shape.size=Vector3(.17,.18,.17)
	clean_points={"medical_kit":Vector3(care.surface.x-.12,top,care.surface.z-.10),"dressing":Vector3(care.surface.x+.15,top,care.surface.z+.10),"water":Vector3(care.surface.x+.14,top,care.surface.z-.15),"dirty_canvas":care.dirty}
	for item in KEYS:
		var model=care.models[item]; var old=model.position; model.position=Vector3.ZERO
		var b=mesh_bounds(model); model.position=old
		clean_points[item]-=Vector3(b.get_center().x,b.position.y,b.get_center().z)
	care.w.anchor("five_care_dirty","污染物放置处",care.dirty+Vector3(0,.14,0),care.w.approach("pipe")-care.c.ORIGIN)
	care.c.targets.five_care_dirty.get_child(0).shape.size=Vector3(.32,.22,.32)
func state() -> Dictionary: return care.state().get("supplies",{})
func ensure():
	var s=care.state()
	if s.has("supplies"): return
	var placed=bool(s.get("clean",false)) and bool(s.get("dirty_separated",false)) or bool(s.get("opened",false))
	var layout={}
	for item in KEYS: layout[item]={"mode":("dirty" if item=="dirty_canvas" else "clean") if placed else "stock","holder":""}
	s["supplies"]=layout
## Supplies in a hand/on the washer are not also in the ordinary stock total.
static func water_count(view: Dictionary) -> int:
	var s=view.get("five_day",{}).get("world",{}).get("medical_care",{})
	return Reserve.total(view,"water")+(1 if s.get("water_reserved",false) and not s.get("water_spent",false) else 0)
func available(item: String) -> bool:
	return item!="water" or water_available(care.c.model.data,care.state())
static func water_available(view: Dictionary,s: Dictionary) -> bool:
	return not s.get("comfort",false) and not s.get("water_spent",false) and water_count(view)>0
func release_water():
	# The giver may be a different player from the patient. Never leave
	# an empty bottle equipped after drinking or returning the staged stock.
	var token=state().get("water",{}).get("holder","")
	if token.is_empty(): return
	for peer in care.c.game.players:
		var p=care.c.game.players[peer]
		if care.c.member_tokens.get(peer,"")==token and p.inventory.equipped=="care_water":
			p.inventory.equipped="none"

func return_unused_water():
	var s=care.state()
	if not s.get("water_reserved",false) or s.get("water_spent",false): return
	var owner=str(s.get("water_owner",""))
	var reserve=care.w.preparation.reserve
	# Return personal water to the same token even if its peer disconnected.
	# Legacy staged water has no source; use the shared shelf if it fits.
	if owner.is_empty() and reserve.amount()>=Reserve.CAPACITY:
		owner=str(s.get("supplies",{}).get("water",{}).get("holder",""))
		if owner.length()!=64: owner=str(care.c.model.data.five_day.injury.token)
	if owner.is_empty():
		var goods=reserve.state().goods
		goods.water=int(goods.get("water",0))+1
	else:
		var data=care.c.model.data
		var bag=Physical.bag(data,owner)
		bag.water=int(bag.get("water",0))+1
		data.supplies.water=int(data.supplies.get("water",0))+1
	release_water()
	s.water_reserved=false; s.erase("water_owner")
	if s.get("supplies",{}).has("water"): s.supplies.water={"mode":"stock","holder":""}
func carried(token: String,layout: Dictionary={}) -> String:
	var rows=state() if layout.is_empty() else layout
	for item in rows:
		if rows[item].get("mode","")=="held" and rows[item].get("holder","")==token: return item
	return ""
static func destination(item: String,key: String,clean: bool) -> bool:
	return key=="five_care_dirty" if item=="dirty_canvas" else key=="five_medical_surface" and clean
func ready() -> bool:
	return state().get("medical_kit",{}).get("mode","")=="clean" and state().get("dressing",{}).get("mode","")=="clean"
func request(id: int,key: String):
	var c=care.c; var f=c.model.data.five_day
	if f.event!="D5-07": return
	ensure()
	var target=c.targets.get(key); var p=c.game.players.get(id)
	if not is_instance_valid(p) or not is_instance_valid(target) or p.downed or p.hidden or p.traversing or not c.Reach.accessible(p,target): return
	var token=str(c.member_tokens.get(id,"")); var held=carried(token); var s=care.state()
	if token.length()!=64: return
	var physical=Physical
	if not physical.aimed(p,target,4.6): return
	if not held.is_empty():
		if not physical.held(c,id,physical.CARE[held]): c.send_message(id,"先从背包选中用品，拿在手里再对准交接处按 E。"); return
		# The original stock position remains reachable while its object is in
		# this player's hand, including interrupted/older saved pickup states.
		if key==KEYS[held]:
			p.inventory.equipped="none"
			state()[held]={"mode":"stock","holder":""}; p.avatar.play_action("offer",.8); care.w.commit(); return
		if not destination(held,key,s.get("clean",false)):
			c.send_message(id,"污染帆布放到另一侧；密封用品和饮水放到洁净台面。也可放回原处。" if s.get("clean",false) else "先把"+NAMES[held]+"放回原处，再把台上的污染帆布放到另一侧。"); return
		p.inventory.equipped="none"
		state()[held]={"mode":"dirty" if held=="dirty_canvas" else "clean","holder":""}
		p.avatar.play_action("offer",.8)
		if held=="dirty_canvas":
			s.dirty_separated=true
			var who={"id":id,"token":token,"online":c.game.players.keys(),"station":"medical_surface","all_here":false}
			care.w.finish_task("D5-07","surface",who)
	else:
		var item=str(KEYS.find_key(key))
		if item not in KEYS or not available(item) or state()[item].mode=="held" or s.get("consumed",false) and item in ["medical_kit","dressing"]: return
		if item=="dirty_canvas" and state()[item].mode=="dirty": return
		if item=="water" and not s.get("water_reserved",false):
			var reserve=care.w.preparation.reserve.state().goods
			if int(reserve.get("water",0))>0: reserve.water-=1
			else:
				var bag=physical.bag(c.model.data,token)
				if int(bag.get("water",0))<=0:
					c.send_message(id,"储备架和你的背包没有饮水；请带水的队友拿出饮水。"); return
				bag.water-=1; c.model.data.supplies.water-=1
				s["water_owner"]=token
			s.water_reserved=true
		state()[item]={"mode":"held","holder":token}; p.avatar.play_action("carry",1.0)
		if item=="medical_kit": care.w.preparation.reserve.state().gear.medical_kit=false
	care.w.commit()
func input(event: InputEvent) -> bool:
	if care.c.public.five_day.event!="D5-07" or not event is InputEventKey or not event.pressed or event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code!=KEY_E: return false
	var key=care.c.aim(); var layout=care.c.public.five_day.world.get("medical_care",{}).get("supplies",{})
	var token=Identity.token(care.c,care.c.game.local_player.peer_id)
	if key in KEYS.values() or key=="five_care_dirty" or key=="five_medical_surface" and not carried(token,layout).is_empty():
		care.c.request("five_medical","move:"+key); return true
	return false
func hint(key: String) -> String:
	if care.c.public.five_day.event!="D5-07": return ""
	var layout=care.c.public.five_day.world.get("medical_care",{}).get("supplies",{})
	var held=carried(Identity.token(care.c,care.c.game.local_player.peer_id),layout)
	if not held.is_empty() and key==KEYS[held]: return "[ E ] 放回"+NAMES[held]
	if not held.is_empty():
		if not destination(held,key,care.c.public.five_day.world.get("medical_care",{}).get("clean",false)):
			if key in KEYS.values()+["five_care_dirty","five_medical_surface"]:
				return "把污染帆布放到污染处" if held=="dirty_canvas" else "先腾出洁净台面；用品可放回原处" if not care.c.public.five_day.world.get("medical_care",{}).get("clean",false) else "把"+NAMES[held]+"放到洁净台面"
			return ""
		if care.c.game.local_player.inventory.equipped!=Physical.CARE[held]: return "[ B ] 拿出"+NAMES[held]+"再放下"
		return "[ E ] 放下"+NAMES[held]
	if key in KEYS.values(): return "[ E ] 拿起"+NAMES[KEYS.find_key(key)]
	if key=="five_care_dirty": return "污染物放置处"
	return ""
func tick():
	ensure(); var tokens=[]
	for id in care.c.game.players:
		var p=care.c.game.players[id]
		if not p.downed and not p.hidden: tokens.append(care.c.member_tokens.get(id,""))
	for row in state().values():
		if row.mode=="held" and row.holder not in tokens: row.mode="stock"; row.holder=""
func hand(p) -> Vector3:
	var rig=p.avatar.skeleton
	if is_instance_valid(rig):
		for i in rig.get_bone_count():
			if Motion.tag(rig.get_bone_name(i))=="right_hand": return (rig.global_transform*rig.get_bone_global_pose(i)).origin
	return p.global_position+Vector3(.2,1.1,-.35).rotated(Vector3.UP,p.yaw)
func visuals():
	var f=care.c.public.five_day; var s=f.world.get("medical_care",{}); var layout=s.get("supplies",{}); var active=f.event=="D5-07"
	# Once care is possible, the bottle that was staged on the washer can
	# be picked up again without enabling rays for the other staged props.
	var water_pickup=active and not s.get("comfort",false) and layout.get("water",{}).get("mode","")=="clean" and care.comfort_ready(care.c.public)
	for item in KEYS:
		var model=care.models.get(item); var row=layout.get(item,{"mode":"stock","holder":""})
		if not is_instance_valid(model): continue
		if not active:
			model.basis=resting_bases[item]; model.position=homes[item]; care.c.targets[KEYS[item]].collision_layer=0
			if item!="medical_kit": model.hide()
			continue
		model.visible=active and (item!="water" or water_available(care.c.public,s)) and not (s.get("consumed",false) and item in ["medical_kit","dressing"])
		var key=KEYS[item]; var target=care.c.targets[key]
		if row.mode=="held":
			model.hide()
			for id in care.c.game.players:
				if Identity.token(care.c,int(id))==row.holder:
					var p=care.c.game.players[id]; model.visible=p.inventory.equipped==preload("res://scripts/campaign/physical_items.gd").CARE[item]; model.global_position=hand(p); model.global_rotation=Vector3(0,p.yaw if p.local else p.target_yaw,0); p.avatar.play_action("carry",.3); break
		else:
			model.basis=resting_bases[item]; model.position=clean_points[item] if row.mode in ["clean","dirty"] else homes[item]
		target.position=(homes[item] if row.mode=="held" else model.position)+Vector3(0,.10,0)
		target.collision_layer=4 if model.visible and (row.mode in ["stock","held"] or item=="water" and row.mode=="clean" and water_pickup) else 0
	care.c.targets.five_care_dirty.collision_layer=4 if active else 0
func restore(): homes={}; clean_points={}; resting_bases={}
static func valid(layout: Variant) -> bool:
	if not layout is Dictionary or layout.size()!=KEYS.size(): return false
	var holders=[]
	for item in KEYS:
		var row=layout.get(item)
		if not row is Dictionary or row.get("mode") not in ["stock","held","clean","dirty"] or not row.get("holder") is String: return false
		if row.mode=="dirty" and item!="dirty_canvas" or row.mode=="clean" and item=="dirty_canvas": return false
		if row.mode=="held":
			if row.holder.length()!=64 or row.holder in holders: return false
			holders.append(row.holder)
		elif not row.holder.is_empty(): return false
	return true

func mesh_bounds(model: Node3D,frame: Transform3D=Transform3D.IDENTITY) -> AABB:
	var transform=frame*model.transform; var box=AABB(); var first=true
	if model is MeshInstance3D and model.mesh:
		for surface in model.mesh.get_surface_count():
			for point in model.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at=transform*point
				box=AABB(at,Vector3.ZERO) if first else box.expand(at); first=false
	for child in model.get_children():
		if not child is Node3D: continue
		var bounds=mesh_bounds(child,transform)
		if bounds.size.length_squared()>0: box=bounds if first else box.merge(bounds); first=false
	return box
