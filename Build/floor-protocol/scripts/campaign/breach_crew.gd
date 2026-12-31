extends RefCounted
## The escape is the upper ladder behind the same real lid. It never grants
## a descent ticket or opens the underground gate. Each person has to get to
## the rim. The last one down is the first back up after the footsteps fade.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const Pose=preload("res://scripts/campaign/breach_performance.gd")
const Contacts=preload("res://scripts/campaign/drain_contacts.gd")
const LIP=.7
const GAP=.49
const RISE=1.9
const STEP=1.12
const DEPTH=2.18
const REACH=1.22
const RIM=.94
var _encounter: WeakRef
var b:
	get: return _encounter.get_ref() if _encounter else null
var c
var poses={}
var rail={}
var center=Vector3.INF
var lower=Vector3.INF
var door=Vector3.INF

func setup(owner):
	_encounter=weakref(owner); c=owner.c
	var entry=c.map.get_node("Entrances/"+owner.w.underground.SHAFT)
	center=c.map.to_global(entry.get_meta("climb_top"))
	lower=c.map.to_global(entry.get_meta("climb_bottom"))
	door=owner.film.plan.bath

static func distance(p,point: Vector3) -> float:
	var gap=p.global_position-point
	return Vector2(gap.x,gap.z).length()

func station(p,s: Dictionary) -> String:
	if not c.Layout.in_bathroom(c,p.global_position): return ""
	var near_door=distance(p,door)
	var near_lid=distance(p,center)
	# These two points are only 1.47 m apart. In the overlap look at the
	# door to brace, or turn back towards the lid. Never choose by aim ray:
	# a teammate at the front of the line must not steal the interaction.
	if s.phase=="brace" and near_door<=REACH:
		var to_door=door-p.global_position
		var forward=Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
		if near_lid>RIM or to_door.dot(forward)>.05: return "brace"
	if near_lid<=RIM: return "run"
	return ""

func capture(p,t: float) -> Dictionary:
	return {"home":p.global_position,"yaw":p.yaw,"pitch":p.pitch,"at":t}

func brace(p,s: Dictionary):
	var hand=capture(p,s.time)
	var taken=[]
	for member in s.held.values(): taken.append(member.slot)
	var first=0 if p.global_position.x<door.x else 1
	for row in 4:
		for column in [first,1-first]:
			var slot=row*2+column
			if slot in taken: continue
			hand.slot=slot
			s.held[p.peer_id]=hand
			return

func descend(p,s: Dictionary):
	var start=s.time
	for other in s.runners.values(): start=maxf(start,other.at+GAP)
	var rider=capture(p,s.time)
	rider.at=start
	s.runners[p.peer_id]=rider

static func last_start(s: Dictionary) -> float:
	var t=-INF
	for other in s.runners.values(): t=maxf(t,other.at)
	return t

static func below(s: Dictionary) -> bool:
	return not s.runners.is_empty() and s.time>=last_start(s)+LIP+1.02

static func climb_at(s: Dictionary) -> float:
	return maxf(float(s.changed)+RISE,last_start(s)+LIP+1.1)

static func returned(s: Dictionary) -> bool:
	if s.runners.is_empty(): return s.time-s.changed>=2.1
	return s.time>=climb_at(s)+GAP*(s.runners.size()-1)+2.38

func open_lid():
	if not rail.is_empty(): return
	var cover=b.w.underground.cover
	var layers={}
	# Preserve support for the players still on the floor while the real
	# leaf swings. The scripted climbers do not use walk physics on the rail.
	var support=cover.get_node_or_null("WoodenPanelThickness/AssetCollision")
	var footing=null
	if support is StaticBody3D:
		footing=support.duplicate(0)
		cover.get_parent().add_child(footing)
		footing.global_transform=support.global_transform
	for body in cover.find_children("*","StaticBody3D",true,false):
		layers[body]=body.collision_layer; body.collision_layer=0
	rail={"phase":"opening","clock":0.,"layers":layers,"cover":cover,"animation":cover.get_node("CoverAnimation"),"footing":footing}

