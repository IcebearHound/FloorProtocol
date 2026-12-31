extends RefCounted
## One live radio channel per resident. Stowed airframes and freight use the
## ordinary bag/ground ledger; airborne stacks are not also spendable.
const Power=preload("res://scripts/campaign/drone_power.gd")
const Dock=preload("res://scripts/campaign/drone_dock.gd")
const Motion=preload("res://scripts/campaign/drone_motion.gd")
const Turn=preload("res://scripts/campaign/turn_inertia.gd")
const Rig=preload("res://scripts/campaign/airlift_rig.gd")
const Playback=preload("res://scripts/campaign/vehicle_playback.gd")
const Freight=preload("res://scripts/campaign/drone_freight.gd")
const Cargo=Freight.STORY+preload("res://scripts/campaign/fleet_load.gd").GOODS
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const SPEED=11.
const FAST=23.
const FLOOR_HEIGHT=.32
const CEILING=58.
const PAN_RATE=Vector2(2.68,1.8)
const BRAKE=Motion.BRAKE
const ACCEL=Motion.ACCEL
var c
var rigs={}
var tracks={}
var pads={}
var pad_time=0.
var pilot=preload("res://scripts/campaign/drone_return.gd").new()
var commands={}
var velocities={}
var turns={}
var impacts={}
var sphere=SphereShape3D.new()
var sweep=PhysicsShapeQueryParameters3D.new()
var screen=preload("res://scripts/campaign/drone_screen.gd").new()

func reset():
	for craft in rigs.values():
		if is_instance_valid(craft): craft.queue_free()
	for pad in pads.values():
		if is_instance_valid(pad): pad.queue_free()
	pads.clear(); pad_time=0.; pilot.paths.clear()
	rigs.clear(); tracks.clear(); commands.clear(); velocities.clear(); turns.clear(); impacts.clear()
	screen.reset()
	sphere.radius=.29
	sweep.shape=sphere; sweep.collision_mask=9

static func fleet(d: Dictionary) -> Dictionary:
	return d.get("physical_items",{}).get("airlift",{})

static func point(row: Dictionary) -> Vector3:
	return Vector3(row.at[0],row.at[1],row.at[2])

func motion_samples() -> Array:
	var out=[]
	var rows=fleet(c.model.data)
	for id in c.game.players:
		var row=rows.get(c.member_tokens.get(id,""))
		if row==null or row.phase not in Power.FLIGHT: continue
		out.append([id,point(row),Vector2(row.yaw,row.pitch)])
	return out

func receive_motion(at: float,poses: Array):
	if tracks.is_empty(): return
	# Only the ledger can create a radio channel. A stray pose after
	# packing or disconnecting cannot recreate it or modify a cargo row.
	var members=c.public.physical_items.members
	for pose in poses:
		if not pose is Array or pose.size()!=3: continue
		var track=tracks.get(members.get(str(pose[0])))
		if track==null: continue
		var aim=pose[2]
		track.push(at,Transform3D(Basis(Vector3.UP,aim.x),pose[1]),Vector4(aim.y,0,0,0))

static func valid(ledger: Dictionary) -> bool:
	var rows=ledger.get("airlift",{})
	if not rows is Dictionary or rows.size()>64: return false
	for token in rows:
		var row=rows[token]
		if not token is String or token.length()!=64 or not ledger.get("bags",{}).has(token): return false
		if not row is Dictionary or not row.get("at") is Array or row.at.size()!=3: return false
		if row.get("load")!="" and row.get("load") not in Cargo: return false
		for n in row.at+[row.get("yaw"),row.get("pitch")]:
			if not (n is int or n is float) or not is_finite(n) or absf(n)>300: return false
		if row.at[1]<FLOOR_HEIGHT or row.at[1]>CEILING: return false
	if not Power.valid(ledger): return false
	for row in rows.values():
		if row.get("phase")=="docked" and point(row).distance_to(Dock.touchdown(row.unit))>.05: return false
	return true

