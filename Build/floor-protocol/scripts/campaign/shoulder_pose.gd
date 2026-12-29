extends RefCounted
## One pose per player. The network owns the pair, not the animation:
## jumping off or losing the carrier releases control before the last frame.
const Chase=preload("res://scripts/campaign/ride_pose.gd")
var rider=false
var other=0
var serial=0
var amount=0.
var anchor=Vector3.ZERO
var heading=0.
var from=Vector3.ZERO
var start_heading=0.
var previous_heading=0.
var bob=0.
var bones={}
var gap=0.
var close=true
var mask=0
var previous_priority=0
var sight=PhysicsRayQueryParameters3D.new()

func active() -> bool:
	return other!=0

func start(p,partner,on_top: bool,token: int):
	serial=token; other=partner.peer_id; rider=on_top
	amount=0.; gap=0.; close=true
	from=p.global_position
	start_heading=p.rotation.y
	previous_heading=partner.rotation.y
	p.consume_jump(); p.pace.reset(); p.stance.low=false
	if rider:
		p.velocity=Vector3.ZERO; p.collision_layer=0
		p.remote_walk.reset(); p.campaign_pose_history.clear()
		p.motion_guard.travel_credit=0.
		p.yaw=partner.rotation.y; p.target_yaw=p.yaw
		# Sample the bearer's interpolated avatar after its render update.
		previous_priority=p.process_priority
		p.process_priority=partner.process_priority+1
		follow(p,partner)
	if p.local:
		p.shoulder.reset(); p.study.reset()
		mask=p.camera.cull_mask
		p.pitch=-.16
		p.arm_motion.conceal(); p.lamp.visible=false
		sight.collision_mask=9
		p.game.campaign.mesh_layers(partner.avatar,4)
		p.game.sound.effect("cloth",-20.,1.06)

func stop(p,at: Vector3):
	if not active(): return
	var partner=p.game.players.get(other)
	if rider:
		p.global_position=at; p.target_pos=p.position; p.last_safe=p.position
		p.motion_guard.air_since=-1.; p.motion_guard.travel_credit=0.
		p.collision_layer=2; p.velocity=Vector3.ZERO
		p.remote_walk.reset(); p.campaign_pose_history.clear()
		p.process_priority=previous_priority
		p.face_yaw(p.yaw); p.target_yaw=p.yaw
		p.avatar.locomotion="idle"; p.avatar.moving=false
		from=at; start_heading=p.yaw
	other=0
	if p.local:
		if is_instance_valid(partner): p.game.campaign.mesh_layers(partner.avatar,1)
		p.camera.cull_mask=mask; p.camera.fov=p.game.walking_fov
		var high=rider and p.game.campaign.shoulders.headroom(p,at)
		p.camera.position=Vector3.UP*(1.64+(.66*smoothstep(0.,1.,amount) if high else 0.))
		p.camera.rotation=Vector3(p.pitch,0,0)
		p.consume_jump(); p.game.sound.effect("step",-21.,.94)
	if p.downed or p.traversing or p.hidden or p.captured: clear_pose(p)

func clear_pose(p):
	amount=0.; bones.clear()
	if rider:
		p.avatar.rotation=Vector3(0,PI,0)
		p.avatar.position=Vector3.ZERO

func reset(p):
	stop(p,p.global_position)
	clear_pose(p)
	if p.local: p.camera.position=Vector3.UP*1.64

static func spend(p,cost: float):
	p.stamina=clampf(p.stamina-cost,0.,p.stamina_limit())
	if p.stamina<=0.: p.sprint_exhausted=true

func follow(p,base):
	p.global_position=base.global_position; p.target_pos=p.position
	p.grounded=true; p.velocity=Vector3.ZERO
	p.face_yaw(base.rotation.y)
	p.avatar.moving=false; p.avatar.locomotion="idle"
	if p.local:
		p.yaw+=angle_difference(previous_heading,base.rotation.y)
		previous_heading=base.rotation.y
		p.view_running=false

func physics(p,dt: float) -> bool:
	if not active():
		if amount>0.:
			amount=maxf(0.,amount-dt/.38)
			if amount<=0. or p.downed or p.hidden or p.traversing or p.captured: clear_pose(p)
		return false
	var partner=p.game.players.get(other)
	if not is_instance_valid(partner): return false
	if not p.game.campaign.paused: amount=minf(1.,amount+dt/.54)
	if rider: follow(p,partner)
	return rider

# Reuse the vehicle boom's near-plane probes. In narrow rooms mask both
# bodies together instead of looking through a neck or a pair of boots.
func camera(p,base,dt: float):
	var eye=base.avatar.global_position+Vector3.UP*(2.28 if rider else 1.59)
	var pivot=base.avatar.global_position+Vector3.UP*1.41
	var frame=Basis(Vector3.UP,p.yaw)*Basis(Vector3.RIGHT,clampf(p.pitch,-.92,.44))
	var room=Chase.clearance(p.get_world_3d().direct_space_state,sight,pivot,frame,3.54)
	gap=room if room<gap else lerpf(gap,room,1.-exp(-dt*9.))
	close=gap<(1.66 if close else 1.27)
	p.camera.cull_mask=1048569 if close else 1048573
	p.camera.fov=p.game.walking_fov if close else maxf(62.,p.game.walking_fov-12.)
	p.camera.global_transform=Transform3D(frame,eye if close else pivot+frame.z*gap)
	p.arm_motion.conceal(); p.lamp.visible=false

