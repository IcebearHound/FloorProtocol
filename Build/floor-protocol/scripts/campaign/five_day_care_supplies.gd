extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
## Each hand has one owner. A sealed dressing can travel clipped to the original case.
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Motion=preload("res://scripts/actor_motion.gd")
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
const KEYS={"medical_kit":"five_care_kit","dressing":"five_care_dressing","water":"five_care_water","dirty_canvas":"five_care_canvas"}
const NAMES={"medical_kit":"密封医疗包","dressing":"密封敷料","water":"饮水","dirty_canvas":"污染帆布"}
const BENCH="five_medical_surface"
var _care: WeakRef
var care:
	get: return _care.get_ref() if _care else null
var homes={}
var clean_points={}
var resting_bases={}
var boxes={}
var folded_scale=1.
var support_arm
var stored=false
var last_opening=-1.
func setup(owner):
	_care=weakref(owner)
	stored=false; last_opening=-1.
	var water=preload("res://scripts/campaign/spring_bottle.gd").make(); care.w.root.add_child(water)
	var bounds=preload("res://scripts/asset_library.gd").new().bounds(water)
	water.scale=Vector3.ONE*(.22/maxf(.01,bounds.size.y)); care.models.water=water
	# Measure once in the same frame as the lid and washer. Several originals
	# have a centre pivot (case), a foot pivot (bottle), or an offset on import.
	var top=care.lamp_support.end.y
	var stock=care.models.medical_kit.position
	var floor_y=mesh_bounds(care.models.medical_kit).position.y
	var lid={"dressing":stock+Vector3(.089,0,.166),"water":stock+Vector3(-.175,0,0)}
	var tray=Vector3(care.surface.x,top,care.surface.z)
	var clean={"medical_kit":tray+Vector3(-.079,.004,-.10),"dressing":tray+Vector3(.157,.004,-.006),"water":tray+Vector3(.191,.004,-.167),"dirty_canvas":care.dirty+Vector3(0,-.173,0)}
	var approach=care.w.approach("pipe")-care.c.ORIGIN
	for item in KEYS:
		var model=care.models[item]
		var b=mesh_bounds(model)
		if item=="dirty_canvas":
			model.scale*=minf(.364/b.size.x,.267/b.size.z)
			b=mesh_bounds(model)
			folded_scale=minf(1.,.315/maxf(b.size.x,b.size.z))
		resting_bases[item]=model.basis
		b.position-=model.position; boxes[item]=b
		var foot=Vector3(b.get_center().x,b.position.y,b.get_center().z)
		if item in lid:
			model.position=Vector3(lid[item].x,floor_y,lid[item].z)-foot
		elif item=="dirty_canvas":
			model.position=tray+Vector3(-.044,.004,-.104)-foot
		homes[item]=model.position
		var basis=Basis(Vector3.UP,PI/2) if item=="medical_kit" else Basis.IDENTITY
		if item=="dirty_canvas": basis=basis.scaled(Vector3.ONE*folded_scale)
		clean_points[item]=clean[item]-basis*foot
		care.w.anchor(KEYS[item],NAMES[item],model.position+b.get_center(),approach)
		var size=b.size+Vector3(.014,.016,.014)
		# Give the flat sachet a reachable lip without lifting it off the lid.
		if item=="dressing": size=Vector3(.09,maxf(.044,size.y),.105)
		if item=="water": size.x=.087; size.z=.087
		care.c.targets[KEYS[item]].get_child(0).shape.size=size
	care.w.anchor("five_care_dirty","红筐 · 污染帆布",care.dirty+Vector3(0,.042,0),approach)
	care.c.targets.five_care_dirty.get_child(0).shape.size=Vector3(.39,.125,.39)