func viewing() -> bool:
	return c.active and c.modal_key=="handbook" and c.handbook.page=="drone" and c.panel.visible

func available(id: int,radio=true) -> bool:
	if not c.game.authority or not c.active or c.map_kind!="home" or c.paused or c.failure or not c.five_day.enabled(): return false
	if not c.game.players.has(id) or not c.member_tokens.has(id) or c.rides.riders.has(id): return false
	var p=c.game.players[id]
	return not (p.downed or p.captured or p.hidden or p.restrained() or p.perch.active() or p.traversing) and (not radio or c.phone_power.carried(id) and c.phone_power.level_for(id)>0)

func query(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var test=PhysicsShapeQueryParameters3D.new()
	test.shape=sphere; test.transform=Transform3D(Basis.IDENTITY,at)
	test.collision_mask=9
	return test

func contact(p) -> Dictionary:
	if c.map_kind!="home" or not c.five_day.enabled() or p.monitor or p.lift_riding: return {}
	var ledger=(c.model.data if c.game.authority else c.public).get("physical_items",{})
	if not ledger.has("hangars"): return {}
	var token=ledger.members.get(str(p.peer_id),"")
	if token=="": return {}
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var aim=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var rows=ledger.get("airlift",{})
	var best={}
	var nearest=Freight.REACH*Freight.REACH
	var held=p.inventory.equipped
	var giving=held in Freight.STORY and ledger.bags[token].get(held,0)>0
	for owner in rows:
		var row=rows[owner]
		var pack=owner==token and row.phase in Power.STOPPED
		var take=row.load in Freight.STORY and (row.phase=="manual" or row.phase in Power.STOPPED)
		if not pack and not take and not (giving and row.phase=="manual" and row.load=="" and owner in ledger.members.values()): continue
		var dest=c.ORIGIN+point(row)
		var to=dest-eye
		if to.length_squared()>nearest or to.dot(aim)<=0. or to.cross(aim).length()>.44: continue
		if not c.game.ground.line(p,eye,dest).is_empty(): continue
		nearest=to.length_squared()
		var item=row.load if take else held
		var cmd="pack" if pack else "%s:%d:%s"%["take" if take else "give",row.unit.id,item]
		best={"cmd":cmd,"owner":owner,"item":item,"unit":row.unit}
	if not best.is_empty() or rows.has(token): return best
	var unit=Power.selected(ledger,token)
	if unit.is_empty(): return {}
	var pad=c.ORIGIN+Dock.touchdown(unit)-Vector3.UP*.2
	var delta=pad-eye
	if delta.length_squared()>nearest or delta.dot(aim)<=0. or delta.cross(aim).length()>.44 or not c.game.ground.line(p,eye,pad).is_empty(): return {}
	return {"cmd":"place","unit":unit}

func touch(p) -> String:
	return contact(p).get("cmd","")

func hint(p) -> String:
	var hit=contact(p)
	if hit.is_empty(): return ""
	if hit.cmd.begins_with("take:"): return "[ E ] 从无人机接过"+Catalog.title(hit.item)
	if hit.cmd.begins_with("give:"): return "[ E ] 把"+Catalog.title(hit.item)+"装上无人机"
	var verb="放上充电底座" if hit.cmd=="place" else "收回无人机"
	return "[ E ] %s  ·  %d%%"%[verb,Power.percent(hit.unit.charge)]

func stow_payload(p,row: Dictionary,item: String) -> bool:
	if row.load!="" or not c.game.ground.remove(p,{"item":item}): return false
	row.load=item
	if p.inventory.equipped==item and c.model.data.physical_items.bags[c.member_tokens[p.peer_id]].get(item,0)==0:
		p.inventory.equipped="none"
		c.remember_member(p.peer_id,false)
	if item in Freight.STORY:
		var f=c.model.data.five_day
		for task in f.holds.keys():
			if int(f.holds[task].get("actor",0))==p.peer_id and Catalog.Physical.errand_item(f.event,task)==item:
				f.holds.erase(task)
	return true

func handoff(p,hit: Dictionary):
	var id=p.peer_id
	if p.inventory.busy(p) or p.inventory.bag_open or p.lost or c.five_day.air.drums.has(id): return
	var row=fleet(c.model.data)[hit.owner]
	var take=hit.cmd.begins_with("take:")
	if take:
		if not c.game.ground.restore(p,{"item":hit.item}): return
		row.load=""
	elif not stow_payload(p,row,hit.item): return
	p.inventory.begin(p,"interact")
	c.five_day.commit()
	c.introduce_items(id,[{"key":hit.item,"count":1,"flow":"take" if take else "give"}])
	var pilot_id=c.member_tokens.find_key(hit.owner)
	if pilot_id!=null and pilot_id!=id:
		c.send_message(pilot_id,("队友已接过" if take else "队友已装上")+Catalog.title(hit.item),"activity")

func transact(id: int,action: String,item: String):
	var local=action=="touch"
	if not available(id,not local): return
	var p=c.game.players[id]; var d=c.model.data
	var token=c.member_tokens[id]; var ledger=d.physical_items
	if local:
		var hit=contact(p)
		if hit.is_empty() or hit.cmd!=item or p.revive_target or c.life_view.sleeping or not c.furniture.session(id).is_empty(): return
		if item not in ["place","pack"]: handoff(p,hit); return
		action=item
	var row=fleet(d).get(token,{})
	var unit=Power.selected(ledger,token)
	# Physical E already matched the host's ray. Keep payload-free
	# requests from older handsets, but reject a stale serial when sent.
	if not local and action in Power.UNIT_COMMANDS and item!="" and item!=str(unit.get("id",0)):
		c.send_message(id,"无人机已切换，请确认机号后再操作。")
		return
	var ground=c.game.ground
	var message=""
	match action:
		"select":
			var units=Power.packed(ledger,token)
			if not row.is_empty() or units.size()<2: return
			for i in range(1,units.size()):
				if str(units[i].id)==item:
					units.push_front(units.pop_at(i))
					message="已切换至 %02d 号机"%units.front().id
					break
			if message=="": return
		"site":
			if not row.is_empty() or unit.is_empty() or item not in Power.SITES or item==unit.site: return
			unit.site=item
			message="充电底座已移至"+Power.SITES[item]
		"swap":
			if unit.is_empty() or item!=str(unit.id): return
			if unit.charge>=99.: c.send_message(id,"电量充足，无需换电。"); return
			if not ground.remove(p,{"item":"drone_cell"}): c.send_message(id,"请先在商城购买无人机备用电池。"); return
			unit.charge=100.
			if row.get("phase") in ["return","emergency"]: pilot.begin(self,token,row,"manual")
			message="已换上满电电池 · 旧电池已回收"
		"return":
			if row.get("phase")!="manual": return
			pilot.begin(self,token,row,"return")
			message="正在返航 · "+Power.SITES[unit.site]
		"resume":
			if row.get("phase")!="return": return
			if unit.charge<=Power.RETURN: c.send_message(id,"低电量保护中，换电后可接管。"); return
			pilot.begin(self,token,row,"manual")
			message="已接管飞行"
		"launch","place":
			if unit.is_empty(): c.send_message(id,"先从背包取出无人机。"); return
			var place=action=="place"
			if not row.is_empty() and (place or row.phase not in Power.STOPPED): return
			if not place and unit.charge<=Power.RETURN: c.send_message(id,"电量需超过 10% 才能起飞，请充电或换电。"); return
			var origin=p.global_position+1.45*Vector3.UP
			var aim=origin+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*.88
			if place:
				aim=c.ORIGIN+Dock.touchdown(unit)
				origin=aim
			elif not row.is_empty():
				origin=c.ORIGIN+point(row)
				aim=origin+Vector3.UP*minf(1.25,CEILING-origin.y)
			# The underground station is on the same map. Spawning below
			# the flight floor would invalidate the save before the first sweep.
			var at=aim-c.ORIGIN
			if at.y<FLOOR_HEIGHT or at.y>CEILING:
				c.send_message(id,"这里超出飞行高度范围，请到地面空地起飞。"); return
			if not pilot.corridor(self,origin-c.ORIGIN,at):
				c.send_message(id,"底座上方有遮挡。" if place else "机臂展开需要空间，请面向空旷处起飞。"); return
			if row.is_empty():
				var box={"item":"drone"}
				if not ground.remove(p,box): return
				if p.inventory.equipped=="drone" and ledger.bags[token].drone==0:
					p.inventory.equipped="none"
					c.remember_member(id,false)
				if not ledger.has("airlift"): ledger.airlift={}
				row={"unit":box.unit,"load":"","yaw":wrapf(p.yaw,-PI,PI)}
				ledger.airlift[token]=row
			row["at"]=[at.x,at.y,at.z]; row["pitch"]=-.18
			pilot.begin(self,token,row,"docked" if place else "manual")
			message="无人机起飞 · 退出图传后自动悬停" if not place else "无人机已停靠 · "+Power.SITES[unit.site]
		"load":
			if row.get("phase")!="manual" or item not in Cargo or row.load!="": return
			var space=p.get_world_3d().direct_space_state
			var start=p.global_position+Vector3.UP*1.35
			var end=c.ORIGIN+point(row)
			if start.distance_to(end)>2.8 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,9,[p.get_rid()])).is_empty():
				c.send_message(id,"请飞回身边 2.8 米内装货。"); return
			if not stow_payload(p,row,item): c.send_message(id,"背包里已没有这件物品。"); return
			message="已装载 · "+Catalog.title(item)
		"exchange":
			Freight.exchange(self,p,row,item)
			return
		"unload":
			if row.get("phase")!="manual" or row.load=="": return
			if row.load in Freight.STORY:
				c.send_message(id,"任务物品请送到交接点，或让队友靠近无人机按 E 接货。"); return
			if not deposit(p,row,ledger): c.send_message(id,"请降到空地上方 6 米内，再放下货物。"); return
			message=Catalog.title(row.load)+" 已落地 · 靠近按 E 拾取"
			row.load=""
		"pack":
			if row.is_empty(): return
			if row.load!="": ground.restore(p,{"item":row.load})
			ground.restore(p,{"item":"drone","unit":row.unit})
			ledger.airlift.erase(token)
			pilot.clear(self,token)
			message="无人机与剩余货物已回收至背包"
		_: return
	pad_time=0.
	c.send_message(id,message)
	c.five_day.commit()