func close_lid():
	if rail.is_empty(): return
	if is_instance_valid(rail.cover):
		rail.phase="closing"; rail.clock=LIP; c.access.cover_pose(rail)
		for body in rail.layers:
			if is_instance_valid(body): body.collision_layer=rail.layers[body]
	if is_instance_valid(rail.footing):
		rail.footing.collision_layer=0
		rail.footing.queue_free()
	rail={}

func pose_lid(s: Dictionary,t: float):
	if s.runners.is_empty(): close_lid(); return
	open_lid()
	# Let the real panel settle over the last head. Separate arrivals can
	# lift it again; overlapping riders share a single uninterrupted swing.
	var fraction=0.
	for rider in s.runners.values():
		var age=t-rider.at
		fraction=maxf(fraction,minf(age,2.*LIP+.92-age))
	if s.phase=="quiet":
		var climb=t-climb_at(s)
		var close_at=GAP*(s.runners.size()-1)+1.53
		fraction=maxf(fraction,minf(climb+.36,close_at+LIP-climb))
	var clock=clampf(fraction,0.,LIP)
	rail.phase="opening"; rail.clock=clock
	c.access.cover_pose(rail)

func present(s: Dictionary,t: float,delta: float):
	pose_lid(s,t)
	var p=c.game.local_player
	if not is_instance_valid(p): return
	if s.runners.has(p.peer_id):
		var iron=b.w.underground.iron
		if iron and is_instance_valid(iron.root):
			var frame=iron.root.global_transform
			Contacts.show_hands(p.arm_motion,Contacts.rungs(frame,frame.affine_inverse()*p.global_position,false,1.02),delta)
			return
		var mount=poses.get(p.peer_id,{}).get("mount",0.)
		var drop=center.y-p.global_position.y
		rungs(p,mount,drop,delta)
		return
	if not s.held.has(p.peer_id): return
	var hand=s.held[p.peer_id]
	var pressure=smoothstep(.06,.32,t-hand.at)
	if s.phase=="quiet": pressure*=1.-smoothstep(.25,1.,t-s.changed)
	var side=0.
	if s.phase=="brace" and t>=Beat.cue(s.wave):
		side=float(Beat.direction(s,p.peer_id)-1)*smoothstep(0.,.28,t-Beat.cue(s.wave))
	var drive=Beat.effort(hand,t)
	palms(p,pressure,side,Beat.impact(s,t),drive,delta)

func ready_hands(p,weight: float,delta: float) -> bool:
	var arms=p.arm_motion
	if weight<=0. or c.game.ui_block or p.get_viewport().get_camera_3d()!=p.camera:
		arms.conceal(); return false
	var equipment=p.equipment
	if not is_instance_valid(equipment) or not equipment.palms.has("right"): return false
	arms.stow_for_contact(delta)
	arms.fit_hand(equipment)
	if not is_instance_valid(arms.driver_hand.model): arms.driver_hand.build(p)
	arms.driver_hand.match_sleeve(arms.hand)
	return true

func rungs(p,mount: float,drop: float,delta: float):
	if not ready_hands(p,mount,delta): return
	var arms=p.arm_motion
	var eye=arms.view_camera.global_position
	var plane=Vector3(0,1,-1./arms.view_camera.get_camera_projection().y.y).normalized()
	# Each palm releases and catches the next rung half a stride apart.
	# Anchor in the main camera first; its pitch reverses under the panel.
	var visible=false
	for sign_x in [-1.,1.]:
		var palm=arms.hand if sign_x>0 else arms.driver_hand
		var hand_y=p.global_position.y+1.18+.15*sign_x
		var rung=lower.y+.15
		var cursor=(hand_y-rung)/.60
		var u=fposmod(cursor,1.)
		var release=sin(PI*smoothstep(.32,.69,u))
		rung+=.60*(floorf(cursor)+smoothstep(.32,.69,u))
		if rung>center.y-.08:
			rung=center.y-.06
			release=smoothstep(.0,.4,drop)*release
		var goal=Vector3(center.x+.415-.115*release,rung,center.z+.197*sign_x)
		var point=p.camera.to_local(goal)
		point.x*=sign_x
		if point.z>-.11 or absf(point.y)>-.93*point.z:
			palm.model.hide(); continue
		var factor=p.camera.get_camera_projection().y.y/arms.view_camera.get_camera_projection().y.y
		var at=eye+Vector3(point.x*factor,point.y*factor,point.z)
		var frame=Basis(Vector3.RIGHT,-.94-p.pitch)*Basis(Vector3.BACK,-.08*sign_x)
		palm.model.show()
		palm.place(Transform3D(frame,Vector3(.25,-.42,-.29).lerp(at,mount)),"Clutch",.83-.7*release,true)
		arms.tuck_sleeve(eye,plane,palm)
		if sign_x<0.: palm.model.global_transform=Transform3D(Basis.FLIP_X,Vector3.ZERO)*palm.model.global_transform
		visible=true
	p.held_arms.visible=visible; arms.overlay.visible=visible; arms.set_drawing(visible)

