extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Motion=preload("res://scripts/pad_motion.gd")
# These thresholds are after the stick's radial dead zone. A sideways
# nudge should not start the cage; relaxing a held direction should brake
# without oscillating around the same electrical detent.
const ENGAGE=.42
const RELEASE=.20
## Host-owned, held-input manual cage. Geometry prevents shared occupancy;
## ownership is additionally identity-bound so reconnects cannot steal controls.
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var geometry
var drive={}
var pulse=0.0
var sent_axis=0
var riders={}
var nearby_masks={}
var reload_pending=false
const CONTROL="five_well_control"
const DOOR="five_well_door"
const CALL="five_well_call"

func setup(world,mesh):
	_world=weakref(world); c=w.c; geometry=mesh
	reload_pending=true
	w.anchor(CALL,"侧院检修井 · 呼叫空舱",geometry.CENTER+Vector3(0,.16,.38),geometry.CENTER+Vector3(0,0,1.2))
	c.targets[CALL].get_child(0).shape.size=Vector3(.72,.22,.55)
	w.anchor(CONTROL,"单人维护梯笼 · 手动运行",geometry.CENTER+Vector3(.183,1.127,-.065),geometry.CENTER)
	w.anchor(DOOR,"维护梯笼 · 手动密闭门",geometry.CENTER+Vector3(0,1.1,.5),geometry.CENTER+Vector3(0,0,1.2))
	for key in [CONTROL,DOOR]:
		c.targets[key].reparent(geometry.cabin,true)
		c.targets[key].position=Vector3(.183,1.127,-.065) if key==CONTROL else Vector3(0,1.1,.5)
		c.targets[key].set_meta("approach",Vector3.ZERO if key==CONTROL else Vector3(0,0,1.2))
	geometry.door.set_meta("campaign_target",DOOR)

func initialize():
	var world=c.model.data.five_day.world
	if not world.has("well_lift"): world.well_lift={"owner":0,"token":"","height":geometry.PARKED if geometry else -2.375,"door":0.0,"door_goal":0.0,"riding":false,"resetting":false,"offset":[0.0,0.0]}
	elif reload_pending and world.well_lift.owner!=0:
		if not resume_bank_claim(): abandon_claim()
	elif reload_pending and c.model.data.five_day.event!="D5-03":
		# Earlier previews stored the unused empty cage above the pavement.
		# Keep the original bathroom lid; this separate service cage parks below
		# its outdoor manhole and cannot remain a freestanding steel cupboard.
		var s=world.well_lift
		s.height=geometry.PARKED; s.door=0.0; s.door_goal=0.0; s.resetting=false
	reload_pending=false

func state() -> Dictionary: return c.model.data.five_day.world.get("well_lift",{})
func inside(p,height: float,margin: float=.0) -> bool:
	var at=p.global_position-c.ORIGIN-Vector3(geometry.CENTER.x,height,geometry.CENTER.z)
	return absf(at.x)<.16+margin and absf(at.z)<.16+margin and absf(at.y)<.16
func landing(height: float) -> bool: return absf(height-geometry.CENTER.y)<.015 or absf(height-geometry.BOTTOM)<.015
func hint() -> String:
	var s=c.public.five_day.world.get("well_lift",{})
	if s.is_empty() or c.public.five_day.event!="D5-03": return ""
	var p=c.game.local_player
	if s.resetting: return "空舱上升中"
	if int(s.owner) not in [0,p.peer_id]: return "舱里有人"
	if not landing(s.height):
		return "[ 按住 S ] 下行   [ 按住 W ] 上行"
	if absf(s.door_goal-s.door)>.015: return "正在开门" if s.door_goal>0 else "正在关门"
	if s.door_goal>0: return "[ 左键 ] 关上舱门"
	if not inside(p,s.height): return "[ 左键 ] 拉开舱门"
	if int(s.owner)==0: return "[ E ] 接管梯笼   [ 左键 ] 开门"
	return ("[ 按住 W ] 上行" if absf(s.height-geometry.BOTTOM)<.015 else "[ 按住 S ] 下行")+"   [ 左键 ] 开门"

