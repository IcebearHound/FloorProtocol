extends RefCounted
## Caught in the act. The door leaves, victim and assailant use one host
## timeline. Joining a scene never starts a local kill timer.
const RATTLE=.37
const PRY=.53
const REACH=.38
const DRAG=.68
const BLOW=.66
const OPEN=["pry","reach","drag","blow"]
const Grip=preload("res://scripts/campaign/closet_grip.gd")

static func outward(p) -> Vector3:
	return Vector3(-sin(p.hide_yaw),0,-cos(p.hide_yaw))

static func lip(p,rig) -> Vector3:
	var at=p.hide_return
	var axis=outward(p)
	if is_instance_valid(rig):
		at+=axis*axis.dot(rig.global_position-at)
	else: at-=axis*.49
	return at

static func pull_weight(time: float) -> float:
	# A short tug at the collar, a hitch as the shoes catch, then the yank.
	return .21*smoothstep(0.,.16,time)+.79*smoothstep(.21,DRAG,time)

static func stance(p,rig,phase: String,time: float) -> Vector3:
	var axis=outward(p)
	var at=lip(p,rig)
	if phase=="pry": return at+axis*lerpf(.68,.48,smoothstep(.21,PRY,time))
	if phase=="reach": return at+axis*lerpf(.48,.35,smoothstep(0.,REACH,time))
	if phase=="drag": return (at+axis*.35).lerp(p.hide_return+axis*.66,pull_weight(time))
	if phase=="blow": return p.hide_return+axis*(.66-.10*smoothstep(.35,.51,time))
	return at+axis*.68

static func intercept(controller,key: String,body,state: Dictionary,delta: float) -> bool:
	var c=controller.c; var id=int(state.target)
	var s=controller.sessions.get(id,{})
	if not s.has("hunter"): return false
	# The first one to see the slip takes the door. No queued attack or
	# other member of a group can strike through the victim or the leaves.
	body.pursuit.reset(); state.erase("tell"); state.erase("listening")
	if s.hunter!=key:
		body.pursuit.stop(body); return true
	var p=c.game.players[id]
	var goal=stance(p,controller.rig(s.key),s.phase,s.time)
	var axis=outward(p)
	if s.phase in OPEN or s.phase=="rattle":
		# The last step in and the backward pull are paired root motion.
		body.pursuit.stop(body)
		body.global_position=goal
	elif not body.near(goal,.17) or body.hopping:
		body.travel_speed=4.6
		c.five_day.chase_travel(body,goal,delta)
		return true
	else: body.pursuit.stop(body)
	body.rotation.y=atan2(-axis.x,-axis.z)
	return true

static func advance(controller,p,s: Dictionary,rig,delta: float) -> bool:
	var c=controller.c
	var body=c.five_day.actors.get(s.hunter)
	var row=c.model.data.five_day.world.actors.get(s.hunter,{})
	if not is_instance_valid(body) or not row.has("door_hunt") or int(row.target)!=p.peer_id:
		s.erase("hunter"); s.phase="inside"; s.time=0.; p.hide_witnessed=false
		return false
	s.time+=delta
	var inside=s.pocket
	p.yaw=p.hide_yaw; p.hide_look=Vector2.ZERO
	match s.phase:
		"caught":
			var goal=stance(p,rig,s.phase,s.time)
			# An ally may shut a second door after the entry was witnessed.
			# Do not strand the player in a sealed cabinet indefinitely.
			if s.time>=.31 and (body.near(goal,.24) or s.time>=6.):
				s.phase="rattle"
		"rattle":
			if s.time>=RATTLE: s.phase="pry"
		"pry":
			if s.time>=PRY and (not is_instance_valid(rig) or rig.reached_opening(1.)): s.phase="reach"
		"reach":
			if s.time>=REACH: s.phase="drag"
		"drag":
			var weight=pull_weight(s.time)
			p.position=inside.lerp(p.hide_return,weight)
			p.position.y+=.11*sin(PI*weight)
			p.position+=outward(p).cross(Vector3.UP)*.06*sin(TAU*weight)
			if s.time>=DRAG: s.phase="blow"; p.position=p.hide_return
		"blow":
			if s.time>=BLOW:
				controller.sessions.erase(p.peer_id)
				p.hide_cabinet={}; p.hide_witnessed=false; p.pitch=-.26
				p.motion_guard.air_since=-1; p.campaign_pose_history.clear()
				c.survival.emit_feedback(p,"hurt")
				c.vitals.down(p)
				if c.vitals.team_downed(): c.vitals.last_contact=s.hunter
				c.model.save_game()
				return true
	return false

