extends RefCounted
## Use the live avatar's skinned skeleton after its normal animation pass.
## Attachments are in vehicle space, so both seats bank with the same frame,
## but only the driver's hands follow the rotating fork.
const Motion=preload("res://scripts/actor_motion.gd")
const Cars=preload("res://scripts/campaign/road_models.gd")
const CarPose=preload("res://scripts/campaign/car_pose.gd")
const Cabin=preload("res://scripts/campaign/ride_cabin.gd")

static func posture_for(motor: bool,seat: int) -> String:
	return ("pillion" if seat==1 else "bike") if motor else "board"

static func start(p,v,seat: int) -> Dictionary:
	var rec={"v":v,"seat":seat,"start":p.global_position,"time":0.,"orbit":0.,"pitch":-.268,"delay":0.,"brake":false,"bones":{},"foot_error":0.,"view_mask":0,"avatar":p.avatar.visible,"flash":p.flashlight}
	var approach=v.frame.affine_inverse()*p.global_position
	rec.sample=v.frame; rec.parts=v.parts; rec.heading=v.motion.yaw
	rec.side=-1. if approach.x<0. else 1.
	rec.approach=clampf(absf(approach.x),.46,1.15)*rec.side
	p.traversing=true; p.collision_mask=0; p.velocity=Vector3.ZERO
	p.campaign_pose_history.clear(); p.consume_jump()
	p.crouching=false; p.grounded=true; p.flashlight=false
	rec.boarded=false
	if v.car: CarPose.start(rec)
	p.avatar.visible=true; p.avatar.locomotion="seated" if v.car else posture_for(v.motor,seat); p.avatar.moving=false
	if p.local:
		rec.view_mask=p.camera.cull_mask
		rec.ray=PhysicsRayQueryParameters3D.new()
		# Riders are already on the player layer outside the scenery mask.
		rec.ray.collision_mask=9
		rec.ray.exclude=[v.body.get_rid()]
		rec.gap=0.; rec.eye=false; rec.height=v.frame.origin.y
		rec.chase=p.camera.global_transform
		rec.input=Vector2.ZERO; rec.sprint=false
		if v.motor and not v.car: rec.pitch=-.36
		rec.mask=1048573; rec.fov=p.game.walking_fov
		rec.cabin=Cabin.new()
		rec.cabin.begin(p,rec)
		v.set_cabin_mix(true)
		if v.car:
			rec.returning=false; rec.glance=false; rec.rearm=Input.is_action_pressed(Cabin.REAR)
		p.arm_motion.conceal(); p.lamp.visible=false; p.pace.reset()
	return rec

static func restore(p,rec: Dictionary,at: Vector3):
	if rec.get("cabin")!=null:
		rec.v.set_cabin_mix(false)
		rec.cabin.close(p,rec)
	p.global_position=at; p.target_pos=p.position; p.last_safe=at
	p.velocity=Vector3.ZERO; p.traversing=false; p.collision_mask=9
	p.grounded=true; p.motion_guard.air_since=-1; p.campaign_pose_history.clear()
	p.avatar.locomotion="idle"; p.avatar.visible=rec.avatar if p.local else true
	p.pitch=-.09; p.face_yaw(p.yaw); p.flashlight=rec.flash
	if p.local:
		p.consume_jump(); p.camera.cull_mask=rec.view_mask
		p.camera.fov=p.game.walking_fov
		# Several physics ticks can run before the next marker projection.
		# Retire the old lens' arrows at the same instant as its camera.
		var markers=p.game.campaign.handbook.markers
		if is_instance_valid(markers):
			markers.trail.clear()
			markers.queue_redraw()
		if is_instance_valid(rec.v.visuals): rec.v.visuals.transform=Transform3D.IDENTITY
		p.camera.position=Vector3.UP*1.61; p.camera.rotation=Vector3(p.pitch,0,0)
		p.game.sound.effect("step",-21.,1.06)
		p.update_avatar_shadows()

static func look(p,rec: Dictionary,motion: Vector2):
	if rec.get("cabin")!=null and rec.cabin.look(p,rec,motion): return
	if rec.v.car:
		if rec.glance: return
		rec.returning=false
		if p.game.invert_y and not Cabin.PadMotion.active: motion.y=-motion.y
	rec.orbit=wrapf(rec.orbit-motion.x*p.game.sensitivity,-PI,PI)
	rec.pitch=clampf(rec.pitch-motion.y*p.game.sensitivity,-.72,.09)
	rec.delay=1.55