func deposit(p,row: Dictionary,ledger: Dictionary) -> bool:
	var ground=c.game.ground
	var rows=ledger.get("ground",{})
	if rows.size()>=ground.LIMIT: return false
	var origin=c.ORIGIN+point(row)
	var hit=ground.line(p,origin,origin-Vector3.UP*6.)
	if hit.is_empty() or hit.normal.y<.75: return false
	var at=hit.position+Vector3.UP*.014
	for other in rows.values():
		if other.region=="home" and ground.position(other).distance_to(at)<.47: return false
	if not p.get_world_3d().direct_space_state.intersect_shape(query(at+Vector3.UP*.32),1).is_empty(): return false
	ledger["ground_serial"]=int(ledger.get("ground_serial",0))+1
	rows[str(ledger.ground_serial)]={"region":"home","at":[at.x,at.y,at.z],"item":row.load,"yaw":row.yaw}
	ledger["ground"]=rows
	return true

func steer(id: int,epoch: int,motion: Vector3,pan: Vector2,boost: bool):
	if epoch!=c.session_clock_epoch or not available(id) or not motion.is_finite() or not pan.is_finite(): return
	var token=c.member_tokens[id]
	if fleet(c.model.data).get(token,{}).get("phase")!="manual": return
	if motion==Vector3.ZERO and pan==Vector2.ZERO:
		commands.erase(token)
		return
	commands[token]=[motion.limit_length(),pan.limit_length(),boost,float(c.model.data.total_time)+.21,id]