func state() -> Dictionary: return care.state().get("supplies",{})
func prepare():
	ensure()
	# A withdrawn case may be in a bag or on the ground when the hatch
	# closes. From here on, the bedside layout owns the sole original.
	var c=care.c
	var ledger=c.model.data.get("physical_items",{})
	var ground=ledger.get("ground",{})
	for key in ground.keys():
		if ground[key].item!="medical_kit": continue
		ground.erase(key)
		ledger.ground_serial=int(ledger.get("ground_serial",0))+1
	var bags=ledger.get("bags",{})
	for token in bags:
		if int(bags[token].get("medical_kit",0))<=0: continue
		bags[token].erase("medical_kit")
		Physical._clear_saved_hand(c.model.data,token,"medical_kit")
	for player in c.game.players.values():
		if player.inventory.equipped=="medical_kit": player.inventory.equipped="none"
	var stock=state().medical_kit.mode=="stock" and not care.state().consumed
	care.w.preparation.reserve.state().gear.medical_kit=stock and c.model.data.five_day.items.get("medical_kit",false)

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
static func together(layout: Dictionary) -> bool:
	return layout.get("medical_kit",{}).get("mode")=="stock" and layout.get("dressing",{}).get("mode")=="stock"

static func pickup(layout: Dictionary) -> Dictionary:
	for item in ["medical_kit","dressing"]:
		if layout.get(item,{}).get("mode")=="stock":
			var goods="医疗包和密封敷料" if together(layout) else str(NAMES[item])
			return {"key":KEYS[item],"title":"从洗衣机右侧的储备箱盖上拿"+goods,"goods":goods}
	return {}

# The cloth and a staged bottle are handled at the same tray as the kit.
# The bottle's return point, loose stock and isolation bin stay independent.
func pickup_target(key: String) -> String:
	if key==KEYS.dirty_canvas or (key==KEYS.water and state().water.mode=="clean"): return BENCH
	return key

func release_case(destination_mode: String):
	if state().dressing.mode=="clipped": state().dressing.mode=destination_mode
	if destination_mode=="stock":
		care.w.preparation.reserve.state().gear.medical_kit=true

func request(id: int,key: String,paired: bool=false):
	var c=care.c; var f=c.model.data.five_day
	if f.event!="D5-07": return
	ensure()
	var target=c.targets.get(pickup_target(key)); var p=c.game.players.get(id)
	if not is_instance_valid(p) or not is_instance_valid(target) or p.downed or p.hidden or p.traversing or not c.Reach.accessible(p,target): return
	var token=str(c.member_tokens.get(id,"")); var held=carried(token); var s=care.state()
	if token.length()!=64: return
	var physical=Physical
	if not physical.aimed(p,target): return
	if paired and (not held.is_empty() or key!=KEYS.medical_kit or not together(state())): return
	if not held.is_empty():
		if not physical.held(c,id,physical.CARE[held]): c.send_message(id,"先从背包选中用品，拿在手里再对准交接处按 E。"); return
		# The original stock position remains reachable while its object is in
		# this player's hand, including interrupted/older saved pickup states.
		if key==KEYS[held]:
			if held=="medical_kit": release_case("stock")
			if held=="water": return_unused_water()
			p.inventory.equipped="none"
			state()[held]={"mode":"stock","holder":""}; p.avatar.play_action("offer",.8); care.w.commit(); return
		if not destination(held,key,s.get("clean",false)):
			c.send_message(id,"帆布进红筐。" if held=="dirty_canvas" else "先收走台面上的帆布。" if not s.clean else "放到绿灯那边。"); return
		if held=="medical_kit": release_case("clean")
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
		if state()[item].mode!="stock" and not (item=="water" and state()[item].mode=="clean"): return
		if paired: state().dressing.mode="clipped"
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
		return physical.CARE[item]
	care.w.commit()
func input(event: InputEvent) -> bool:
	if care.c.public.five_day.event!="D5-07": return false
	var code=FieldInput.pressed(event)
	if code==KEY_NONE: return false
	if code not in [KEY_E,MOUSE_BUTTON_LEFT]: return false
	var key=care.c.aim(); var layout=care.c.public.five_day.world.get("medical_care",{}).get("supplies",{})
	var token=Identity.token(care.c,care.c.game.local_player.peer_id)
	if key==KEYS.medical_kit and together(layout) and carried(token,layout).is_empty():
		care.c.request("five_medical","case" if code==KEY_E else "move:"+key); return true
	if code!=KEY_E: return false
	if key==BENCH and carried(token,layout)=="dirty_canvas":
		care.c.request("five_medical","move:"+KEYS.dirty_canvas); return true
	if key in KEYS.values() or key=="five_care_dirty" or key=="five_medical_surface" and not carried(token,layout).is_empty():
		care.c.request("five_medical","move:"+key); return true
	return false