static func place(p,rec: Dictionary,dt: float):
	var v=rec.v
	rec.time+=dt
	var seat=v.frame.origin+v.frame.basis.z*(.72 if rec.seat==1 else .26 if v.motor else 0.)
	if v.car:
		var point=CarPose.position(rec)
		seat=v.frame*Vector3(point.x,0.,point.z)
		rec.boarded=v.phases[rec.seat]>=1. and not CarPose.passage(rec).get("out",false)
	else: rec.boarded=rec.time>=.44
	if p.global_position!=seat: p.global_position=seat
	p.target_pos=p.position; p.yaw=v.motion.yaw; p.target_yaw=p.yaw
	p.face_yaw(p.yaw); p.velocity=Vector3.ZERO; p.collision_mask=0
	p.traversing=true; p.avatar.visible=true
	p.avatar.locomotion="seated" if v.car else posture_for(v.motor,rec.seat); p.avatar.moving=false
	# One set of samples per chassis. A passenger shares the driver's
	# assembly but keeps an independent, obstruction-tested camera.
	var snap=dt<=0. or rec.sample.origin.distance_squared_to(v.frame.origin)>1.
	rec.previous_sample=v.frame if snap else rec.sample
	rec.sample=v.frame
	if rec.seat==0:
		rec.previous_parts=v.parts if snap else rec.parts
		rec.parts=v.parts
	if not p.local: return
	p.update_stamina(dt,false)
	rec.delay=maxf(0.,rec.delay-dt)
	if v.car:
		follow_car(p,rec,dt,snap)
		return
	if rec.delay<=0.:
		# Ease out of the shoulder view as we clear the garage rather
		# than whipping the whole boom back at the first metre/second.
		var follow=smoothstep(.8,5.,absf(v.motion.speed))*dt
		rec.orbit=lerp_angle(rec.orbit,0.,1.-exp(-4.6*follow))
		rec.pitch=lerpf(rec.pitch,-.345 if v.motor else -.268,1.-exp(-2.5*follow))
	rec.heading=p.yaw if snap else lerp_angle(rec.heading,p.yaw,1.-exp(-17.*dt))
	var face=Basis(Vector3.UP,rec.heading+rec.orbit)*Basis(Vector3.RIGHT,rec.pitch)
	# The wheels follow the actual contact plane. The boom absorbs vertical
	# steps, not throttle or steering; a relocation starts a fresh sample.
	rec.height=v.frame.origin.y if snap else lerpf(rec.height,v.frame.origin.y,1.-exp(-10.*dt))
	var anchor=v.frame.origin
	anchor.y=rec.height+(1.31 if v.motor else 1.13)
	var length=(4.45 if v.motor else 3.72)+absf(v.motion.speed)*.02
	var q=rec.ray
	var space=p.get_world_3d().direct_space_state
	var gap=clearance(space,q,anchor,face,length)
	# At pickup the garage is immediately behind the pillion. Start on
	# the open shoulder rather than inside a backpack. Only on mount:
	# never override mouse input when passing other walls on the road.
	if rec.time==0. and v.motor and gap<3.35:
		for angle in [-.63,.63]:
			var side=Basis(Vector3.UP,p.yaw+angle)*Basis(Vector3.RIGHT,rec.pitch)
			var room=clearance(space,q,anchor,side,length)
			if room>gap+.21:
				gap=room; face=side; rec.orbit=angle
	# Fold immediately in front of a wall, ease back out past a post. A
	# dead band prevents alternating between helmet and chase every tick.
	var close=gap<=(1.58 if rec.eye else 1.14)
	# A continuous wall approach fits inside the probe's safety margin.
	# Only a sudden occluder needs to bypass sub-frame interpolation.
	var retract=gap<rec.gap-.15
	if snap or gap<rec.gap: rec.gap=gap
	elif rec.eye and not close: rec.gap=1.58
	else: rec.gap=lerpf(rec.gap,gap,1.-exp(-6.*dt))
	var mask=1048569 if close else 1048573
	if p.camera.cull_mask!=mask: p.camera.cull_mask=mask
	# The third-person lens frames the road and the rear wheel, rather
	# than rendering the full peripheral area of the walking camera.
	var fov=p.game.walking_fov if close else maxf(58.,p.game.walking_fov-16.)
	rec.mask=mask; rec.fov=fov
	if p.camera.fov!=fov: p.camera.fov=fov
	var eye=p.global_position+Vector3.UP*(1.46 if v.motor else 1.73)
	var chase=Transform3D(face,eye if close else anchor+face.z*rec.gap)
	rec.previous_chase=chase if snap or retract or close!=rec.eye else rec.chase
	rec.chase=chase; rec.eye=close
	p.camera.global_transform=chase

