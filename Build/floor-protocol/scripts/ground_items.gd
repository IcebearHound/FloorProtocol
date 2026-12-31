extends RefCounted
## A drop is custody, not a second copy of an item. Only the host moves
## stock; the world meshes, aim hint and pickup use the same saved records.
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Storage=preload("res://scripts/storage.gd")
const Native=preload("res://scripts/campaign/cargo_release.gd")
const REACH=Physical.Reach.RANGE
const PICKUP_OFFSET=Vector3.UP*.09
const LIMIT=512
var game
var visuals={}
var hint_frame=-1
var hint_visual: Node3D
var library
var rendered=-1
var scene: Node3D
const Phone=preload("res://scripts/campaign/phone_device.gd")
const LOOPS={"flashlight":"c47942","detector":"d2a63e","lure":"b54c39","tool":"548f86"}
var cords={}

# The inspector and tool grips use close-up sizes. Give loose objects
# their own readable longest edge in metres, shared by placement and aim.
static func span(item: String) -> float:
	if Props.BUNDLES.has(item): return Props.BUNDLES[item]
	match item:
		"window_boards","hatch_bar","hatch_brace","contaminated_parcel","dirty_canvas": return .56
		"clinic_crate","well_toolbox","evac_toolbox","parcel","replacement_glass","spiderbot","drone": return .48
		"sealed_file","portable_power","water_cargo","care_kit","medical_kit","case": return .42
		"terminal","tester","wedge","fixed_alarm","radio","strap": return .37
		"flashlight","camera","water","rattle","care_water","defibrillator": return .34
		"battery","fuse","medicine","bandage","muffin": return .24
		"badge","powerbank","tapes","detector": return .27
	if Props.Docs.supports(item): return .35
	return .28 if item.ends_with("_key") else .30

func story() -> bool:
	return is_instance_valid(game.campaign) and game.campaign.active

func ledger(host=false) -> Dictionary:
	if not story(): return game.state
	var c=game.campaign
	return (c.model.data if host else c.public).get("physical_items",{})

func region() -> String:
	return game.campaign.map_kind if story() else "facility"

static func position(row: Dictionary) -> Vector3:
	return Vector3(row.at[0],row.at[1],row.at[2])

static func valid(store: Dictionary) -> bool:
	var rows=store.get("ground",{})
	if not rows is Dictionary or rows.size()>LIMIT: return false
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

# Wrist cords relax onto the floor instead of sticking out in the grip
# pose. Form one cord and ferrule per casting; include them in its bounds.
func lay_cord(body: Node3D,key: String):
	if not cords.has(key):
		var box=library.bounds(body)
		var b=preload("res://scripts/campaign/casting_surface.gd").new()
		var ink=Color(LOOPS[key])
		var base=Vector3(box.get_center().x,box.position.y,box.end.z)
		var eye=base+Vector3.UP*box.size.y*.42
		var crimp=base+Vector3(0,.003,.019)
		b.rod(eye-Vector3.BACK*box.size.z*.27,eye+Vector3.BACK*.003,.0036,Color.WHITE,b.ZINC,12)
		b.rod(eye,crimp,.0016,ink,b.CLOTH)
		var path=PackedVector3Array()
		for n in 21:
			var t=TAU*n/20.
			var reach=(1.-cos(t))*.5
			path.append(crimp+Vector3(.013*sin(t)+.019*reach,-.0015*reach,.052*reach))
		b.sweep(path,.0015,ink,b.CLOTH)
		b.rod(crimp-Vector3.BACK*.004,crimp+Vector3.BACK*.005,.003,Color.WHITE,b.RUBBER,12)
		cords[key]=b.bake()
	var loop=MeshInstance3D.new()
	loop.name="WristCord"; loop.mesh=cords[key]
	body.add_child(loop)

static func tape_number(row: Dictionary) -> String:
	return "%02d"%(int(str(row.tape).trim_prefix("tape_"))+1)