func hint(key: String) -> String:
	if care.c.public.five_day.event!="D5-07": return ""
	var layout=care.c.public.five_day.world.get("medical_care",{}).get("supplies",{})
	var held=carried(Identity.token(care.c,care.c.game.local_player.peer_id),layout)
	if key==BENCH and held=="dirty_canvas": return "[ E ] 放回脏帆布"
	if not held.is_empty() and key==KEYS[held]: return "[ E ] 放回"+NAMES[held]
	if not held.is_empty():
		if not destination(held,key,care.c.public.five_day.world.get("medical_care",{}).get("clean",false)):
			if key in KEYS.values()+["five_care_dirty","five_medical_surface"]:
				return "帆布进红筐" if held=="dirty_canvas" else "先收走台面上的帆布" if not care.c.public.five_day.world.get("medical_care",{}).get("clean",false) else "把"+NAMES[held]+"放到洁净台面"
			return ""
		if care.c.game.local_player.inventory.equipped!=Physical.CARE[held]: return "[ B ] 拿出"+NAMES[held]+"再放下"
		if held=="medical_kit" and layout.dressing.mode=="clipped": return "[ E ] 摆好医疗包和敷料"
		return "[ E ] 放进红筐" if held=="dirty_canvas" else "[ E ] 放下"+NAMES[held]
	if key in KEYS.values():
		var item=KEYS.find_key(key)
		if layout.get(item,{}).get("mode","")=="held": return "同伴拿着"+NAMES[item]
		if item=="medical_kit" and together(layout): return "[ E ] 连敷料一起拿   [ 左键 ] 只拿医疗包"
		return "[ E ] 拿起"+NAMES[item]
	if key==BENCH: return care.bench_hint()
	if key=="five_care_dirty": return "隔离筐"
	return ""
func tick():
	ensure(); var tokens=[]
	for id in care.c.game.players:
		var p=care.c.game.players[id]
		if not p.downed and not p.hidden: tokens.append(care.c.member_tokens.get(id,""))
	for item in KEYS:
		var row=state()[item]
		if row.mode=="held" and row.holder not in tokens:
			if item=="medical_kit": release_case("stock")
			row.mode="stock"; row.holder=""
func hand(p) -> Vector3:
	var rig=p.avatar.skeleton
	if is_instance_valid(rig):
		for i in rig.get_bone_count():
			if Motion.tag(rig.get_bone_name(i))=="right_hand": return (rig.global_transform*rig.get_bone_global_pose(i)).origin
	return p.global_position+Vector3(.2,1.1,-.35).rotated(Vector3.UP,p.yaw)
# Use one original object rather than an inventory preview plus a second
# body prop. WoundVisuals handles the patient's eventual drinking pose.
func show_in_hand(p,model: Node3D,item: String):
	if not is_instance_valid(p.equipment) or not is_instance_valid(p.equipment.rig): return
	if p.get_viewport().get_camera_3d()!=p.camera or care.c.panel.visible or p.monitor: return
	# The fitting owns the same left palm until it lets go. Only stow the
	# local presentation; the case and its contents stay with the carrier.
	if p.arm_motion.contact.left_on_fitting():
		model.hide()
		return
	if not is_instance_valid(support_arm) or support_arm.original!=p.equipment.rig:
		if is_instance_valid(support_arm): support_arm.queue_free()
		support_arm=preload("res://scripts/campaign/care_hand.gd").new()
		care.w.root.add_child(support_arm)
		support_arm.build(p)
	support_arm.support(p,model,resting_bases[item],boxes[item],item)