func turn(token: String,row: Dictionary,axis: float,dt: float):
	var swivel=turns.get(token)
	if axis==0. and (swivel==null or swivel.rate==0.): return
	if swivel==null:
		swivel=Turn.new()
		turns[token]=swivel
	# Hover and vertical flight keep direct yaw. At speed the same input
	# turns through a short arc, without filtering the gimbal or zoom.
	var velocity=velocities.get(token,Vector3.ZERO)
	var pace=smoothstep(3.2,FAST,Vector2(velocity.x,velocity.z).length())
	var angle=swivel.advance(axis*PAN_RATE.x,dt,.082*pace)
	row.yaw=wrapf(row.yaw+angle,-PI,PI)

func move(token: String,row: Dictionary,dt: float):
	var cmd=commands.get(token)
	if cmd!=null and (cmd[3]<c.model.data.total_time or not available(cmd[4]) or c.member_tokens.get(cmd[4])!=token):
		commands.erase(token); turns.erase(token)
		cmd=null
	turn(token,row,cmd[1].x if cmd!=null else 0.,dt)
	var wanted=Vector3.ZERO
	if cmd!=null:
		row.pitch=clampf(row.pitch+cmd[1].y*dt*PAN_RATE.y,-PI*.5,1.)
		wanted=cmd[0].rotated(Vector3.UP,row.yaw)*(FAST if cmd[2] else SPEED)
	fly(token,row,wanted,dt)

