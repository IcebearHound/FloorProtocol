extends RefCounted
## Only Lin's free hands, between delivery and the first teaching hold.
## No camera input: a teammate across the counter sees the same addressee.
var active=false
var guest=0
var cue=""
var elapsed=0.
var last=-1.
var yaw=0.
var look=Vector3.INF
var handset=Vector3.ZERO
var door=0.
var stop=0.
var support=0.
var indicate=0.
var nod=0.
var lift=-1.
var contact=Vector3.INF
var wrist_error=INF

func at_desk(people: Dictionary,station: Vector3,receiving: bool,phone_stand: Vector3) -> int:
	var nearest=INF
	var id=0
	for key in people:
		var person=people[key]
		if not is_instance_valid(person) or person.downed or person.hidden or person.captured: continue
		var p=person.global_position-station
		if absf(p.y)>.66: continue
		# The phone is across the lobby, not at Lin's elbow. A caller
		# gets her glance without also attracting people behind a wall.
		var at_phone=phone_stand.is_finite() and person.global_position.distance_squared_to(phone_stand)<.81
		# The passage beyond the back wall is much closer than the counter
		# approach in plan. Do not greet somebody through that wall.
		if not at_phone and (p.x<-.56 or p.z>.22 or p.length_squared()>(13. if receiving else 7.29)): continue
		var distance=person.global_position.distance_squared_to(phone_stand) if at_phone else p.distance_squared_to(Vector3(.41,0,-2.81 if receiving else -1.12))
		if distance<nearest or (distance==nearest and int(key)<id):
			nearest=distance; id=int(key)
	return id

func observe(ward,f: Dictionary,s: Dictionary,home: float):
	var nurse=ward.nurse
	var now=nurse.clock
	var dt=clampf(now-last,0.,.085) if active else 0.
	if not active:
		yaw=home
		look=nurse.to_global(Vector3(0,1.58,1.))
	active=true
	last=now
	var closed=f.done.has("door")
	var people=ward.c.game.players
	var receiving=f.done.has("lane") and not f.done.has("label")
	var phone_stand=Vector3.INF
	if closed and ward.active_key in ["five_medical_phone",ward.Visit.NOTE]:
		var stop_at: Vector3=ward.Survey.get_meta("stations").five_medical_phone[1]
		phone_stand=ward.c.map.get_node("Buildings/B01").to_global(stop_at)
	var id=at_desk(people,nurse.global_position,receiving,phone_stand) if closed or receiving else 0
	var entering=int(s.get("chair_leg",0))>0
	var parked=f.done.has("wheelchair")
	var side=entering and id==0
	var desk=ward.c.targets.five_medical_table.global_position
	var gate=ward.c.targets.five_medical_isolation.global_position
	handset=ward.phone.global_position+Vector3.UP*.063
	var next="receive"
	if side: next="watch" if closed else "steady" if parked else "clear"
	if id: next="receipt" if receiving else "teach" if f.done.has("extension") else "direct"
	if id and ward.active_key in [ward.Visit.NOTE,ward.Visit.KEY]: next="upstairs"
	if next!=cue or guest!=id: elapsed=0.
	cue=next; guest=id
	elapsed+=dt
	door=move_toward(door,float(side and not closed and (not parked or elapsed<1.7)),dt*1.76)
	stop=move_toward(stop,float(cue=="steady" and elapsed<1.7),dt*3.5)
	support=move_toward(support,float(id!=0),dt*2.23)
	# Meet the person first, then look and reach toward the exchange.
	# Never operate it for them or telegraph which line will answer.
	var guide=smoothstep(.54,1.07,elapsed)*(1.-smoothstep(2.57,3.25,elapsed)) if cue=="direct" else 0.
	indicate=move_toward(indicate,guide,dt*3.8)
	nod=0.
	var target=desk
	if side:
		var patient=ward.patient.global_position+Vector3.UP*1.05
		# The near-side palm asks the pusher to slow at the threshold.
		# When he stops, turn toward the voice on the far side of the door.
		target=gate if ward.fittings.active_echo else patient.lerp(gate,stop*smoothstep(.06,.28,elapsed))
	elif id:
		var visitor=people[id]
		var eye=visitor.global_position+Vector3.UP*(1.19 if visitor.crouching else 1.58)
		var glance=smoothstep(.31,.69,elapsed)*(1.-smoothstep(1.48,2.03,elapsed))
		var prop=handset if cue=="direct" else ward.card.global_position
		if receiving: prop=ward.fittings.clinic_card.global_position
		# After 06, look up at the call board over the staircase rather
		# than inviting the player to take a still-inactive medical card.
		elif cue=="upstairs": prop=ward.c.map.get_node("Buildings/B01").to_global(Vector3(-.04,2.245,3.13))
		target=eye.lerp(prop,glance)
		nod=.135*sin(PI*clampf((elapsed-.04)*3.5,0.,1.))
	elif f.done.has("label"):
		target=ward.chair.global_position+Vector3.UP*1.13
	look=look.lerp(target,1.-exp(-dt*11.))
	var toward=1.36 if side else PI*.989 if id else home
	yaw=rotate_toward(yaw,toward,dt*3.22)
	nurse.rotation.y=yaw

