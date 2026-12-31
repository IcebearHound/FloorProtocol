extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const BPFace=preload("res://scripts/campaign/five_day_bp_face.gd")
const StatusPanel=preload("res://scripts/campaign/five_day_well_status_panel.gd")
## Four physical maintenance stages share the lift's identity-bound operator.
const BINDINGS={"well_plate":"five_well_plate","well_module":"five_well_module","well_mark":"five_well_mark","well_crank":"five_well_crank","well_rubbing":"five_well_rubbing"}
var BENCH:
	get: return Space.point(c,"well",Vector3(-18.6,-9.305532,-25.35))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var props: Node3D
const Badge=preload("res://scripts/campaign/bypass_badge.gd")
var plate: Badge
var status: StatusPanel
var fittings: Node3D
var lever: Node3D
var wheel: Node3D
var paper: Node3D
var paper_text: Label3D
var idle_section=null
var slots=[]
var module_visuals=[]
var module_rest=[]
var module_socket: Node3D
var shown_module=0
var shown_owner=0
var pickup_started=0
var pickup_from=Transform3D.IDENTITY
var module_work_from=Transform3D.IDENTITY
var module_work_contact=Vector3.ZERO
var module_work_active=false
var withdraw_started=-1
var pickup_contact=Vector3.ZERO
var pickup_hand_from=Transform3D.IDENTITY
var pickup_contact_ready=false
var pickup_attached=false
var pickup_lift_started=0
const BENCH_APPROACH_Z=-.62
const PICKUP_REACH_MSEC=300.0
const PICKUP_LIFT_MSEC=550.0
const CONTACT_DISTANCE=.018
const SEAT_DISTANCE=.025
const CONTACT_ANGLE=.08

# House the entire 170 mm base on the tray, flush to the table's
# front edge. The short-armed operators gain 30 mm of real reach.
static func tray_offset(index: int) -> Vector3:
	return Vector3(-.70+index*.23,1.28,-.24)

static func expected(data: Dictionary) -> int: return int(str(data.five_day.codes.section).trim_prefix("M-"))%3+1
func state() -> Dictionary: return c.model.data.five_day.world.get("well_repair",{})

func label(text: String,at: Vector3,pixel: float=.0025) -> Label3D:
	var node=Label3D.new(); props.add_child(node); node.position=at; node.text=text; node.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); node.font_size=24; node.pixel_size=pixel; node.rotation.y=PI; node.outline_size=3; return node