func call_hint() -> String:
	return "空舱上升中，退后" if c.public.five_day.world.get("well_lift",{}).get("resetting",false) else "[ 左键 ] 叫回空舱"

func sweep_clear(from_height: float,to_height: float,operator_id: int=0) -> bool:
	var low=minf(from_height,to_height)
	var high=maxf(from_height,to_height)
	var swing=high>geometry.PARKED and low<geometry.CENTER.y-geometry.LID_CLEAR_DROP
	for p in c.game.players.values():
		if p.peer_id==operator_id: continue
		var at=p.global_position-c.ORIGIN-geometry.CENTER
		if absf(at.x)<.78 and absf(at.z)<.78 and p.global_position.y+1.8>c.ORIGIN.y+low-.08 and p.global_position.y<c.ORIGIN.y+high+2.4: return false
		# A peer can stand on the lid while the car is still entirely below
		# grade. Check the folding leaf separately, in both directions.
		if swing and at.y+1.8>-.05 and at.y<geometry.Hoist.BORE:
			var edge=(Vector2(at.x,at.z).abs()-Vector2.ONE*geometry.Hoist.HALF).max(Vector2.ZERO)
			if edge.length_squared()<.28*.28: return false
	return true

func request(id: int,action: String):
	var s=state(); var p=c.game.players.get(id)
	if s.is_empty() or c.model.data.five_day.event!="D5-03" or not is_instance_valid(p) or p.downed or p.hidden or p.captured or p.lift_riding or s.resetting: return
	if action=="call":
		if int(s.owner)!=0 or absf(s.height-geometry.CENTER.y)<.015 or not c.Reach.accessible(p,c.targets[CALL],2.2): return
		if not sweep_clear(s.height,geometry.CENTER.y): c.send_message(id,"请让开检修井盖与空舱升起的范围，再按左键呼叫。"); return
		# Calling the empty cage couples its load for the return trip if
		# nobody dispatched it indoors. Do not override a moving recall.
		var line=w.underground.tools_line.state()
		if line.get("mode","")=="ready": line.mode="outbound"
		s.door_goal=0.0; s.resetting=true; w.commit(); return
	if action=="door":
		if not landing(s.height) or (int(s.owner)!=0 and (int(s.owner)!=id or s.token!=c.member_tokens.get(id,""))): return
		if not c.Reach.accessible(p,c.targets[DOOR],2.2) and not inside(p,s.height): return
		# Refuse a door sweep through any person in the threshold.
		for ally in c.game.players.values():
			var at=ally.global_position-c.ORIGIN-Vector3(geometry.CENTER.x,s.height,geometry.CENTER.z)
			if geometry.shutter.occupies_sweep(at): c.send_message(id,"请先离开门槛，让出卷门的活动范围。"); return
		s.door_goal=0.0 if s.door_goal>0 else 1.0
		if s.door_goal>0: release(id)
		w.commit(); return
	if action not in ["down","up","stop"] or int(s.owner)!=id or s.token!=c.member_tokens.get(id,"") or s.door>.01 or s.door_goal>0 or not inside(p,s.height): return
	s.riding=true; drive={"id":id,"token":s.token,"axis":-1 if action=="down" else 1 if action=="up" else 0,"at":float(c.model.data.total_time)}

func guard(id: int) -> String:
	var s=state(); var p=c.game.players.get(id)
	if s.resetting or absf(s.height-geometry.CENTER.y)>.015: return "先在侧院检修井口按左键升起空舱，再开舱门进入。"
	if not inside(p,s.height): return "先走进侧院检修井的单人维护舱。"
	if s.door>.01 or s.door_goal>0: return "先按左键关闭密闭门，再接管梯笼。"
	for ally_id in c.game.players:
		var at=c.game.players[ally_id].global_position-c.ORIGIN-Vector3(geometry.CENTER.x,s.height,geometry.CENTER.z)
		if int(ally_id)!=id and absf(at.x)<.42 and absf(at.z)<.42 and at.y> -.2 and at.y<2.4: return "请让同伴退出维护舱，保持门槛净空。"
	return ""