func fly(token: String,row: Dictionary,wanted: Vector3,dt: float):
	var control=1.
	var recovery=impacts.get(token)
	if recovery!=null:
		control=recovery.advance(row,dt)
		wanted=recovery.steer(wanted)
		if recovery.elapsed>=Motion.CONTACT_COOLDOWN: impacts.erase(token)
	var previous=velocities.get(token,Vector3.ZERO)
	if wanted==Vector3.ZERO and previous==Vector3.ZERO: return
	var next=Motion.thrust(previous,wanted,dt*control,row.load!="")
	var hit=slide(token,row,next,dt,previous)
	if hit==Vector3.ZERO or impacts.has(token): return
	# Preserve tangential travel. A ceiling already pushes down; don't add
	# a second drop. The next sweep also limits the kick near the ground.
	var kick=velocities[token]+hit*.27
	kick.y=minf(kick.y,-hit.length()*.16)
	velocities[token]=kick.limit_length(FAST)
	impacts[token]=Motion.Impact.new(hit,row.yaw,FAST)

func slide(token: String,row: Dictionary,velocity: Vector3,dt: float,previous: Vector3=Vector3.INF) -> Vector3:
	var pos=point(row)
	# Manual thrust changes throughout the tick. Autopilot velocities
	# already describe the exact segment to the next waypoint.
	if previous==Vector3.INF: previous=velocity
	var step=(previous+velocity)*(.5*dt)
	var strike=Vector3.ZERO
	var end=pos
	var space=c.game.get_world_3d().direct_space_state
	var clear=false
	# Spend the remaining displacement along the wall in this same tick.
	# Sweep that tangent too: it can run into a second wall at a corner.
	for _pass in 2:
		var target=end+step
		var bounded=target.clamp(Vector3(-190.,FLOOR_HEIGHT+.001,-190.),Vector3(190.,CEILING,190.))
		# A short remainder or a reversal can have zero displacement even
		# with non-zero exit velocity. Only stop at an actual map limit.
		for axis in 3:
			if (target[axis]-bounded[axis])*velocity[axis]>0.: velocity[axis]=0.
		step=bounded-end
		if step.is_zero_approx(): break
		sweep.transform.origin=c.ORIGIN+end
		sweep.motion=step
		var hit=space.cast_motion(sweep)
		sweep.transform.origin=c.ORIGIN+end+step*hit[1]
		sweep.motion=Vector3.ZERO
		# A grazing cast can miss contact at the start. Check the end
		# sphere even for a clear cast, and recover its contact if needed.
		if hit[0]>=1. and space.intersect_shape(sweep,1).is_empty():
			end+=step; clear=true
			break
		sweep.margin=.002
		var contact=space.get_rest_info(sweep)
		sweep.margin=0.
		if contact.is_empty():
			velocity=Vector3.ZERO
			break
		# Keep clearance along the normal, not the flight path. At a
		# glancing angle the latter rounds away near the map's x=3000.
		var gap=(c.ORIGIN+end-contact.point).dot(contact.normal)-sphere.radius
		var approach=maxf(.0001,-step.dot(contact.normal))
		var safe=clampf((gap-.008)/approach,0.,hit[0])
		end+=step*safe
		# Only the incoming component counts. Keep the strongest face at a
		# corner and ignore landing surfaces, slow nudges and shallow grazes.
		var arrival=previous.lerp(velocity,safe)
		var closing=-arrival.dot(contact.normal)
		var threshold=maxf(strike.length_squared(),arrival.length_squared()*.16)
		if contact.normal.y<.6 and closing>=Motion.MIN_IMPACT and closing*closing>threshold:
			strike=contact.normal*closing
		previous=arrival.slide(contact.normal)
		velocity=velocity.slide(contact.normal)
		step=step.slide(contact.normal)*(1.-safe)
	if not clear:
		sweep.transform.origin=c.ORIGIN+end
		sweep.motion=Vector3.ZERO
		if not space.intersect_shape(sweep,1).is_empty():
			end=pos; velocity=Vector3.ZERO
	velocities[token]=velocity
	row.at=[end.x,end.y,end.z]
	return strike