func setup(world):
	_world=weakref(world); c=w.c
	props=Node3D.new(); props.name="LowVoltageMaintenance"; w.root.add_child(props)
	var solid=StaticBody3D.new(); props.add_child(solid); w.underground.well.body_shape(solid,BENCH+Vector3(0,.41,0),Vector3(1.65,.82,.65))
	# A real raised tray supports all three modules at standing hand height.
	# Its footprint stays on the .65 m tabletop, behind the existing front edge.
	var rack=StaticBody3D.new(); rack.name="BypassModuleRack"; props.add_child(rack)
	for bar in [[Vector3(-.47,1.27,-.22),Vector3(.70,.02,.21)],[Vector3(-.79,1.04,-.21),Vector3(.035,.44,.18)],[Vector3(-.15,1.04,-.21),Vector3(.035,.44,.18)]]:
		w.underground.well.body_shape(rack,BENCH+bar[0],bar[1])
	lever=Node3D.new(); props.add_child(lever); lever.position=BENCH+Vector3(.05,1.12,-.32)
	# Feed the original rubbing from the face of the housing; it must
	# not wind up behind the witness gauge or below the tray.
	paper=Node3D.new(); props.add_child(paper); paper.name="SectionImpression"
	paper.position=BENCH+Vector3(.397,1.052,-.292)
	paper.rotation.y=PI
	paper_text=label("",Vector3(0,0,.007),.0017)
	paper_text.reparent(paper,false); paper_text.rotation=Vector3.ZERO
	paper_text.outline_size=0; paper_text.modulate=Color("1e272b")
	# The plate scene's origin is its lower edge. Face the real lettering
	# towards the operator instead of drawing a second label through the steel.
	var plaque=w.Assets.instantiate("maintenance_plate")
	props.add_child(plaque)
	plaque.rotation.y=PI
	plaque.scale=Vector3.ONE*1.5
	plaque.position=BENCH+Vector3(-.52,1.50-.075*plaque.scale.y,-.22)
	plate=Badge.new()
	plate.fit(plaque)
	status=StatusPanel.new(); status.install(props,BENCH)
	fittings=preload("res://scripts/campaign/well_fittings.gd").new()
	props.add_child(fittings); fittings.build(self)
	var at={"well_plate":Vector3(-.52,1.5,-.22),"well_module":Vector3(.40,1.28,-.32),"well_mark":Vector3(.05,1.22,-.36),"well_crank":Vector3(.67,1.02,-.44),"well_rubbing":Vector3(.397,1.052,-.31)}
	for station in BINDINGS:
		# Front edge -.325 + capsule radius .27 + .025 clearance = -.62.
		# The right shoulder is offset toward -X when facing this workbench.
		var key=BINDINGS[station]; w.anchor(key,"检修台 · "+{"well_plate":"区段铭牌","well_module":"模块插座","well_mark":"到位指示窗","well_crank":"红色手轮","well_rubbing":"铭牌拓印"}[station],BENCH+at[station],BENCH+Vector3(at[station].x+.18,.04,BENCH_APPROACH_Z))
		c.targets[key].get_child(0).shape.size=Vector3(.20,.20,.10)
	for i in 3:
		var pos=BENCH+tray_offset(i); var key="five_bypass_module_"+str(i+1)
		# Centre the body on the source object: a normal turn to walk away moves
		# the imported right shoulder across X, so +.18 was unsafe for pickup.
		w.anchor(key,"电源模块 BP-"+str(i+1),pos,BENCH+Vector3(pos.x-BENCH.x,.04,BENCH_APPROACH_Z))
		var module=w.Assets.instantiate("bypass_module"); props.add_child(module); module.position=pos
		# Original label +Z faces the player; terminals -Z face the box (+Z).
		# The real supporting wrist stays on the player's side of the housing.
		module.rotation.y=PI
		module.set_meta("bypass_number",i+1); module.get_node("ModuleID").text="BP-"+str(i+1)+"\n24V"
		BPFace.install(module)
		module_visuals.append(module); module_rest.append(module.transform)
		c.targets[key].get_child(0).shape.size=Vector3(.18,.18,.10); slots.append(key)
	module_socket=Marker3D.new(); module_socket.name="BypassSocketSeat"; props.add_child(module_socket)
	# The authored module's terminals are -Z. Turn them toward the existing
	# fusebox, at the original well_module target; the lip leaves its centre open.
	module_socket.global_transform=Transform3D(Basis(Vector3.UP,PI),c.targets[BINDINGS.well_module].global_position)
	var guides=fittings.Switchboard.new()
	guides.socket()
	guides.attach(module_socket,"BypassReceptacle")


## This is presentation of the host's existing selected/inserted custody. No
## bone, interpolation clock or mesh transform writes task progress or effects.
static func carrying(view: Dictionary,id: int) -> bool:
	var f=view.get("five_day",{}); var s=f.get("world",{}).get("well_repair",{}); var lift=f.get("world",{}).get("well_lift",{})
	return f.get("event","")=="D5-03" and int(s.get("selected",0)) in [1,2,3] and not s.get("inserted",false) and int(s.get("holder",lift.get("owner",0)))==id and not lift.get("resetting",false)

func presenting(p) -> bool:
	return is_instance_valid(p) and p.inventory.equipped=="well_bypass" and carrying(c.public,p.peer_id) and not p.downed and not p.hidden and not p.captured and not p.traversing and not p.inventory.bag_open and p.death_until<=p.game.state.get("elapsed",0) and is_instance_valid(p.equipment) and p.equipment.chains.has("right") and p.equipment.palms.has("right")

func module_palm_pose(p) -> Transform3D:
	# Callers must first establish cache availability. SkeletonModifier3D may
	# restore its input bones after Skin submission; never read those here.
	return p.equipment.well_module_pose.palm

func module_pose_available(p) -> bool:
	return is_instance_valid(p) and is_instance_valid(p.equipment) and not p.equipment.well_module_pose.is_empty() and p.equipment.well_module_pose.get("source","")=="skeleton_updated" and int(p.equipment.well_module_pose.get("rig_id",0))==p.equipment.rig.get_instance_id() and int(p.equipment.well_module_pose.get("model_id",0))==p.avatar.model.get_instance_id()

func module_pose_ready(p) -> bool:
	return module_pose_available(p) and Time.get_ticks_msec()-int(p.equipment.well_module_pose.ticks)<250

func has_lifted(index: int,id: int) -> bool:
	return shown_module==index and shown_owner==id and pickup_attached and Time.get_ticks_msec()-pickup_lift_started>=int(PICKUP_LIFT_MSEC)