func sync():
	var parent=game.campaign.map if story() else game.world
	var store=ledger()
	var version=int(store.get("ground_serial",0))
	if parent==scene and rendered==version: return
	var rows=store.get("ground",{})
	for id in visuals.keys():
		if scene==parent and rows.has(id) and rows[id].region==region() and is_instance_valid(visuals[id]): continue
		var p=game.local_player
		if is_instance_valid(visuals[id]) and not (scene==parent and is_instance_valid(p) and p.arm_motion.contact.retire(visuals[id],id)):
			visuals[id].queue_free()
		visuals.erase(id)
	scene=parent; rendered=-1
	if not is_instance_valid(parent): return
	rendered=version
	for id in rows:
		var row=rows[id]
		if row.region!=region(): continue
		if visuals.has(id):
			# Contraction of an unlisted flight moves the floor, not the item
			# identity. Retain the existing centred, yawed visual on all peers.
			var prop=visuals[id]
			var next=position(row)
			var old: Vector3=prop.get_meta("landing")
			if next!=old:
				prop.global_position+=next-old
				prop.set_meta("landing",next)
			continue
		if not library: library=preload("res://scripts/asset_library.gd").new()
		var body=Props.create(row.item,library)
		if row.region=="facility":
			if row.item in LOOPS: lay_cord(body,row.item)
			if row.item=="tapes": body.get_node("Archive").text="原 始 录 音     /     "+tape_number(row)
			if row.item=="phone": Phone.set_display(body.get_node("PhoneShell"),Phone.Display.SLEEP)
		# Stand bottles upright, but lay printed faces and screens face-up.
		if Props.Docs.supports(row.item) or Props.Gear.supports(row.item) or row.item in ["phone","powerbank","case","replacement_glass"]:
			body.rotation.x=-PI*.5
		if row.item=="powerbank" and row.has("charge"):
			preload("res://scripts/powerbank_model.gd").show_charge(body,int(row.charge))
		if story():
			if Props.Docs.supports(row.item): Props.Docs.update(body,game.campaign.public)
			if row.item=="portable_power": preload("res://scripts/campaign/five_day_charge_panel.gd").readout(body.get_child(0),game.campaign.public)
		var bounds=library.bounds(body)
		# Preserve the measured print/prop in its own space, before the
		# drop's scale and yaw. The HUD follows the visible mesh, not REACH.
		if story(): body.set_meta("pickup_bounds",body.transform.affine_inverse()*bounds)
		var extent=bounds.size[bounds.size.max_axis_index()]
		var scale_by=span(row.item)/maxf(.001,extent)
		# Centre and measure before turning. A diagonal drop must not resize
		# the prop, and anyone who joins later sees the same printed face.
		var facing=Basis(Vector3.UP,float(row.get("yaw",0.)))
		body.basis=facing*body.basis.scaled(Vector3.ONE*scale_by)
		parent.add_child(body)
		body.global_position=position(row)-facing*Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*scale_by
		body.set_meta("landing",position(row))
		body.set_meta("pad_height",bounds.size.y*scale_by*.5)
		visuals[id]=body