func palms(p,pressure: float,side: float,kick: float,drive: float,delta: float):
	if not ready_hands(p,pressure,delta): return
	var arms=p.arm_motion
	var eye=arms.view_camera.global_position
	var plane=Vector3(0,1,-1./arms.view_camera.get_camera_projection().y.y).normalized()
	# Match both sleeves to the equipped skin. In each right-hand frame
	# the open palm faces the leaf; reflection comes after elbow fitting.
	for sign_x in [-1.,1.]:
		var palm=arms.hand if sign_x>0 else arms.driver_hand
		palm.model.show()
		var bias=side*sign_x
		var weight=drive*(1.+.36*bias)
		var lift=clampf(pressure+(sign_x*.028),0.,1.)
		var palm_at=Vector3(.232+.018*bias,-.082+.038*bias+.013*sign_x-.034*kick,-.526+.096*kick)
		palm_at+=Vector3(.009,.019,.036)*weight
		var target=Vector3(.32,-.51,-.295).lerp(palm_at,lift)
		var frame=Basis(Vector3.BACK,.155+.07*bias)*Basis(Vector3.RIGHT,-.28+.085*kick+.06*weight)
		palm.place(Transform3D(frame,target),"Clutch",.035+.09*absf(kick)+.055*weight,true)
		arms.tuck_sleeve(eye,plane,palm)
		if sign_x<0.: palm.model.global_transform=Transform3D(Basis.FLIP_X,Vector3.ZERO)*palm.model.global_transform
	p.held_arms.show(); arms.overlay.show(); arms.set_drawing(true)

func saved_position(id: int,fallback: Vector3) -> Vector3:
	if b!=null and not b.live.is_empty():
		if b.live.runners.has(id): return b.live.runners[id].home
		if b.live.held.has(id): return b.live.held[id].home
	return fallback

func start_pose(p):
	if poses.has(p.peer_id):
		if poses[p.peer_id].actor.get_ref()==p: return
		release_id(p.peer_id)
	var mod=null
	if not p.local and is_instance_valid(p.avatar.skeleton):
		mod=Pose.new(); mod.attach(p.avatar)
	poses[p.peer_id]={"actor":weakref(p),"camera":p.camera.transform if p.local else Transform3D.IDENTITY,
		"mod":mod,"lamp":p.lamp.visible if p.local else false,"transform":p.avatar.transform}
	p.campaign_pose_history.clear(); p.remote_walk.reset()
	p.avatar.set_meta("refuge_pose",true)
	p.avatar.position=Vector3.ZERO
	if p.local:
		p.consume_jump(); p.arm_motion.conceal(); p.lamp.hide()

func pose(p,s: Dictionary,t: float) -> bool:
	if not is_instance_valid(p.avatar): return false
	start_pose(p)
	var id=p.peer_id
	p.velocity=Vector3.ZERO; p.avatar.moving=false; p.avatar.locomotion="idle"
	if s.runners.has(id):
		on_ladder(p,s,t,s.runners[id])
	elif s.held.has(id):
		at_door(p,s,t,s.held[id])
	elif s.phase=="film":
		# Under the last cut, turn towards the source of the sound. Everyone
		# starts the decision in their own place, not a shared camera position.
		var aim=p.global_position.direction_to(door+Vector3.UP)
		p.yaw=atan2(-aim.x,-aim.z); p.pitch=-.17
		p.rotation.y=p.yaw
		if p.local: p.camera.rotation=Vector3(p.pitch,0,0)
	p.target_yaw=p.yaw
	p.target_pos=p.position
	return true