func module_cache_pending(task: String,id: int) -> bool:
	# Keep the physical guard rejection. A delayed final Skin callback does
	# not mean that an already attached, fully lifted module was never held.
	var p=c.game.players.get(id)
	return task=="module" and operator(id) and presenting(p) and state().selected==expected(c.model.data) and has_lifted(int(state().selected),id) and not module_pose_ready(p)

func calibrate_module_grip(observed: Dictionary):
	if pickup_contact_ready: return
	# This is a static palm-local support offset from an observed final Skin,
	# never a replacement for the next final Skin contact/age checks.
	pickup_contact=observed.palm.basis.inverse()*(observed.palm.origin-observed.skin_hand.origin)
	pickup_hand_from=Transform3D(observed.palm.basis,observed.skin_hand.origin); pickup_contact_ready=true

func pose_angle(a: Transform3D,b: Transform3D) -> float:
	return a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion())

func module_target(p,skin_position: Vector3,skin_frame: Variant) -> Dictionary:
	# Skin uses the original mesh world transform; solver bones use rig world.
	# Map desired wrist/frame into solver space explicitly, while every object
	# binding still consumes the observed Skin palm in actual world space.
	var observed=p.equipment.well_module_pose
	# Desired-space conversion reads current source/rig node transforms; only
	# the static grip calibration persists across a delayed rendering frame.
	var rig_world=p.equipment.rig.global_transform; var mesh_world=observed.mesh_world
	for surface in p.equipment.well_palm_surfaces:
		var source=surface.source.get_ref()
		if is_instance_valid(source) and source.get_instance_id()==int(observed.palm_mesh_id): mesh_world=source.global_transform; break
	var position=rig_world*(mesh_world.affine_inverse()*skin_position)
	var frame: Variant=null
	if skin_frame is Basis: frame=(rig_world.basis*mesh_world.basis.inverse()*skin_frame).orthonormalized()
	return {"position":position,"frame":frame,"skin_position":skin_position,"skin_frame":skin_frame}

func track_module(p):
	var selected=int(c.public.five_day.world.well_repair.selected)
	if selected==shown_module and p.peer_id==shown_owner: return
	shown_module=selected; shown_owner=p.peer_id; pickup_started=Time.get_ticks_msec()
	pickup_from=module_visuals[selected-1].global_transform; module_work_active=false; withdraw_started=-1
	pickup_contact_ready=false; pickup_attached=false; pickup_lift_started=0

func module_working(p) -> bool:
	var hold=c.public.five_day.holds.get("module",{})
	return int(hold.get("actor",0))==p.peer_id and float(hold.get("progress",0))>0 and w.skill_checks.working(p.peer_id,w.Rules.find_task(c.public,"module"))

func carry_wrist(p) -> Transform3D:
	# One world-space pose for the operator, observers and cameras. As the
	# operator looks down, tuck the elbow instead of pointing a rigid arm
	# at the reticle. Keep the serial facing up and the terminals away.
	var avatar=p.avatar
	var eq=p.equipment
	var side=signf(avatar.to_local(eq.world_pose(eq.chains.right.arm).origin).x)
	var look=smoothstep(.10,.85,-p.pitch)
	var sway=avatar.view_sway() if p.game.head_bob else Vector3.ZERO
	var at=Vector3(side*(.252+.014*look),1.21-.075*look,.319-.087*look)
	if p.crouching: at.y-=.36
	at+=sway*.68
	var basis=avatar.global_basis.orthonormalized()*Basis(Vector3.UP,PI)
	var tilt=Basis.from_euler(Vector3(-.11-.09*look+sway.y,.21+sway.x,-.115+sway.z))
	var wrist=avatar.to_global(at)
	# Keep the load in front of the cabinet while sidestepping between
	# trays. Draw it in only near the bank, never during the socket push.
	var out=pickup_from.basis.z
	var distance=out.dot(p.global_position-pickup_from.origin)
	var facing=smoothstep(.35,.95,basis.z.dot(out))
	if distance>0. and facing>0.:
		wrist+=out*clampf(.275-out.dot(wrist-pickup_from.origin),0.,.12)*facing
	return Transform3D(basis*tilt,wrist)

static func lift_from_tray(tray: Transform3D,carry: Transform3D,t: float) -> Transform3D:
	# Break contact vertically, pull clear of the guides, then turn the
	# wrist. A straight diagonal sweep cuts through the neighbouring BP.
	var lifted=tray.translated_local(Vector3(0,.034*smoothstep(0.,.21,t),.185*smoothstep(.1,.54,t)))
	var pose=lifted.interpolate_with(carry,smoothstep(.42,1.,t))
	pose.origin.y-=.009*sin(PI*smoothstep(.78,1.,t))
	return pose