# Frame the lower bumper, not the roof. Project its height to just above
# the 164 px instrument reserve at the quiet end of the zoom. Don't change
# boom length in response to a player's orbit, bumps or suspension travel.
static func chase_distance(spec: Dictionary,height: float,fov: float) -> float:
	var rear=spec.size.z*.5+absf(spec.hull.y)
	var drop=height-.145
	var projected=drop*cos(.255)+rear*sin(.255)
	var depth=rear*cos(.255)-drop*sin(.255)
	var fit=depth+projected/(.61*tan(deg_to_rad(fov)*.5))
	return clampf(fit,5.18+spec.size.z*.13,7.82)

static func follow_car(p,rec: Dictionary,dt: float,snap: bool):
	var v=rec.v; var m=v.motion
	var speed=absf(m.speed)
	var pace=smoothstep(2.,35.,speed)
	var pitch=-.244+.043*pace
	# A glance is a cut to the opposite end of the car, not a half-orbit
	# through a wall. Preserve a passenger's inspection angle on release.
	var chapter=p.game.campaign
	var held=Input.is_action_pressed(Cabin.REAR)
	if not held or not rec.boarded or p.game.ride_first_person or p.game.ui_block or chapter.modal_key=="handbook" or not p.game.pointer.gameplay():
		rec.rearm=held
	var glance=held and not rec.rearm
	if glance!=rec.glance:
		snap=true; rec.rise=0.; rec.glance=glance
	if not glance and (rec.returning or rec.delay<=0. and rec.seat==0):
		var follow=(3.5 if rec.returning else smoothstep(.23,3.85,speed))*dt
		rec.orbit=lerp_angle(rec.orbit,0.,1.-exp(-4.45*follow))
		rec.pitch=lerpf(rec.pitch,pitch,1.-exp(-3.18*follow))
		if rec.returning and absf(angle_difference(rec.orbit,0.))<.006 and absf(pitch-rec.pitch)<.006:
			rec.orbit=0.; rec.pitch=pitch; rec.returning=false
	# A mouse nudge while backing up must not rotate the camera through
	# another half-turn. Hold its present end until the user lets go.
	if rec.delay<=0.:
		var behind=rec.seat==0 and (m.speed<-.86 or rec.reverse>.8 and m.speed<.26)
		rec.reverse=move_toward(rec.reverse,1. if behind else 0.,dt*1.78)
	var look=0. if rec.delay>0. else m.steer*-.073*smoothstep(1.,9.,m.speed)
	var horizon=p.yaw+look
	rec.heading=horizon if snap else lerp_angle(rec.heading,horizon,1.-exp(-dt*lerpf(14.,8.4,pace)))
	# Let the local player actually see their door and footing. Ease
	# behind the car as it closes. A manual orbit always takes priority.
	var reveal=0.
	var approach=0.
	if not rec.boarded and rec.delay<=0.:
		var passage=CarPose.passage(rec)
		if not passage.get("swap",false):
			reveal=1.-smoothstep(.39,1.,v.phases[rec.seat])
			approach=passage.side*reveal*1.207
	var orbit=rec.heading+rec.orbit+approach+smoothstep(0.,1.,rec.reverse)*PI
	var boom_pitch=rec.pitch-.054*reveal
	if glance:
		orbit=p.yaw+(0. if rec.reverse>.5 else PI)
		boom_pitch=pitch
	var face=Basis(Vector3.UP,orbit)*Basis(Vector3.RIGHT,boom_pitch)
	var space=p.get_world_3d().direct_space_state
	rec.height=v.frame.origin.y if snap else lerpf(rec.height,v.frame.origin.y,1.-exp(-dt*13.5))
	var anchor=v.frame.origin
	var height=maxf(1.05,Cars.roof(v.code)*.762)
	anchor.y=rec.height+height+.135*pace
	var base_fov=clampf(p.game.walking_fov-14.,59.,73.)
	var length=lerpf(chase_distance(v.spec,height,base_fov)+.39*pace,4.44+v.spec.size.z*.13,reveal)
	var gap=clearance(space,rec.ray,anchor,face,length)
	# Lift the boom over a short wall instead of abruptly switching to a
	# first-person view. Retract immediately, extend with hysteresis.
	if gap<3.42 or rec.rise>.003:
		var high=Basis(Vector3.UP,orbit)*Basis(Vector3.RIGHT,boom_pitch-.86)
		var room=clearance(space,rec.ray,anchor,high,length)
		var amount=1.-smoothstep(1.21,3.42,gap) if room>gap+.35 else 0.
		rec.rise=maxf(amount,move_toward(rec.rise,0.,dt*2.84))
		if rec.rise>0.:
			face=Basis(Vector3.UP,orbit)*Basis(Vector3.RIGHT,maxf(-1.36,boom_pitch-.86*rec.rise))
			gap=clearance(space,rec.ray,anchor,face,length)
	var close=gap<(.91 if rec.eye else .69)
	var retract=gap<rec.gap-.17
	rec.gap=gap if snap or gap<rec.gap else lerpf(rec.gap,gap,1.-exp(-5.25*dt))
	var fov=base_fov+pace*8.7
	rec.fov=fov if snap else lerpf(rec.fov,fov,1.-exp(-dt*6.6))
	rec.mask=1048569 if close else 1048573
	var chase=Transform3D(face,CarPose.eye(rec,v.hull.global_transform) if close else anchor+face.z*rec.gap)
	rec.previous_chase=chase if snap or retract or close!=rec.eye else rec.chase
	rec.chase=chase; rec.eye=close
	p.camera.fov=rec.fov; p.camera.cull_mask=rec.mask
	p.camera.global_transform=chase