func claim(id: int):
	var s=state(); var p=c.game.players[id]
	s.owner=id; s.token=c.member_tokens.get(id,""); s.riding=true
	s.offset=[p.position.x-c.ORIGIN.x-geometry.CENTER.x,p.position.z-c.ORIGIN.z-geometry.CENTER.z]

func release(id: int):
	if state().get("owner",0)==id: state().riding=false
	drive={}
	if riders.has(id) and c.game.players.has(id): c.game.players[id].traversing=false; c.game.players[id].collision_mask=9
	riders.erase(id)

func tick(delta: float):
	var s=state()
	if s.is_empty(): return
	var dt=clampf(delta,0,.1); var id=int(s.owner); var before=float(s.height)
	if id!=0 and (not c.game.players.has(id) or s.token!=c.member_tokens.get(id,"!") or c.game.players[id].downed):
		abandon_claim(); id=0
		w.commit()
	s.door=move_toward(s.door,s.door_goal,dt*1.5)
	if s.resetting:
		var stop=geometry.CENTER.y if c.model.data.five_day.event=="D5-03" else geometry.PARKED
		var next=move_toward(s.height,stop,dt*1.2)
		if s.door<.01 and sweep_clear(s.height,next): s.height=next
		if absf(s.height-stop)<.001: s.resetting=false
	elif id==0 and c.model.data.five_day.event!="D5-03":
		# Return the unused enclosure into the well, with its actual walls and
		# collision bodies. Closing a cover over a hidden collider is not enough.
		s.door_goal=0.0
		var next=move_toward(s.height,geometry.PARKED,dt*1.2)
		if s.door<.01 and sweep_clear(s.height,next): s.height=next
	elif s.riding and not drive.is_empty() and float(c.model.data.total_time)-float(drive.at)<.3 and drive.token==s.token and s.door<.01:
		var next=clampf(s.height+int(drive.axis)*dt*1.2,geometry.BOTTOM,geometry.CENTER.y)
		if sweep_clear(s.height,next,id): s.height=next
	if s.riding and c.game.players.has(id): place(c.game.players[id],s)
	if s.riding and before<geometry.CENTER.y-.001 and s.height>=geometry.CENTER.y-.001 and w.underground.repair.state().get("latched",false): w.underground.repair.state()["surfaced"]=true

func place(p,s: Dictionary):
	p.position=c.ORIGIN+Vector3(geometry.CENTER.x+float(s.offset[0]),s.height,geometry.CENTER.z+float(s.offset[1])); p.target_pos=p.position
	p.velocity=Vector3.ZERO; p.traversing=true; p.collision_mask=0; riders[p.peer_id]=true

func pose(p) -> bool:
	if not is_instance_valid(c) or w==null or not w.enabled(): return false
	var s=c.public.five_day.world.get("well_lift",{})
	if s.is_empty() or not s.riding or int(s.owner)!=p.peer_id:
		if riders.has(p.peer_id): p.traversing=false; p.collision_mask=9; riders.erase(p.peer_id)
		return false
	place(p,s); p.rotation.y=p.yaw
	if p.local: p.camera.rotation=Vector3(p.pitch,0,0); p.camera.position=Vector3(0,1.64,0)
	return true