func loaded_wrist(p,pose: Transform3D,contact: Vector3,brace: float) -> Dictionary:
	var target=module_target(p,pose.origin-pose.basis*contact,Basis(pose.basis.y,-pose.basis.z,-pose.basis.x))
	target.brace=brace
	return target

func module_hand_target(p) -> Dictionary:
	track_module(p)
	var eq=p.equipment
	var wrist=carry_wrist(p)
	# A slow post-draw/screenshot must not discard a known static offset and
	# send the wrist back to the opposite nominal pose during the reach.
	if not module_pose_available(p): return {"position":wrist.origin,"frame":Basis(wrist.basis.y,-wrist.basis.z,-wrist.basis.x)}
	var observed=eq.well_module_pose
	calibrate_module_grip(observed)
	if not pickup_attached:
		var reach=clampf(float(Time.get_ticks_msec()-pickup_started)/PICKUP_REACH_MSEC,0,1)
		var hand=pickup_from.translated_local(-pickup_contact)
		var take=pickup_hand_from.interpolate_with(hand,smoothstep(0.,1.,reach))
		take.origin+=pickup_from.basis.z*.041*sin(PI*reach)
		return module_target(p,take.origin,Basis(take.basis.y,-take.basis.z,-take.basis.x))
	var lift=clampf(float(Time.get_ticks_msec()-pickup_lift_started)/PICKUP_LIFT_MSEC,0,1)
	if not module_working(p) or lift<1:
		if module_work_active:
			# On interruption, retract from the last actual contact rather
			# than snapping to the hip or restarting pickup at the shelf.
			module_work_active=false
			withdraw_started=Time.get_ticks_msec()
			module_work_from=observed.palm
		var pose=lift_from_tray(pickup_from,wrist.translated_local(pickup_contact),lift)
		if withdraw_started>=0:
			var back=smoothstep(0.,260.,float(Time.get_ticks_msec()-withdraw_started))
			if back<1.:
				pose=module_work_from.interpolate_with(pose,back)
				pose.origin+=module_work_from.basis.z*(.05*sin(PI*back))
				return loaded_wrist(p,pose,pickup_contact,back)
			withdraw_started=-1
		return loaded_wrist(p,pose,pickup_contact,smoothstep(.24,.90,lift))
	if not module_work_active:
		module_work_from=module_palm_pose(p)
		var hand=observed.skin_hand.origin
		module_work_contact=module_work_from.basis.inverse()*(module_work_from.origin-hand)
		module_work_active=true; withdraw_started=-1
	var task=w.Rules.find_task(c.public,"module"); var progress=clampf(float(c.public.five_day.holds.get("module",{}).get("progress",0))/float(task.get("seconds",3)),0,1)
	var seat=module_socket.global_transform; var entry=seat.translated_local(Vector3(0,0,.118))
	# The first part aligns the actual carried module outside the socket.
	# The rest pushes its four terminal contacts along the socket's axis.
	var pose=module_work_from.interpolate_with(entry,smoothstep(0,.4,progress)) if progress<.4 else entry.interpolate_with(seat,smoothstep(.4,1,progress))
	return loaded_wrist(p,pose,module_work_contact,1.-smoothstep(0.,.4,progress))

func sync_module_hand(p,_final_palm: Variant=null):
	if not presenting(p): return
	track_module(p)
	if not module_pose_ready(p): return
	# Calibrate at the first final Skin callback, before another frame can
	# spend the only nearby pickup window waiting to initialise this offset.
	calibrate_module_grip(p.equipment.well_module_pose)
	# The callback argument documents its source; only the published Skin cache
	# is authoritative here, including when ordinary visuals run again later.
	var pose: Transform3D=module_palm_pose(p)
	if not pickup_attached:
		# The same object stays supported until the final rendered Skin palm
		# actually touches it. No object interpolation can fake a pickup.
		if not pickup_contact_ready or pose.origin.distance_to(pickup_from.origin)>CONTACT_DISTANCE or pose_angle(pose,pickup_from)>CONTACT_ANGLE: return
		pickup_attached=true; pickup_lift_started=Time.get_ticks_msec()
	module_visuals[shown_module-1].global_transform=pose