# The avatar solver reads the visual assembly after the player's render
# callback. Never move the physics body, seats or network frame between ticks.
static func render(p,rec: Dictionary):
	if p.game.campaign.paused or p.game.campaign.failure: return
	var fraction=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
	if rec.seat==0:
		if rec.previous_sample!=rec.sample:
			rec.v.visuals.global_transform=rec.previous_sample.interpolate_with(rec.sample,fraction)
		elif rec.v.visuals.transform!=Transform3D.IDENTITY:
			rec.v.visuals.transform=Transform3D.IDENTITY
		var a=rec.previous_parts; var b=rec.parts
		if a!=b:
			rec.v.pose_parts(Vector4(lerp_angle(a.x,b.x,fraction),lerp_angle(a.y,b.y,fraction),lerpf(a.z,b.z,fraction),lerpf(a.w,b.w,fraction)))
	if not p.local: return
	p.camera.global_transform=rec.previous_chase.interpolate_with(rec.chase,fraction)
	if rec.get("cabin")!=null:
		p.camera.cull_mask=rec.mask; p.camera.fov=rec.fov
		var pose=rec.previous_sample.interpolate_with(rec.sample,fraction)
		if rec.v.car: pose=pose*rec.v.hull.transform
		var inside=rec.cabin.active
		var rear=rec.cabin.rear
		rec.cabin.present(p,rec,fraction,pose)
		# Alt, a seat change or a view toggle can land between physics
		# ticks. Do not draw yesterday's instructions over the new lens.
		if inside!=rec.cabin.active or rear!=rec.cabin.rear:
			var gauge=p.game.campaign.rides.gauge
			if is_instance_valid(gauge): gauge.present(rec)

static func clearance(space,q,anchor: Vector3,face: Basis,gap: float) -> float:
	for margin in [Vector3.ZERO,face.x*.17,-face.x*.17,face.y*.106,-face.y*.106]:
		q.from=anchor+margin; q.to=q.from+face.z*gap
		var hit=space.intersect_ray(q)
		if not hit.is_empty(): gap=maxf(.1,q.from.distance_to(hit.position)-.15)
	return gap