func visuals():
	var f=care.c.public.five_day
	var active=f.event=="D5-07"
	# Put the originals back once on setup or exit. The reserve still owns
	# the shared case's visibility on every other day.
	if not active and stored: return
	stored=not active
	if is_instance_valid(support_arm): support_arm.hide()
	var s=f.world.get("medical_care",{}); var layout=s.get("supplies",{})
	# Open the very same case that left the reserve; the two spring
	# catches move before the lid. Interrupted holds also rewind visually.
	var kit_open=0.
	if active:
		if s.get("opened",false):kit_open=1.
		elif f.get("holds",{}).has("kit"):
			var duration=care.w.Rules.find_task(care.c.public,"kit").get("seconds",1.)
			kit_open=float(f.holds.kit.progress)/maxf(.01,duration)
	if kit_open!=last_opening:
		preload("res://scripts/campaign/field_clinic.gd").open_to(care.models.medical_kit,kit_open)
		last_opening=kit_open
	for item in KEYS:
		var model=care.models.get(item); var row=layout.get(item,{"mode":"stock","holder":""})
		if not is_instance_valid(model): continue
		if not active:
			model.basis=resting_bases[item]; model.position=homes[item]; care.c.targets[KEYS[item]].collision_layer=0
			if item!="medical_kit": model.hide()
			continue
		model.visible=active and (item!="water" or water_available(care.c.public,s)) and not (s.get("consumed",false) and item in ["medical_kit","dressing"])
		var key=KEYS[item]; var target=care.c.targets[key]
		if row.mode=="clipped":
			var kit=care.models.medical_kit
			model.visible=kit.visible; target.collision_layer=0
			# Hang the packet across the left edge of the case. The origin of
			# the imported mesh need not be centred on its base.
			var case_space=kit.global_transform*Transform3D(resting_bases.medical_kit.inverse(),Vector3.ZERO)
			var box=boxes.medical_kit
			var slot=Vector3(box.position.x+.039,box.get_center().y,box.end.z+.001)
			var turn=Basis(Vector3.RIGHT,PI/2.)
			var packet=boxes.dressing
			var foot=Vector3(packet.get_center().x,packet.position.y,packet.get_center().z)
			model.global_transform=case_space*Transform3D(turn*resting_bases.dressing,slot-turn*foot)
			continue
		var returning=false
		if row.mode=="held":
			model.hide()
			for id in care.c.game.players:
				if Identity.token(care.c,int(id))==row.holder:
					var p=care.c.game.players[id]
					returning=p.local and p.inventory.equipped==Physical.CARE[item]
					model.visible=p.inventory.equipped==Physical.CARE[item]
					model.basis=resting_bases[item]
					model.global_position=hand(p); model.global_rotation=Vector3(0,p.yaw if p.local else p.target_yaw,0)
					# Only a treated patient cradles water with the protected right
					# arm. Before that, or when helping, use the free left palm.
					var injury=f.get("injury",{})
					var drinking=item=="water" and injury.get("treated",false) and int(injury.get("actor",0))==p.peer_id
					if returning and not drinking and is_instance_valid(p.get("camera")) and not p.dev_third_person:
						show_in_hand(p,model,item)
					p.avatar.play_action("carry",.3); break
		else:
			var pose=Transform3D(resting_bases[item],clean_points[item] if row.mode in ["clean","dirty"] else homes[item])
			if item=="medical_kit" and row.mode=="clean": pose.basis=Basis(Vector3.UP,PI/2)*pose.basis
			if row.mode=="dirty": pose.basis=pose.basis.scaled(Vector3.ONE*folded_scale)
			if model.transform!=pose: model.transform=pose
		# The stock hit stays on the lid. Staged water and cloth use the bench.
		var selectable=model.visible and row.mode=="stock"
		var at_stock=selectable or returning or row.mode=="held" and care.c.game.authority
		target.collision_layer=4 if item!="dirty_canvas" and at_stock else 0
	care.c.targets.five_care_dirty.collision_layer=4 if active and not s.get("dirty_separated",false) else 0
func restore():
	stored=false; last_opening=-1.
	homes={}; clean_points={}; resting_bases={}; boxes={}; support_arm=null
static func valid(layout: Variant) -> bool:
	if not layout is Dictionary or layout.size()!=KEYS.size(): return false
	var holders=[]
	for item in KEYS:
		var row=layout.get(item)
		if not row is Dictionary or row.get("mode") not in ["stock","held","clean","dirty","clipped"] or not row.get("holder") is String: return false
		if row.mode=="clipped" and (item!="dressing" or layout.medical_kit.mode!="held"): return false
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