func module_visuals_update(f: Dictionary,s: Dictionary):
	var selected=int(s.get("selected",0)); var owner=int(s.get("holder",f.world.get("well_lift",{}).get("owner",0))); var p=c.game.players.get(owner)
	for i in module_visuals.size():
		var module: Node3D=module_visuals[i]
		if selected!=i+1:
			module.show()
			if module.transform!=module_rest[i]: module.transform=module_rest[i]
			continue
		if s.get("inserted",false):
			module.show()
			var seat=module_socket.global_transform
			if module.global_transform!=seat: module.global_transform=seat
			continue
		if presenting(p):
			module.show()
			if module_pose_ready(p): sync_module_hand(p)
		elif not pickup_attached:
			# Selected custody can be pending physical pickup. A bag/modal pause
			# must not make its still-supported original object disappear.
			module.show()
			if module.transform!=module_rest[i]: module.transform=module_rest[i]
		else: module.hide()
	if selected==0 or s.get("inserted",false):
		shown_module=0; shown_owner=0; module_work_active=false; pickup_contact_ready=false; pickup_attached=false

func initialize():
	if c.model.data.five_day.event=="D5-03" and state().is_empty():
		c.model.data.five_day.world.well_repair={"selected":0,"inserted":false,"return_age":0.0,"plate_seen":0.0,"mark_seen":0.0,"turn":0.0,"latched":false,"call_sent":false,"surface_people":0}
		# Old rules-only saves do not certify a physical maintenance stage.
		for key in ["plate","module","mark","crank","rubbing"]: c.model.data.five_day.done.erase(key); c.model.data.five_day.holds.erase(key)
		c.model.data.five_day.branches.bypass_restored=false

func operator(id: int) -> bool:
	var p=c.game.players.get(id); var lift=w.underground.lift.state()
	return c.model.data.five_day.event=="D5-03" and is_instance_valid(p) and not p.downed and not p.hidden and not p.traversing and lift.get("owner",0)==id and lift.get("token","")==c.member_tokens.get(id,"!") and absf(p.position.y-BENCH.y)<1.0

func request(id: int,action: String):
	if not operator(id) or not action.is_valid_int() or not c.model.data.five_day.done.has("plate") or state().inserted: return
	var index=int(action)
	if index<1 or index>3 or w.request_context(id,slots[index-1]).is_empty(): return
	if not preload("res://scripts/campaign/physical_items.gd").aimed(c.game.players.get(id),c.targets.get(slots[index-1]),2.4): return
	if int(state().get("selected",0))>0 and int(state().get("holder",id))!=id: return
	# Walking away before real contact leaves the same object on its support.
	# Selecting it again must restart this presentation attempt, even though
	# authoritative selected custody is already the same BP number.
	if index==shown_module and id==shown_owner:
		if pickup_attached: return
		shown_module=0; pickup_contact_ready=false; module_work_active=false
	state().selected=index; state().holder=id; state().token=c.member_tokens.get(id,""); w.commit()
	# A deliberate reach at the tray means "take this one", including swaps.
	# The server now has the new holder, before any item receipt is issued.
	c.equip_owned_item(id,"well_bypass")

func looking(id: int,key: String) -> bool:
	var p=c.game.players.get(id)
	if not is_instance_valid(p) or not c.Reach.accessible(p,c.targets[key],2.4): return false
	var direction=(c.targets[key].global_position-p.position-Vector3.UP*1.64).normalized()
	var forward=Vector3(-sin(p.yaw)*cos(p.pitch),sin(p.pitch),-cos(p.yaw)*cos(p.pitch))
	return direction.dot(forward)>.94

func local_grip(p) -> Marker3D:
	if w==null or not is_instance_valid(fittings): return null
	var lift=c.public.five_day.world.get("well_lift",{})
	if int(lift.get("owner",0))!=p.peer_id: return null
	if lift.get("riding",false): return w.underground.well.depth.grip
	if w.local_hold=="crank" and w.hold_event=="D5-03" and Input.is_physical_key_pressed(KEY_E) and c.public.five_day.holds.has("crank"): return fittings.grip
	return null