func line(p,from: Vector3,to: Vector3) -> Dictionary:
	var ray=PhysicsRayQueryParameters3D.create(from,to,Passage.sight(p),[p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(ray)

static func pickup_eye(p) -> Vector3:
	return p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)

func landing(p,rows: Dictionary,item: String) -> Array:
	return landing_at(p,rows,item,p.global_position+Vector3.UP*.65,p.yaw,pickup_eye(p))

func landing_at(p,rows: Dictionary,item: String,start: Vector3,yaw: float,eye: Vector3=Vector3.INF) -> Array:
	# Stay on this floor and on this side of a wall. Try the next free
	# spot, or keep it in hand. Stacked props can hide a quest item.
	# The centre ray alone can land a key halfway through a skirting board.
	# Reserve this item at its rendered yaw, just off the floor.
	var fixed_floor=not story() and Levels.on_site(game.state)
	var width=span(item)
	var space=p.get_world_3d().direct_space_state
	var shape=BoxShape3D.new()
	shape.size=Vector3.ONE*width
	var test=PhysicsShapeQueryParameters3D.new()
	test.shape=shape; test.collision_mask=Passage.sight(p); test.exclude=[p.get_rid()]
	var facing=Basis(Vector3.UP,yaw)
	for offset in [0.,-.5,.5,-1.,1.,-1.5,1.5,PI]:
		var direction=Vector3.FORWARD.rotated(Vector3.UP,yaw+offset)
		for reach in [.83,.52]:
			var above=start+direction*reach
			if not line(p,start,above).is_empty(): continue
			var hit=line(p,above,above-Vector3.UP*1.15)
			if hit.is_empty() or hit.normal.y<.72: continue
			var at=hit.position+Vector3.UP*(.003 if not story() and hit.normal.y>.999 else .014)
			if fixed_floor and Passage.lane(game.state,p)<0 and Levels.in_freight(at,width*.5+.083): continue
			if not line(p,start,at+Vector3.UP*.07).is_empty(): continue
			# A hand can slide under a shelf that blocks the E pickup ray.
			# The robot has its own low pickup ray, not the pilot's eyes.
			if eye.is_finite() and not line(p,eye,at+PICKUP_OFFSET).is_empty(): continue
			test.transform=Transform3D(facing,at+Vector3.UP*(width*.5+.012))
			if not space.intersect_shape(test,1).is_empty(): continue
			var point=[at.x,at.y,at.z]
			var occupied=false
			for id in rows:
				var other=rows[id]
				if other.region!=region(): continue
				if fixed_floor and int(other.get("walk",-1))!=Passage.lane(game.state,p): continue
				var gap=.5*(width+span(other.item))+.025
				if position(other).distance_squared_to(at)<gap*gap:
					occupied=true; break
			if not occupied: return point
	return []

func owns(p,row: Dictionary) -> bool:
	if not row.has("owner"): return true
	var c=game.campaign
	if not is_instance_valid(c): return false
	var token=c.member_tokens.get(p.peer_id,"")
	if not game.authority:
		token=c.public.get("physical_items",{}).get("members",{}).get(str(p.peer_id),token)
	return token==row.owner

func pickup_refusal(p,row: Dictionary) -> String:
	if row.has("charge"):
		var power=game.campaign.phone_power
		var phone=power.state(p.peer_id)
		if not power.carried(p.peer_id): return "先拿回手机，再捡这块充电宝。"
		if int(phone.get("bank_uses",0))>0 or not phone.get("source","").is_empty(): return "先用完手边的充电宝，再接入这一块。"
	elif not story() and row.item not in ["phone","powerbank","tapes"]:
		var capacity=Storage.limit(row.item) if row.item in Storage.ITEMS else 1
		if p.inventory.counts.get(row.item,0)>=capacity: return "背包里这类物品已满。"
	return ""

func target(p) -> String:
	var rows=ledger(game.authority).get("ground",{})
	if rows.is_empty() or not Physical.live(p) or p.monitor or p.lift_riding: return ""
	if story() and game.campaign.vitals.target(p)!=null: return ""
	var eye=pickup_eye(p)
	var aim=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var best=""; var d=INF
	var blocked=""; var blocked_off=INF
	var nearby=""; var miss=INF
	for id in rows:
		var row=rows[id]
		# Old saves can have a teammate's private prop on top of shared loot.
		if row.region!=region() or not owns(p,row): continue
		if not story() and int(row.get("walk",-1))!=Passage.lane(game.state,p): continue
		var point=position(row)+PICKUP_OFFSET
		var to=point-eye
		if to.dot(aim)<=0 or to.length_squared()>REACH*REACH: continue
		var off=to.cross(aim).length()
		var radius=maxf(.22,span(row.item)*.60)
		if off<d and off<=radius and line(p,eye,point).is_empty():
			# In overlapping direct hits give the reachable original priority
			# over a full stack. Never substitute an assisted near miss.
			if pickup_refusal(p,row).is_empty():
				best=id; d=off
			elif off<blocked_off:
				blocked=id; blocked_off=off
		elif best.is_empty() and blocked.is_empty() and off>radius and off-radius<minf(.18,miss) and line(p,eye,point).is_empty():
			nearby=id; miss=off-radius
	if not best.is_empty(): return best
	if not blocked.is_empty() or nearby.is_empty(): return blocked
	# A loose item's expanded margin never takes the click from a station,
	# door or teammate under the reticle. Only a near miss needs this ray.
	var ray=PhysicsRayQueryParameters3D.create(eye,eye+aim*REACH,15,[p.get_rid()])
	ray.collide_with_areas=true
	var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var body=hit.collider
		if body is Area3D or body is CharacterBody3D or body.has_meta("campaign_target") or body.has_meta("door_target") or body.has_meta("interaction"): return ""
	return nearby

func title(item: String) -> String:
	return Catalog.title(item) if story() else game.local_player.inventory.NAMES.get(item,item)

func pickup_name(p) -> String:
	return pickup_title(target(p))

func pickup_title(id: String) -> String:
	if id.is_empty(): return ""
	var row=ledger(game.authority).ground[id]
	return title(row.item)+(" "+tape_number(row) if row.item=="tapes" else "")

func hint(p) -> String:
	return offer(p).get("hint","")

func offer(p) -> Dictionary:
	var id=target(p)
	# Share only this displayed target. A second ray could pick another
	# item through an overlapping assisted margin.
	if not id.is_empty() and p==game.local_player:
		hint_frame=Engine.get_process_frames()
		hint_visual=visuals.get(id)
	var item=pickup_title(id)
	if item.is_empty():
		var drone=game.campaign.aircraft.hint(p) if story() else ""
		return {} if drone.is_empty() else {"hint":drone}
	var refusal=pickup_refusal(p,ledger(game.authority).ground[id])
	return {"hint":"[ E ] 捡起"+item,"unavailable":"" if refusal.is_empty() else "E"}

func input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if code not in [KEY_G,KEY_E]: return false
	var p=game.local_player
	if game.phase!="playing" or game.ui_block or not game.pointer.gameplay() or not Physical.live(p) or p.monitor or p.revive_target or p.lift_riding: return false
	if story():
		var c=game.campaign
		if c.paused or c.failure or c.panel.visible or c.life_view.sleeping or not c.actions.talking.is_empty() or not c.camera_install.key.is_empty(): return false
	elif game.hud.rules_visible or game.hud.backpack.visible or game.hud.modal!="" or p.death_until>game.state.elapsed: return false
	if code==KEY_G:
		var item=p.inventory.equipped
		if item=="none" and not story() and p.inventory.available("case",p): item="case"
		if item=="none" and story():
			item=Native.carried(game.campaign.public,p.peer_id)
		if item!="none": send("ground_drop",item)
		return true
	var id=target(p)
	if id.is_empty():
		var touch=game.campaign.aircraft.touch(p) if story() else ""
		if touch=="": return false
		game.campaign.request("drone","touch",touch)
		return true
	send("ground_take",id)
	return true

func send(action: String,value: String):
	if story(): game.campaign.request(action,value)
	else: game.request_action(action,value)

func notify(id: int,text: String):
	if story(): game.campaign.send_message(id,text,"activity")
	else: game.notify_player(id,text,3)

func transact(p,action: String,value: String):
	if not game.authority or game.phase!="playing" or not Physical.live(p) or p.monitor or p.revive_target or p.lift_riding: return
	var c=game.campaign
	var id=p.peer_id
	if story() and (not c.member_tokens.has(id) or c.paused or c.failure or c.life_view.sleeping or not c.furniture.session(id).is_empty() or c.rides.riders.has(id) or c.fence_vault.sessions.has(id) or c.nutrition_view.effects.has(id)): return
	if story() and preload("res://scripts/campaign/five_day_hatch_escape.gd").trapped(c.model.data.get("five_day",{}),id): return
	if p.inventory.busy(p) and p.inventory.action not in ["equip","bag"]: return
	if not story() and (p.death_until>game.state.elapsed or game.subway.frozen()): return
	var store=ledger(true)
	var rows=store.get("ground",{})
	var taking=action=="ground_take"
	var serial=int(store.get("ground_serial",0))+1
	var item=value
	var contact=Vector3.ZERO
	var docked=false
	if taking:
		if not rows.has(value) or target(p)!=value: return
		var row=rows[value]
		item=row.item
		contact=position(row)
		if not restore(p,row): return
		rows.erase(value)
	else:
		if item.is_empty() or item=="none" or not p.inventory.available(item,p): return
		if story() and c.five_day.enabled() and c.five_day.fuel.passage.inside(p.global_position):
			notify(id,"水面上放不住东西。"); return
		if story() and c.five_day.enabled() and c.five_day.seventh.inside(p.global_position):
			notify(id,"这里留不住东西，先带回楼梯。"); return
		if action=="ground_drop" and item!=p.inventory.equipped:
			if p.inventory.equipped!="none" or item!=(Native.carried(c.model.data,id) if story() else "case"): return
		if story() and Native.release(c,p,item): return
		if not story() and item=="case":
			game.director.drop_case(p)
			if p.inventory.equipped==item: p.inventory.equipped="none"
			return
		var lane=-1 if story() else Passage.lane(game.state,p)
		if lane>=0 and Passage.finished(game.state,lane,p.peer_id):
			notify(id,"走回原路再放，别把东西留在这里。"); return
		if not story() and lane<0 and Levels.on_site(game.state) and Levels.in_freight(p.position):
			notify(id,"轿厢里放不稳。走出货梯再放。")
			return
		var at=landing(p,rows,item)
		if at.is_empty() or rows.size()>=LIMIT:
			notify(id,"这里放不下，换个空位。"); return
		var row={"at":at,"region":region(),"item":item,"yaw":wrapf(p.yaw,-PI,PI)}
		if lane>=0: row["walk"]=lane
		if lane in [Passage.MAIN,Passage.WEST]:
			row["riser"]=Passage.water(game.state.imprints,p.peer_id).serial
		if not remove(p,row):
			if item in ["phone","powerbank"] and c.phone_power.state(id).get("source","")=="bank":
				notify(id,"手机正在用充电宝充电，暂时不能放下。")
			return
		contact=position(row)
		# Use the server's actual clear landing point, not the player's
		# proximity. A captured device never also exists as loose loot.
		if story() and row.region=="home" and c.five_day.enabled():
			if item=="drone": docked=c.aircraft.catch_drop(p,row)
			elif item=="spiderbot": docked=c.spiderbot.catch_drop(p,contact)
		if not docked: rows[str(serial)]=row
		if p.inventory.equipped==item: p.inventory.equipped="none"
		if item=="flashlight": p.flashlight=false
		if item=="badge": p.badge=false; p.badge_until=0.
	store["ground"]=rows; store["ground_serial"]=serial
	p.inventory.begin(p,"interact")
	if story():
		Physical.reconcile(c,id)
		c.model.data.revision+=1; c.public=c.model.public_view()
		c.remember_member(id); c.model.save_game(); c.sync_state()
	elif is_instance_valid(c) and c.enabled and is_instance_valid(c.facility_story):
		if item=="powerbank": c.phone_power.publish()
		c.facility_story.checkpoint()
	if is_instance_valid(c):
		var receipt={"key":item,"flow":"take" if taking else "drop"}
		if action!="ground_bag" and not docked:
			receipt.merge({"contact":contact,"ground_id":value if taking else str(serial),"epoch":c.session_clock_epoch})
		c.introduce_items(id,[receipt])

func remove(p,row: Dictionary) -> bool:
	var item=row.item; var c=game.campaign; var id=p.peer_id
	if item=="phone":
		if not c.phone_power.carried(id) or c.phone_power.ensure(id).get("source","")=="bank": return false
		row.owner=c.member_tokens[id]
		c.phone_power.ensure(id)["on_ground"]=region()
		c.phone_power.modes[id]="standby"; c.social.perform(id,"pose",""); c.phone_power.publish()
		return true
	if not story() and item!="powerbank":
		if item=="tapes": row.tape=p.inventory.tape_ids.pop_back()
		else:
			if p.inventory.counts.get(item,0)<1: return false
			p.inventory.counts[item]-=1
			if item=="fuse": game.state.team_fuses-=1
		return true
	var data=c.model.data; var token=c.member_tokens[id]
	var bag=Physical.bag(data,token)
	if item=="spiderbot":
		if not c.spiderbot.window_transfer.is_empty() or data.spiderbot.inventory_holder!=token: return false
		data.spiderbot.inventory_holder="ground"
		return true
	if item=="repair_pliers": row.owner=token
	if item=="powerbank" and int(bag.get(item,0))==0:
		var phone=c.phone_power.ensure(id)
		# The connected pack is already spending its charge; a sealed
		# spare, if any, follows the ordinary stock path below.
		if phone.source=="bank" or phone.bank_uses<=0: return false
		row.charge=phone.bank_uses; phone.bank_uses=0
		c.phone_power.publish()
		return true
	if int(bag.get(item,0))<=0:
		if item not in ["blueprint","plate_rubbing","medical_card"] or not Physical.owned(data,id).has("evac_toolbox"): return false
		return data.five_day.world.reserve.gear.erase(item)
	if data.supplies.has(item) and data.supplies[item]<1: return false
	if item=="drone":
		var unit=Physical.AirPower.take(data.physical_items,token)
		if unit.is_empty(): return false
		row["unit"]=unit
	if data.supplies.has(item): data.supplies[item]-=1
	bag[item]-=1
	return true

func restore(p,row: Dictionary) -> bool:
	var item=row.item; var c=game.campaign; var id=p.peer_id
	var phone=c.phone_power.ensure(id) if row.has("charge") else {}
	var refusal=pickup_refusal(p,row)
	if not refusal.is_empty():
		notify(id,refusal)
		return false
	if item=="phone":
		c.phone_power.ensure(id).erase("on_ground"); c.phone_power.publish()
		return true
	if not story() and item!="powerbank":
		if item=="tapes": p.inventory.tape_ids.append(row.tape)
		else:
			var count=p.inventory.counts.get(item,0)
			p.inventory.counts[item]=count+1
			if item=="fuse": game.storage.transfer_fuses(p,1)
		return true
	var data=c.model.data; var token=c.member_tokens[id]
	if item=="spiderbot":
		if data.spiderbot.inventory_holder!="ground": return false
		data.spiderbot.inventory_holder=token
		return true
	if row.has("charge"):
		phone.bank_uses=int(row.charge)
		if row.charge==0: phone.source="bank"
		c.phone_power.publish()
		return true
	var bag=Physical.bag(data,token)
	if item=="drone":
		if not row.has("unit"): return false
		Physical.AirPower.stow(data.physical_items,token,row.unit)
	bag[item]=int(bag.get(item,0))+1
	if data.supplies.has(item): data.supplies[item]+=1
	return true