func local_tick(delta: float):
	var p=c.game.local_player
	var s=c.public.five_day.world.get("well_lift",{})
	if not is_instance_valid(p) or c.public.five_day.event!="D5-03" or s.get("owner",0)!=p.peer_id or s.door>.01 or s.door_goal>0 or not inside(p,s.height):
		sent_axis=0; pulse=0.
		return
	var axis=0
	if c.game.pointer.gameplay() and not c.game.ui_block:
		if Motion.active:
			var travel=Motion.forward()
			var direction=int(signf(travel))
			if absf(travel)>=(RELEASE if direction==sent_axis else ENGAGE): axis=direction
		else:
			axis=int(Input.is_physical_key_pressed(KEY_W))-int(Input.is_physical_key_pressed(KEY_S))
	pulse-=delta
	# Direction changes and braking are immediate. Renew only a live drive
	# or a neutral claim after re-entering the lower car and sealing it.
	if axis==sent_axis and (pulse>0 or (axis==0 and s.riding)): return
	if sent_axis!=0 and axis!=sent_axis and not landing(s.height): geometry.depth.engage_brake(false)
	sent_axis=axis; pulse=.1
	c.request("five_well_lift","down" if axis<0 else "up" if axis>0 else "stop","")

func visuals():
	var s=c.public.five_day.world.get("well_lift",{})
	if s.is_empty(): return
	geometry.pose(s.height,s.door)
	c.targets[CALL].collision_layer=4 if c.public.five_day.event=="D5-03" and int(s.owner)==0 and absf(s.height-geometry.CENTER.y)>.015 else 0
	# The control travels with the cabin, but its task approach must remain at
	# the supported outdoor landing while the empty cabin is below ground.
	c.targets[CONTROL].set_meta("approach",Vector3(0,geometry.CENTER.y-s.height,1.2) if int(s.owner)==0 and absf(s.height-geometry.CENTER.y)>.015 else Vector3.ZERO)
	for id in nearby_masks.keys():
		if not c.game.players.has(id): nearby_masks.erase(id)
	# Ordinary co-op peers can pass through each other elsewhere. In this
	# physically single-person enclosure their existing layer-2 capsules must
	# also collide; narrow walls alone cannot prevent overlapping avatars.
	for id in c.game.players:
		var p=c.game.players[id]; var at=p.global_position-c.ORIGIN-Vector3(geometry.CENTER.x,s.height,geometry.CENTER.z)
		var near=absf(at.x)<1.8 and absf(at.z)<1.8 and absf(at.y)<2.5
		if near and p.collision_mask!=0 and not p.hidden:
			if not nearby_masks.has(id): nearby_masks[id]=p.collision_mask
			p.collision_mask|=2
		elif not near and nearby_masks.has(id):
			if p.collision_mask!=0: p.collision_mask=nearby_masks[id]
			nearby_masks.erase(id)
	for key in [CONTROL,DOOR]: c.targets[key].collision_layer=4 if c.public.five_day.event=="D5-03" else 0

func bank_pose(at: Vector3) -> bool:
	if geometry==null or not at.is_finite(): return false
	var local=at-c.ORIGIN
	var legacy=Space.legacy(c,"well",local)
	# Only the outdoor service shaft's lower workbench bank, away from
	# the cage opening. The bathroom hatch and other tunnels are unrelated.
	return absf(local.y-geometry.BANK)<.25 and legacy.x> -20.85 and legacy.x< -16.8 and legacy.z> -27.1 and legacy.z< -25.1

func parked_at_bank(s: Dictionary) -> bool:
	return geometry!=null and not s.get("riding",true) and not s.get("resetting",true) and float(s.get("door",0))>.99 and s.get("door_goal",0)==1 and absf(float(s.get("height",0))-geometry.BOTTOM)<.015