# The HUD and compass must agree on which side of the shaft to use.
# A delayed glance is a suggestion, never a new condition on the lift.
func next_step(f,p) -> Dictionary:
	var car=f.world.get("well_lift",{})
	var s=f.world.get("well_repair",{})
	if s.is_empty() or car.is_empty() or w==null: return {}
	var u=w.underground
	var lift=u.lift
	var inside=lift.inside(p,car.height)
	var bottom=absf(car.height-u.well.BOTTOM)<.015
	var top=absf(car.height-u.well.CENTER.y)<.015
	var returning=f.done.has("rubbing")
	if int(car.owner) not in [0,p.peer_id]:
		return {"title":"在卫生间指示窗协助井下队友","key":"five_bypass_indicator"}
	if car.riding:
		var title="带上拓印，升回地面" if returning else "下到检修台"
		if bottom and not returning: title="打开舱门，去检修台"
		if top and returning: title="打开舱门，带拓印回屋"
		return {"title":title,"key":lift.CONTROL}
	if inside:
		if car.door_goal>0:
			if top and returning: return {"title":"带着拓印回屋","key":"home_door"}
			if bottom and not returning: return {} # Stepping out to the bench.
			return {"title":"关上舱门","key":lift.CONTROL}
		return {"title":"握住手轮","key":lift.CONTROL}
	if not f.done.has("cage"):
		var line=f.world.get("well_tools",{})
		var mode=line.get("mode","")
		# The work is at the shaft. Only the indoor operator needs the
		# dispatch controls. Never lead a runner back to the trolley.
		if c.residential_space.inside_home(c,p.global_position):
			var can_ring=f.items.get("fixed_alarm",false) and f.world.get("preparation",{}).get("alarm_energy",0)>0
			if can_ring and not f.world.get("well_aid",{}).get("alarm_on",false):
				var remote=u.aid.phone_step(f)
				if not remote.is_empty(): return remote
				return {"title":"在卫生间指示窗开外墙喇叭","key":"five_bypass_indicator"}
			if mode in ["ready","returning"]:
				return {"title":"在卫生间指示窗把工具箱送到井口","key":"five_bypass_indicator"}
		if mode=="outbound" and line.get("blocked",false) and c.Reach.accessible(p,c.targets[u.tools_line.KEY],2.2):
			return {"title":"导索受阻，顺手接住工具箱","key":u.tools_line.KEY}
		if car.resetting: return {"title":"给空舱让路","key":lift.CALL}
		if not top:
			var near=p.global_position.distance_to(c.ORIGIN+u.well.CENTER)<3.
			return {"title":"叫回空舱" if near else "沿车库西墙去检修井","key":lift.CALL}
		return {"title":"走进维护舱" if car.door_goal>0 else "拉开舱门","key":lift.CONTROL if car.door_goal>0 else lift.DOOR}
	if returning and top and s.get("surfaced",false): return {"title":"带拓印进屋，关好前门","key":"home_door"}
	if returning and (u.watch.checked or lift.inside(p,car.height,1.12)):
		return {"title":"回到维护舱" if car.door_goal>0 else "拉开舱门","key":lift.CONTROL if car.door_goal>0 else lift.DOOR}
	if returning: return {"title":"在台下监视器查看井口","key":u.watch.TARGET}
	if top: return {"title":"回到维护舱，下井检修","key":lift.DOOR}
	if f.done.has("plate") and not s.inserted:
		if s.selected==0:
			var number=expected(c.public)
			return {"title":"拿起架上的 BP-"+str(number)+" 电源模块","key":slots[number-1]}
		if s.selected!=expected(c.public): return {"title":"拿错了，再看一眼铭牌","key":BINDINGS.well_plate}
		var index=int(s.selected)
		# A reach can still be pending if the operator backed away, ducked
		# or resumed a save. Point to the part, not the empty socket.
		if not has_lifted(index,p.peer_id):
			var part="BP-"+str(index)
			var title="靠近 "+part+" 正面" if presenting(p) else "拿起 "+part
			if p.crouching: title="站起身拿 "+part
			return {"title":title,"key":slots[index-1]}
		return {"title":"插入 BP-"+str(index),"key":BINDINGS.well_module}
	return {}