func render(p,dt: float):
	var partner=p.game.players.get(other)
	if active() and not is_instance_valid(partner): return
	if active():
		var base=partner if rider else p
		anchor=base.avatar.global_position
		heading=base.rotation.y
		bob=sin(base.avatar.clock*11.)*.024 if base.avatar.moving else sin(base.avatar.clock*3.)*.006
		if p.local: camera(p,base,dt)
	if not rider: return
	var blend=smoothstep(0.,1.,amount)
	var leap=sin(PI*blend)
	var feet=from if active() else p.global_position
	var side=1. if (feet-anchor).dot(Vector3.RIGHT.rotated(Vector3.UP,heading))>=0. else -1.
	var arc=Vector3(.31*side*leap,.63*blend+.19*leap,0).rotated(Vector3.UP,heading)
	p.avatar.global_position=feet.lerp(anchor,blend)+arc
	p.avatar.rotation.y=PI+angle_difference(p.rotation.y,lerp_angle(start_heading,heading,smoothstep(0.,.46,amount)))

# The walk clip still owns the bearer's stride. Solve the rider's hips,
# knees and both pairs of hands on the fitted skins after locomotion.
func pose(e):
	var rig=e.rig
	if bones.get("rig")!=rig.get_instance_id():
		bones={"rig":rig.get_instance_id()}
		for i in rig.get_bone_count():
			var key=e.actor.Motion.tag(rig.get_bone_name(i))
			if key in ["hips","spine","head"]: bones[key]=i
	if not bones.has("hips") or not bones.has("spine"): return
	var blend=smoothstep(0.,1.,amount)
	var axis=Basis(Vector3.UP,heading)
	var dip=sin(PI*blend)
	var hip=bones.hips
	var offset=Vector3.DOWN*(.095*dip if not rider else 0.)
	if rider:
		var seat=anchor+axis*Vector3(0,1.615+bob,.145)
		offset=(seat-e.world_pose(hip).origin)*blend
	var parent=rig.get_bone_parent(hip)
	var frame=rig.global_basis if parent<0 else e.world_pose(parent).basis
	rig.set_bone_pose_position(hip,rig.get_bone_pose_position(hip)+frame.inverse()*offset)
	var lean=(.20 if rider else .14)*blend+.16*dip
	e.orient(bones.spine,Basis(axis.x,-lean)*e.world_pose(bones.spine).basis.orthonormalized())
	if bones.has("head"):
		var glance=clampf(angle_difference(heading,e.player.yaw),-.68,.68)*blend if rider else 0.
		e.orient(bones.head,Basis(axis.y,glance)*Basis(axis.x,lean*.72)*e.world_pose(bones.head).basis.orthonormalized())
	for side in e.chains:
		var chain=e.chains[side]
		var s=-1. if side=="left" else 1.
		if chain.has("foot") and chain.has("shin") and chain.has("thigh"):
			var ankle=e.world_pose(chain.foot)
			if rider:
				var boot=anchor+axis*Vector3(s*.235,1.04+bob,-.22)
				var goal=ankle.origin.lerp(boot,blend)+axis*Vector3(s*.19,.155,-.08)*dip
				var flat=(rig.global_basis*rig.get_bone_global_rest(chain.foot).basis).orthonormalized()
				e.bend(chain.thigh,chain.shin,chain.foot,goal,axis*Vector3(s*.41,.44,-1))
				e.orient(chain.foot,ankle.basis.orthonormalized().slerp(Basis(axis.x,-.32)*flat,blend))
			elif dip>.01:
				e.bend(chain.thigh,chain.shin,chain.foot,ankle.origin-offset,axis*Vector3(s*.27,0,-1))
				e.orient(chain.foot,ankle.basis.orthonormalized())
		# Reach late, after the turn. The passenger braces against the
		# sides of the head, the bearer's fingers wrap around each shin.
		var reach=smoothstep(.42,.96,amount)
		var grip=Vector3(s*.34,1.195,-.21) if not rider else Vector3(s*.125,1.725,.023)
		grip.y+=bob
		var to=e.world_pose(chain.hand).origin.lerp(anchor+axis*grip,reach)
		e.reach_with_clavicle(chain,to)
		e.solve(side,to)
		if e.palms.has(side) and reach>0.:
			var normal=Vector3(-s,-.48 if rider else .05,.44 if not rider else .0).normalized()
			var fingers=Vector3(-s*.35,-.24,-1.).slide(normal).normalized()
			var palm=axis*Basis(normal,fingers,normal.cross(fingers))
			var wrist=e.world_pose(chain.hand).basis.orthonormalized()
			e.orient(chain.hand,wrist.slerp(palm*e.palms[side].frame.inverse(),reach))