func resume_bank_claim() -> bool:
	var s=state(); var f=c.model.data.five_day
	if f.event!="D5-03" or not f.done.has("cage") or int(f.cage_claim)!=int(s.owner) or not parked_at_bank(s): return false
	var token=str(s.token)
	var saved=c.model.data.get("members",{}).get(token,{})
	var pos=saved.get("position",[])
	if saved.get("stage","")!="home" or saved.get("layout_revision","")!=c.Layout.REVISION or pos.size()!=3 or not bank_pose(Vector3(pos[0],pos[1],pos[2])): return false
	if c.model.data.get("vitals_profiles",{}).get(token,{}).get("downed",false): return false
	var id=int(c.member_tokens.find_key(token)) if token in c.member_tokens.values() else 0
	if id==0 or not c.game.players.has(id): return false
	s.owner=id; f.cage_claim=id
	clear_work_holds(f)
	w.underground.repair.cancel_unfinished_crank()
	var repair=w.underground.repair.state()
	if not repair.get("inserted",false) and repair.get("token","")==token: repair.holder=id
	var tools=w.underground.tools_line.state()
	if tools.get("mode","")=="taken" and tools.get("token","")==token: tools.holder=id
	return true

func surface_position() -> Vector3: return c.ORIGIN+geometry.CENTER+Vector3(0,.03,1.2)

func saved_position(id: int,fallback: Vector3) -> Vector3:
	if not is_instance_valid(c) or geometry==null: return fallback
	var s=state()
	if int(s.get("owner",0))!=id: return fallback
	var p=c.game.players.get(id)
	if c.model.data.five_day.event=="D5-03" and s.token==c.member_tokens.get(id,"!") and parked_at_bank(s) and bank_pose(fallback) and is_instance_valid(p) and not p.downed and not p.traversing and c.residential_space.clear_position(c,fallback):
		return fallback
	return surface_position()

func restore_saved_bank(id: int,at: Vector3,fallback: Vector3) -> Vector3:
	var s=state()
	var owns=int(s.get("owner",0))==id and s.get("token","")==c.member_tokens.get(id,"!")
	if owns and parked_at_bank(s) and c.residential_space.clear_position(c,at): return at
	# A lost cabin, changed layout or obstructed floor cannot restore a lower
	# body. In particular a departed peer cannot steal a subsequent claim.
	if owns: abandon_claim()
	return c.residential_space.restore_position(c,surface_position(),fallback)

func clear_work_holds(f: Dictionary):
	for key in ["cage","plate","module","mark","crank","rubbing","return"]: f.holds.erase(key)

func abandon_claim():
	var s=state(); var f=c.model.data.five_day
	release(int(s.owner)); s.owner=0; s.token=""; s.riding=false; s.resetting=true; s.door_goal=0.0; f.cage_claim=0
	if f.event!="D5-03": return
	f.done.erase("cage"); clear_work_holds(f)
	w.underground.repair.recover_interrupted()

func restore():
	if is_instance_valid(c):
		for id in riders:
			if c.game.players.has(id): c.game.players[id].traversing=false; c.game.players[id].collision_mask=9
		for id in nearby_masks:
			if c.game.players.has(id) and c.game.players[id].collision_mask!=0: c.game.players[id].collision_mask=nearby_masks[id]
	riders={}; nearby_masks={}; drive={}; geometry=null; sent_axis=0; pulse=0.

static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	for key in ["height","door","door_goal","owner"]:
		if not (s.get(key) is int or s.get(key) is float) or not is_finite(float(s[key])): return false
	# v8's lower maintenance bank is -9.975; legacy saves stop at -9.280532.
	if s.owner<0 or s.owner!=floor(s.owner) or s.height< -9.976 or s.height>.176 or s.door<0 or s.door>1 or (s.door_goal!=0 and s.door_goal!=1): return false
	if not s.get("token") is String or s.token.length()>64 or not s.get("riding") is bool or not s.get("resetting") is bool: return false
	if not s.get("offset") is Array or s.offset.size()!=2: return false
	for n in s.offset:
		if not (n is int or n is float) or not is_finite(float(n)) or absf(n)>.17: return false
	return s.owner==0 and s.token.is_empty() and not s.riding or s.owner>0 and not s.token.is_empty()