func guard(task: String,id: int) -> String:
	if task=="return":
		var p=c.game.players.get(id); var lift=w.underground.lift.state(); var f=c.model.data.five_day
		if not is_instance_valid(p) or p.downed or p.hidden or p.traversing or lift.get("owner",0)!=id or lift.get("token","")!=c.member_tokens.get(id,"!"): return "请由本次下井的操作者带回拓印。"
		if not state().get("latched",false) or not w.underground.state().metro_latched or not f.items.get("plate_rubbing",false): return "先转动红轮锁住通往车站的铁门，再拿走旁边的拓印。"
		if not state().get("surfaced",false) or absf(lift.height-w.underground.well.CENTER.y)>.015: return "在维护舱里按住 W 升到地面，再沿车库外的窄路回家。"
		var entrance=c.Layout.home_point(c,"EntryInside"); var hinge=c.door_pivot("home_door").global_position
		var inward=entrance-hinge; inward.y=0
		# The broad home bounds include the entrance porch. Require the operator
		# to cross the original threshold toward the authored interior anchor.
		if not c.residential_space.inside_home(c,p.global_position) or (p.global_position-hinge).dot(inward.normalized())<.45: return "带着拓印进屋。"
		return ""
	if not operator(id): return "让下井的队员来操作检修台。"
	var s=state()
	if task=="plate" and s.plate_seen<2: return "看清铭牌上的路段编号和 BP 编号。"
	if task=="module" and s.selected!=expected(c.model.data): return "插不上。铭牌上刻的是 BP-"+str(expected(c.model.data))+"。"
	if task=="module":
		var p=c.game.players.get(id)
		if not has_lifted(int(s.selected),id) or not module_pose_ready(p): return "贴近架子，先把模块拿稳。"
		# Hold progress and custody still belong to the original host rules.
		# Before their final tick, require the rendered palm to reach the seat;
		# a solver target or a completed timer cannot certify physical contact.
		var progress=float(c.model.data.five_day.holds.get("module",{}).get("progress",0))
		var seconds=float(w.Rules.find_task(c.model.data,"module").get("seconds",3))
		if progress>=seconds*.96:
			var actual=module_palm_pose(p); var seat=module_socket.global_transform
			if actual.origin.distance_to(seat.origin)>SEAT_DISTANCE or pose_angle(actual,seat)>CONTACT_ANGLE: return "再靠近检修台一点，把模块推入插座。"
	if task=="mark" and (not s.inserted or s.return_age<3 or s.mark_seen<1.5): return "看着黄把手旁的小窗，显示「到位」后再看一会儿。"
	if task=="crank" and (not s.inserted or s.return_age<3 or s.mark_seen<1.5): return "装好电源模块，看着黄把手旁的小窗，等它显示「到位」。"
	if task=="rubbing" and (not s.latched or not w.underground.state().metro_latched): return "先转动红轮，把通往车站的铁门锁好。"
	return ""

func effect(task: String,id: int):
	var s=state(); var u=w.underground.state()
	if task=="return":
		var lift=w.underground.lift; lift.release(id); lift.state().owner=0; lift.state().token=""; lift.state().resetting=false
		w.underground.aid.state().alarm_on=false
	if task=="module": s.inserted=true; s.return_age=0.0; u.metro_power=true
	if task=="crank":
		s.turn=1.0; s.latched=true; u.metro_latched=true; u.gates.metro=0.0
		cough(id)
		c.game.sound.spatial("door",w.underground.gates.metro.global_position,-18)

func cough(id: int):
	if state().get("cough_sent",false): return
	state()["cough_sent"]=true
	# Media adapter plays the authored spatial well-cough.wav alongside this
	# accessible subtitle; it never records or replays a participant's microphone.
	c.model.record_dialogue("维护舱外近场 · 来源无法确认","[舱门外传来一声咳嗽]",id)

func tick(delta: float):
	var s=state()
	if s.is_empty() or c.model.data.five_day.event!="D5-03": return
	var dt=clampf(delta,0,.25); var lift=w.underground.lift.state(); var id=int(lift.get("owner",0))
	s.surface_people=0
	var people=c.game.players.values()+w.actors.values()
	for person in c.map.get_children():
		if person.has_meta("resident_index") and person is Node3D and person.visible: people.append(person)
	var mouth=c.ORIGIN+w.underground.well.CENTER
	for person in people:
		if is_instance_valid(person) and person.is_visible_in_tree() and person.global_position.distance_to(mouth)<2.8 and absf(person.global_position.y-mouth.y)<1.4 and c.game.clear_line(w.underground.watch.eye(),person.global_position+Vector3.UP): s.surface_people+=1
	if operator(id) and looking(id,BINDINGS.well_plate): s.plate_seen=minf(2,s.plate_seen+dt)
	if s.inserted:
		s.return_age=minf(3,s.return_age+dt)
		if not s.call_sent and s.return_age>=1:
			s.call_sent=true
			c.model.record_dialogue("近场呼叫 · 来源无法确认","好了，上来吧。",id)
		if s.return_age>=3 and operator(id) and looking(id,BINDINGS.well_mark): s.mark_seen=minf(1.5,s.mark_seen+dt)
	if not s.latched:
		s.turn=clampf(float(c.model.data.five_day.holds.get("crank",{}).get("progress",0))/3.0,0,1)
		w.underground.state().gates.metro=lerpf(.15,0,s.turn)
	if s.turn>=.67: cough(id)

func recover_interrupted():
	var s=state()
	if not s.get("inserted",false):
		var f=c.model.data.five_day
		for key in ["plate","module","mark","crank","rubbing"]: f.done.erase(key)
		f.branches.bypass_restored=false
		reset_attempt(); return
	# Delivery of power, the finished latch and taken evidence belong to
	# the world, not to the departing driver. Only incomplete motion resets.
	w.underground.aid.reset_attempt()
	w.underground.tools_line.reset_attempt()
	cancel_unfinished_crank()