# A deliberate put-down has already debited the real serial from the bag.
# Move it to the radio ledger instead of also spawning a loose ground prop.
func catch_drop(p,drop: Dictionary) -> bool:
	var id=p.peer_id
	if not available(id,false): return false
	var token=c.member_tokens[id]
	var ledger=c.model.data.physical_items
	if ledger.get("airlift",{}).has(token): return false
	var at=point(drop)-c.ORIGIN+Vector3.UP*(Dock.LOCK-Dock.BASE)
	var row={"unit":drop.unit,"at":[at.x,at.y,at.z],"load":"","yaw":drop.yaw,"pitch":-.18}
	if not pilot.capture(self,token,row): return false
	if not ledger.has("airlift"): ledger.airlift={}
	ledger.airlift[token]=row
	pad_time=0.
	return true

func sync_pads(d: Dictionary,rows: Dictionary):
	var ledger=d.get("physical_items",{})
	var units={}
	# Only a live channel needs an exposed pad. Spares and loose items
	# keep their serial/site, but don't carpet the forecourt with chargers.
	for owner in ledger.get("members",{}).values():
		if rows.has(owner): continue
		var selected=Power.selected(ledger,owner)
		if not selected.is_empty(): units[selected.id]=selected
	var stationed={}
	for row in rows.values():
		units[row.unit.id]=row.unit
		if row.phase=="docked": stationed[row.unit.id]=true
	for id in pads.keys():
		if not units.has(id):
			pads[id].queue_free(); pads.erase(id)
	var powered=c.phone_power.chargers_powered(d)
	for id in units:
		var unit=units[id]
		if not pads.has(id):
			var dock=Dock.new()
			dock.mount(c.game)
			pads[id]=dock
		var pad=pads[id]
		var location=c.ORIGIN+Dock.touchdown(unit)+Vector3.UP*(Dock.BASE-Dock.LOCK)
		if pad.global_position!=location: pad.global_position=location
		pad.update_status(powered,stationed.has(id),unit.charge>=100.)