# Uniforms normalize total height, not limb proportions. Measure each
# two-link chain on the live rig; never scale an arm or move a footpad.
static func span(e,a: int,b: int,d: int) -> float:
	var joint=e.world_pose(b).origin
	return joint.distance_to(e.world_pose(a).origin)+joint.distance_to(e.world_pose(d).origin)

static func footpad(s: float) -> Vector3:
	return Vector3(s*.155,.247,.057)

static func board_height(e,bones: Dictionary,seat: Vector3,base: Basis) -> float:
	var cap=seat.y
	var hip=e.world_pose(bones.hips).origin
	for side in e.chains:
		var chain=e.chains[side]
		if not chain.has("thigh") or bones[side].leg<=0.: continue
		var offset=base.inverse()*(e.world_pose(chain.thigh).origin-hip)
		var target=footpad(-1. if side=="left" else 1.)
		var delta=seat+offset-target
		var length=bones[side].leg-.013
		var rise=sqrt(maxf(0.,length*length-delta.x*delta.x-delta.z*delta.z))
		cap=minf(cap,target.y+rise-offset.y)
	return cap

static func bind_body(e,rec: Dictionary):
	var rig=e.rig
	var v=rec.v
	var bike=v.motor
	var back=rec.seat==1
	var bones=rec.bones
	e.push.active=false
	if bones.get("rig")!=rig.get_instance_id():
		bones.clear(); bones.rig=rig.get_instance_id()
		for i in rig.get_bone_count():
			var tag=e.actor.Motion.tag(rig.get_bone_name(i))
			if tag in ["hips","spine","head"]: bones[tag]=i
		for side in e.chains:
			var chain=e.chains[side]
			bones[side]={"arm":span(e,chain.arm,chain.forearm,chain.hand),"leg":0.}
			if chain.has("thigh") and chain.has("shin") and chain.has("foot"):
				bones[side].leg=span(e,chain.thigh,chain.shin,chain.foot)
	if not bones.has("hips") or not bones.has("spine"): return
	if v.car:
		CarPose.bind(e,rec)
		return
	var base=v.model.global_transform.orthonormalized()
	var m=v.motion
	var cruise=smoothstep(0.,4.,absf(m.speed))
	var mount=smoothstep(0.,.44,rec.time)
	var action=posture_for(bike,rec.seat)
	var data=Motion.Style.take(action)
	var phase=fposmod(rec.time/Motion.DURATIONS[action],1.)
	var weight=Motion.Style.sample(data.root,phase)
	var leaning=(.13 if back else .31)+.094*cruise+m.pitch if bike else m.pitch*1.25+.061*cruise
	var shift=(.95 if back else .866) if bike else 1.202-.08*cruise-.055*absf(m.tilt)
	var seat=Vector3(0,shift,.717 if back else .267) if bike else Vector3(m.bank*.39,shift,.025+m.pitch*.13)
	# Balance_ID transfers load between the feet. Do not translate a
	# seated rider off a saddle, nor drive either frame from the mocap.
	if not bike:
		seat+=Vector3(-weight.x*.76,weight.y,-weight.z*.52)*mount
	else:
		leaning+=clampf(-weight.z*1.6,-.018,.018)
	var hips=bones.hips
	var parent=rig.get_bone_parent(hips)
	var frame=rig.global_basis if parent<0 else e.world_pose(parent).basis
	var roll=0. if bike else -m.bank*.83
	var from=e.player.global_basis.orthonormalized()
	var posture=base.basis*Basis(Vector3.BACK,roll)*from.inverse()
	e.orient(hips,posture*e.world_pose(hips).basis.orthonormalized())
	if not bike: seat.y=board_height(e,bones,seat,base.basis)
	# Shift over the planted foot before drawing the other leg over the
	# saddle. Solve the free knee above the bench, not through the tank.
	seat.x+=rec.approach*(1.-mount)
	seat.y=lerpf(1.075,seat.y,mount)+sin(PI*mount)*(.146 if bike else .045)
	rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+frame.inverse()*(base*seat-e.world_pose(hips).origin))
	e.orient(bones.spine,Basis(base.basis.x,-leaning)*e.world_pose(bones.spine).basis.orthonormalized())
	if bones.has("head"):
		e.orient(bones.head,Basis(base.basis.x,leaning*.74)*Basis(base.basis.z,m.bank*.7)*e.world_pose(bones.head).basis.orthonormalized())
	e.hand_error=0.; rec.foot_error=0.
	for side in e.chains:
		var arm=e.chains[side]
		var s=-1. if side=="left" else 1.
		if arm.has("foot") and arm.has("shin") and arm.has("thigh"):
			var ankle=Vector3(s*.255,.477,.477) if back else Vector3(s*.252,.366,-.065)
			if not bike: ankle=footpad(s)
			elif not back and s<0:
				var plant=1.-smoothstep(.18,1.42,absf(m.speed))
				if plant>0.:
					# Shorter riders put the boot closer to the engine at a stop
					# instead of hovering above the street or leaving the saddle.
					var rest=Vector3(-.382,.085,.204)
					var thigh=base.affine_inverse()*e.world_pose(arm.thigh).origin
					var vertical=thigh.y-rest.y; var along=thigh.z-rest.z
					var length=bones[side].leg-.006
					var spread=sqrt(maxf(0.,length*length-vertical*vertical-along*along))
					rest.x=clampf(thigh.x-spread,-.382,-.28)
					ankle=ankle.lerp(rest,plant)
			if mount<1.:
				var outside=rec.side==s
				var travel=smoothstep(.48,1.,mount) if outside else smoothstep(.0,.90,mount)
				var step=Vector3(rec.approach+s*.108,.085,seat.z)
				ankle=step.lerp(ankle,travel)
				var lift=sin(PI*travel)
				if not outside and bike:
					ankle.y+=lift*.778; ankle.z+=lift*.225
				else: ankle.y+=lift*.155
			var goal=base*ankle
			e.bend(arm.thigh,arm.shin,arm.foot,goal,base.basis*Vector3(s*(.44 if bike else .15),.48,-1))
			var flat=(rig.global_basis*rig.get_bone_global_rest(arm.foot).basis).orthonormalized()
			e.orient(arm.foot,base.basis*Basis(Vector3.UP,-s*.09)*from.inverse()*flat)
			rec.foot_error=maxf(rec.foot_error,e.world_pose(arm.foot).origin.distance_to(goal))
		if not bike:
			# Compress the recorded wide arm sweep at rest. As the board
			# tips, open the arms and keep the captured left/right timing.
			var hand=Motion.Style.sample(data[side+"_reach"],phase)
			var spread=clampf(.44+.24*cruise+.32*absf(m.tilt),0.,1.)
			var reach=Vector3(-hand.x*spread,hand.y-.225+.14*spread-s*m.bank*.55,-hand.z+s*m.steer*.13)
			var loose=base*(seat+Vector3(s*.27,.0,-.09).lerp(reach,mount))
			var shoulder=e.world_pose(arm.arm).origin
			e.solve(side,shoulder+(loose-shoulder).limit_length(bones[side].arm*.948))
			continue
		if not e.palms.has(side): continue
		var rail=base*Vector3(s*.207,.965,.744) if back else v.steering.get_node("GripL" if s<0 else "GripR").global_position
		var orientation=base.basis if back else v.steering.global_basis.orthonormalized()
		var palm_x=Vector3.DOWN
		var palm_y=Vector3.LEFT*s if back else Vector3.FORWARD
		var palm=orientation*Basis(palm_x,palm_y,palm_x.cross(palm_y))
		var reach=smoothstep(.0,.89,mount)
		var pad=e.push.over_rail(e,side,reach,.018 if back else .019)
		var wrist=rail-palm.x*pad.x-palm.y*pad.y
		if reach<1.: wrist=(base*(seat+Vector3(s*.28,.04,-.27))).lerp(wrist,reach)
		e.reach_with_clavicle(arm,wrist)
		if back:
			# Let the elbows point back along the rails rather than
			# forcing the passenger into the driver's wide steering pose.
			e.bend(arm.arm,arm.forearm,arm.hand,wrist,base.basis*Vector3(s*.43,-.18,.92))
			e.hand_error=maxf(e.hand_error,e.world_pose(arm.hand).origin.distance_to(wrist))
		else: e.solve(side,wrist)
		e.orient(arm.hand,palm*e.palms[side].frame.inverse())