func cancel_unfinished_crank():
	var s=state()
	if s.get("inserted",false) and not s.latched:
		s.turn=0.0; s.erase("cough_sent")
		w.underground.state().gates.metro=.15

func reset_attempt():
	if not is_instance_valid(c) or c.model.data.five_day.event!="D5-03" or state().is_empty(): return
	w.underground.aid.reset_attempt()
	w.underground.tools_line.reset_attempt()
	c.model.data.five_day.world.erase("well_repair"); initialize()
	var u=w.underground.state(); u.metro_power=false; u.metro_latched=false; u.gates.metro=.15
	c.model.data.five_day.items.erase("plate_rubbing")

func visuals():
	if not is_instance_valid(props): return
	var f=c.public.five_day; var s=f.world.get("well_repair",{})
	# Before maintenance there is no moving mechanism, only the seeded
	# section legend. Still apply the first snapshot and any reset to idle.
	if s.is_empty() and idle_section==f.codes.section: return
	idle_section=f.codes.section if s.is_empty() else null
	plate.stamp(str(f.codes.section),expected(c.public))
	var enabled=f.event=="D5-03" and not s.is_empty()
	module_visuals_update(f,s)
	const TASKS={"well_plate":"plate","well_module":"module","well_mark":"mark","well_crank":"crank","well_rubbing":"rubbing"}
	for station in BINDINGS:
		var task=TASKS[station]
		var target: Area3D=c.targets[BINDINGS[station]]
		var layer=4 if enabled and not f.done.has(task) and w.Rules.available(c.public,w.Rules.find_task(c.public,task)) else 0
		if target.collision_layer!=layer: target.collision_layer=layer
	for i in slots.size():
		var empty=pickup_attached and shown_module==i+1
		var target: Area3D=c.targets[slots[i]]
		var layer=4 if enabled and f.done.has("plate") and not s.inserted and not empty else 0
		if target.collision_layer!=layer: target.collision_layer=layer
	var handle=lever.rotation; handle.x=lerpf(-1.0,0,float(s.get("return_age",0))/3.0)
	var crank=wheel.rotation; crank.z=-float(s.get("turn",0))*TAU*2
	if lever.rotation!=handle: lever.rotation=handle
	if wheel.rotation!=crank: wheel.rotation=crank
	status.update_state(s)
	paper.visible=s.get("latched",false) and not f.items.get("plate_rubbing",false); paper_text.visible=paper.visible; paper_text.text=str(f.codes.section)
	fittings.sync(s,enabled,paper.visible)

func restore():
	idle_section=null
	props=null; plate=null; status=null; fittings=null; lever=null; wheel=null; paper=null; paper_text=null; slots=[]
	module_visuals=[]; module_rest=[]; module_socket=null; shown_module=0; shown_owner=0; module_work_active=false
	pickup_contact_ready=false; pickup_attached=false; pickup_lift_started=0

static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	if s.has("surfaced") and (not s.surfaced is bool or (s.surfaced and not s.get("latched",false))): return false
	if s.has("cough_sent") and not s.cough_sent is bool: return false
	for key in ["inserted","latched","call_sent"]:
		if not s.get(key) is bool: return false
	for key in ["selected","return_age","plate_seen","mark_seen","turn","surface_people"]:
		if not (s.get(key) is int or s.get(key) is float) or not is_finite(float(s[key])): return false
	if s.inserted and s.selected==0: return false
	if s.selected>0 and s.plate_seen<2: return false
	if not s.inserted and (s.return_age>0 or s.mark_seen>0 or s.turn>0 or s.latched): return false
	if s.mark_seen>0 and s.return_age<3: return false
	if s.turn>0 and (s.return_age<3 or s.mark_seen<1.5): return false
	if s.call_sent and (not s.inserted or s.return_age<1): return false
	if s.get("cough_sent",false) and s.turn<.67: return false
	if s.latched and (s.turn!=1 or s.return_age!=3): return false
	return s.selected>=0 and s.selected<=3 and s.selected==floor(s.selected) and s.return_age>=0 and s.return_age<=3 and s.plate_seen>=0 and s.plate_seen<=2 and s.mark_seen>=0 and s.mark_seen<=1.5 and s.turn>=0 and s.turn<=1 and s.surface_people>=0 and s.surface_people<=128 and s.surface_people==floor(s.surface_people)