static func age(c,p) -> float:
	return maxf(0.,float(c.public.get("total_time",0))-float(p.hide_cabinet.get("since",0)))

static func view(p):
	var s=p.hide_cabinet; var t=age(p.game.campaign,p)
	var phase=s.phase
	var grab=smoothstep(0.,REACH,t) if phase=="reach" else 1. if phase in ["drag","blow"] else 0.
	var drag=pull_weight(t) if phase=="drag" else 1. if phase=="blow" else 0.
	var windup=smoothstep(0.,.28,t) if phase=="blow" else 0.
	var strike=smoothstep(.36,.51,t) if phase=="blow" else 0.
	var recoil=smoothstep(.54,BLOW,t) if phase=="blow" else 0.
	var lift=sin(PI*drag)
	var bob=1. if p.game.head_bob else 0.
	var jolt=sin(t*60.)*exp(-7.*t) if phase=="rattle" else 0.
	p.camera.position.x=lerpf(float(s.lean),0.,grab)+.014*jolt*bob
	p.camera.position.y=lerpf(float(s.eye),1.49,drag)-.065*grab+.065*lift-.08*recoil
	# Keep the eyes and raised hand in frame until contact, then recoil.
	var pitch=lerpf(.045,.376,drag)-.15*grab+.05*lift+.095*windup-.22*strike-.39*recoil
	p.camera.rotation=Vector3(pitch,bob*.045*lift,bob*(.04*jolt+.115*lift-.18*recoil))
	p.camera.fov=65.+bob*(8.*lift-4.*grab+8.*windup+6.*strike)

static func present(c,body,key: String,state: Dictionary):
	var grip=body.get_meta("closet_grip",null) if body.has_meta("closet_grip") else null
	var p=c.game.players.get(int(state.target))
	var held=is_instance_valid(p) and p.hidden and p.hide_cabinet.get("hunter","")==key
	var phase=p.hide_cabinet.phase if held else ""
	var t=age(c,p) if held else 0.
	face(body,state,phase,t)
	if phase not in ["rattle","pry","reach","drag","blow"]:
		if is_instance_valid(grip): grip.release()
		return
	if not is_instance_valid(grip):
		if not is_instance_valid(body.avatar.skeleton): return
		grip=Grip.new(); grip.attach(body.avatar)
		body.set_meta("closet_grip",grip)
	if grip.phase!=phase:
		match phase:
			"rattle": c.game.sound.spatial("door_pound",body.global_position,-10)
			"pry": c.game.sound.spatial("step_scrape",body.global_position,-15)
			"reach": c.game.sound.spatial("attack_breath",body.global_position,-11)
			"drag":
				c.game.sound.spatial("cloth",p.global_position,-9)
				p.avatar.play_action("hurt",DRAG)
			"blow": c.game.sound.spatial("attack_breath",body.global_position,-13)
	var cabinet=c.wardrobe.cabinets.rig(p.hide_cabinet.key)
	grip.pose(phase,t,p,lip(p,cabinet),cabinet)

# The same face seen at the threshold reappears through the crack. Only
# the assailant's mesh instance changes; ordinary visitors share the skin.
static func face(body,state: Dictionary,phase: String,t: float):
	var avatar=body.avatar; var mesh=avatar.detailed_face
	if not is_instance_valid(mesh): return
	var exposed=state.has("door_hunt")
	if not exposed and not body.has_meta("hunt_face"): return
	var amount=.42 if exposed else 0.
	var mouth=.08 if exposed else 0.
	match phase:
		"caught": amount+=.18*smoothstep(0.,.31,t)
		"rattle": amount=.6+.32*smoothstep(.04,RATTLE,t)
		"pry": amount=.92; mouth=.08+.55*smoothstep(.16,PRY,t)
		"reach": amount=1.; mouth=.63+.37*smoothstep(0.,REACH,t)
		"drag": amount=1.; mouth=1.-.71*smoothstep(.08,DRAG,t)
		"blow": amount=1.; mouth=.29+.71*smoothstep(.12,.43,t)
	if exposed:
		avatar.blink_at=maxf(avatar.blink_at,avatar.clock+.3)
		if not body.has_meta("hunt_face"): body.set_meta("hunt_face",true)
	else: body.remove_meta("hunt_face")
	mesh.set_instance_shader_parameter("thirst",amount)
	mesh.set_instance_shader_parameter("expression",-mouth)
	mesh.set_instance_shader_parameter("blink",-.2*amount)
	mesh.set_instance_shader_parameter("impression",amount if state.get("printing",false) else 0.)