func face(h,tilt: float):
	var before=h.world_pose(h.head)
	var direction=h.actor.global_basis.inverse()*(look-before.origin)
	var turn=clampf(atan2(direction.x,direction.z),-1.24,1.24)
	var dip=clampf(atan2(-direction.y,Vector2(direction.x,direction.z).length())*.87+nod,-.31,.74)
	h.orient(h.torso,Basis(Vector3.UP,turn*.32)*h.world_pose(h.torso).basis.orthonormalized())
	var gaze=Basis(Vector3.UP,turn)*Basis(h.actor.global_basis.x.normalized(),dip-tilt)
	h.orient(h.head,gaze*before.basis.orthonormalized())

func pose(h):
	var actor=h.actor
	var axis=actor.global_basis.orthonormalized()
	var brace=smoothstep(0.,1.,support)
	var open=smoothstep(0.,1.,door)
	var halt=smoothstep(0.,1.,stop)
	var tilt=.045+brace*(.162-.081*indicate)
	h.lean(tilt)
	face(h,tilt)
	# Show the lane with an open palm, then fold it upright once the
	# wheels are through. The other hand stays clear of this movement.
	var right=Vector3(-.212,1.046,.161).lerp(Vector3(-.292,1.19,.333),open)
	right=right.lerp(Vector3(-.205,1.339,.379),halt)
	var fingers=Vector3(.26,-.86,.43).lerp(Vector3(-.27,-.26,.93),open)
	fingers=fingers.lerp(Vector3(.067,.989,.117),halt)
	var palm=Vector3.RIGHT.lerp(Vector3.DOWN,open).lerp(Vector3.BACK,halt)
	wrist_error=h.cradle("right",actor.to_global(right),axis*fingers.normalized(),axis*palm.normalized())
	# Brace on the rounded table before raising a hand. The reference
	# is the SAME table surface as the wipe; no invisible prop or second rig.
	var rest=actor.to_global(Vector3(.153,1.079,.233))
	contact=h.card+Vector3(.229,0,.16)
	contact.y=h.table
	var anchor=contact+Vector3.UP*(lift if lift>0. else .058)
	var point=contact+Vector3(-.038,.219,.008)
	var along=Vector3(-.45,-.121,-.885).normalized()
	var gesture=point.direction_to(handset)
	var left=rest.lerp(anchor,brace).lerp(point,indicate)
	left.y+=.104*sin(PI*brace)+.04*sin(PI*indicate)
	var front=(axis*Vector3(-.76,-.5,.392)).lerp(along,brace).lerp(gesture,indicate).normalized()
	var down=(-axis.x).lerp(Vector3.DOWN,brace).normalized()
	var gap=h.cradle("left",left,front,down)
	if brace>=1. and indicate==0. and lift<0.:
		# Sample the skin once, not once per posed frame. All contacts
		# after the nod use this exact same wrist orientation.
		lift=-h.palm_bounds("left",Basis.IDENTITY).position.y
		gap=h.cradle("left",contact+Vector3.UP*lift,along,Vector3.DOWN)
	wrist_error=maxf(wrist_error,gap)