func at_door(p,s: Dictionary,t: float,hand: Dictionary):
	var weight=smoothstep(0.,.31,t-hand.at)
	var kick=Beat.impact(s,t)
	if s.phase=="quiet": weight*=1.-smoothstep(.28,1.05,t-s.changed)
	var drive=Beat.effort(hand,t)
	var side=drive*float(hand.get("side",0))
	kick*=1.-.36*drive
	var lean=weight*(1.-kick*.11)
	var slot=int(hand.slot)
	var seat=door+Vector3(-.255 if slot%2==0 else .255,0,-.6-.51*floori(slot/2.))
	p.global_position=hand.home.lerp(seat,weight)
	p.yaw=lerp_angle(hand.yaw,PI,weight); p.rotation.y=p.yaw
	p.pitch=lerpf(hand.pitch,-.205,weight)
	if p.local:
		p.camera.position=Vector3(.033*side,1.64-.171*lean+.009*sin(t*8.)-.044*kick-.034*drive,-.092*lean+.055*kick-.042*drive)
		p.camera.rotation=Vector3(p.pitch-.054*kick+.031*drive,.018*kick-.014*side,.009*sin(t*4.)+.026*kick-.021*side)
	else:
		var mod=poses[p.peer_id].mod
		if is_instance_valid(mod): mod.press(door.z-.075-.51*floori(slot/2.),weight,kick,drive,side)

func on_ladder(p,s: Dictionary,t: float,rider: Dictionary):
	var behind=0.
	var level=0
	for other in s.runners.values():
		if other.at>rider.at:
			level+=1
			behind+=smoothstep(0.,GAP,t-other.at)
	var age=t-rider.at
	var mount=smoothstep(.22,LIP,age)
	var full=DEPTH+STEP*behind
	var depth=minf(full,maxf(0.,age-LIP)*2.48)
	if s.phase=="quiet":
		var rise=t-climb_at(s)
		depth=minf(depth,maxf(0.,DEPTH+STEP*level-maxf(0.,rise)*STEP/GAP))
		mount*=1.-smoothstep(.96,1.47,rise-level*GAP)
	var iron=b.w.underground.iron
	var real=iron and is_instance_valid(iron.root)
	var target=center+Vector3(.015,-depth,.022*sin(depth*4.))
	poses[p.peer_id].landing=rider.home
	poses[p.peer_id].mount=mount
	p.global_position=rider.home.lerp(target,mount)
	var heading=iron.root.global_rotation.y if real else -PI*.5
	p.yaw=lerp_angle(rider.yaw,heading,mount)
	p.rotation.y=p.yaw
	p.pitch=lerpf(rider.pitch,lerpf(-.93,.73,smoothstep(.15,2.1,depth)),mount)
	if p.local:
		p.camera.position=Vector3(0,lerpf(1.64,1.04,mount)+.025*sin(depth*11.),0.)
		p.camera.rotation=Vector3(p.pitch,0,mount*.027*sin(depth*6.))
	else:
		p.avatar.locomotion="crouch_idle" if mount>.5 else "idle"
		var mod=poses[p.peer_id].mod
		if is_instance_valid(mod): mod.ladder(center,depth,mount,iron.root if real else null)

func release(p):
	if is_instance_valid(p) and poses.has(p.peer_id): release_id(p.peer_id)

func release_id(id: int):
	if not poses.has(id): return
	var old=poses[id]; poses.erase(id)
	if is_instance_valid(old.mod): old.mod.influence=0.; old.mod.queue_free()
	var p=old.actor.get_ref()
	if not is_instance_valid(p) or not is_instance_valid(p.avatar): return
	p.avatar.remove_meta("refuge_pose")
	if old.has("landing"): p.global_position=old.landing
	p.avatar.transform=old.transform; p.avatar.locomotion="idle"
	p.velocity=Vector3.ZERO; p.target_pos=p.position; p.last_safe=p.position; p.grounded=true
	p.campaign_pose_history.clear(); p.remote_walk.reset()
	if p.local:
		p.camera.transform=old.camera; p.camera.rotation=Vector3(p.pitch,0.,0.)
		p.lamp.visible=old.lamp; p.arm_motion.conceal()
		p.consume_jump()

func restore():
	for id in poses.keys(): release_id(id)
	close_lid()