func tick(dt: float):
	if c.map_kind!="home" or not c.five_day.enabled():
		if not rigs.is_empty() or not pads.is_empty() or is_instance_valid(screen.hud): reset()
		return
	if c.paused or c.failure:
		if c.failure or not viewing(): screen.leave()
		else: screen.stop()
		commands.clear(); velocities.clear(); turns.clear()
		for craft in rigs.values(): craft.motor.stream_paused=true
		return
	c.five_day.delivery.flight_tick(dt)
	var d=c.model.data if c.game.authority else c.public
	var ledger=d.get("physical_items",{})
	var rows=fleet(d)
	if not rows.is_empty() and not ledger.has("hangars"):
		if not c.game.authority: return
		Power.reconcile(ledger)
	if ledger.has("air_serial") or not pads.is_empty():
		pad_time-=dt
		if pad_time<=0.:
			pad_time=.25
			sync_pads(d,rows)
		for id in pads: pads[id].pulse(float(d.total_time))
	if rows.is_empty() and rigs.is_empty() and not is_instance_valid(screen.hud): return
	screen.control(rows,dt)
	var changed=false
	for token in rigs.keys():
		if rows.has(token): continue
		tracks.erase(token)
		rigs[token].queue_free(); rigs.erase(token); pilot.clear(self,token)
	for token in rows:
		var row=rows[token]
		if c.game.authority:
			var before=row.phase
			pilot.advance(self,token,row,dt)
			if before!=row.phase:
				changed=true; pad_time=0.
		var stopped=row.phase in Power.STOPPED
		if not rigs.has(token):
			var drone=Rig.new(); drone.mount(c.game,false)
			rigs[token]=drone
		var craft=rigs[token]
		if stopped: tracks.erase(token)
		var pose: Transform3D
		if c.game.authority or stopped:
			pose=Transform3D(Basis(Vector3.UP,row.yaw),point(row))
			craft.gimbal=row.pitch
		else:
			if not tracks.has(token): tracks[token]=Playback.new()
			var track=tracks[token]
			# Don't rebuild an older chapter pose between fast radio samples.
			var stamp=c.public.session_clock.elapsed
			if track.samples.is_empty() or stamp>track.samples.back().time:
				track.push(stamp,Transform3D(Basis(Vector3.UP,row.yaw),point(row)),Vector4(row.pitch,0,0,0))
			var prior=track.frame.origin
			track.advance(dt)
			pose=track.frame; craft.gimbal=track.controls.x
			var instant=(pose.origin-prior)/maxf(dt,.001)
			velocities[token]=velocities.get(token,Vector3.ZERO).lerp(instant,1.-exp(-dt*12.))
		pose.origin+=c.ORIGIN
		# The collision sphere stays above the ground. Rest the struts (or
		# freight box) on the physical pad without sinking the next launch.
		if stopped:
			if row.load=="": pose.origin.y-=.15
			if row.phase=="grounded": pose.origin.y-=.055
		if craft.global_transform!=pose: craft.global_transform=pose
		if stopped:
			if craft.beacon.visible or craft.parcel.visible!=(row.load!=""): craft.park(row.load!="")
			velocities.erase(token)
			continue
		var velocity=velocities.get(token,Vector3.ZERO)
		var tilt=Vector3(pose.basis.z.dot(velocity),0,-pose.basis.x.dot(velocity))*.011
		craft.show_charge(row.unit.charge)
		if craft.motor.stream_paused: craft.motor.stream_paused=false
		craft.animate(dt,velocity.length(),row.load!="",row.phase=="emergency",tilt)
	if changed: c.five_day.commit()
	screen.tick(self,rows,dt)
