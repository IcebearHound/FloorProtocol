extends RefCounted
## Presentation follows the host's real rail. Nothing here advances the
## player, changes the active camera or owns a second traversal clock.
const Iron=preload("res://scripts/campaign/drain_ironwork.gd")
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Contacts=preload("res://scripts/campaign/drain_contacts.gd")
var iron: Iron
var frame: Transform3D
var origin: Vector3
var bottom: float
var down: bool
var lead=0.
var facing=0.
var start=Vector2.ZERO
var previous=Vector2.ZERO
var guided=true
var eyes=1.64
var opened=0.
var shut=0.
var pull=0.
var lean=0.
var grip: Node3D
var grip_local=Vector3.ZERO
var grip_offset=Vector3.ZERO
var hips=-1
var spine=-1
var previous_step=0
var sound_delay=0.
var echo=0.
var inspect=0.
var clue=false
var heard=false

func setup(work: Iron,p,points: PackedVector3Array,descending: bool):
	iron=work
	frame=iron.root.global_transform
	origin=frame.affine_inverse()*p.global_position
	bottom=(frame.affine_inverse()*points[1]).y
	down=descending
	lead=.46 if down else 0.
	facing=atan2(frame.basis.z.x,frame.basis.z.z)
	start=Vector2(p.yaw,p.pitch)
	previous=start
	if p.local: eyes=p.camera.position.y
	previous_step=step_at(origin)
	if down:
		# From the opposite jamb the existing red catch is closer than
		# the bail. Both sockets are children of the animated wood.
		grip=iron.leaf
		grip_local=Iron.PULL
		var fittings=p.game.campaign.five_day.hatch_struggle.fittings
		if is_instance_valid(fittings) and is_instance_valid(fittings.catch_handle) and origin.x<0.:
			grip=fittings.catch_handle
			grip_local=Vector3.ZERO
		grip_offset=(frame.affine_inverse()*grip.to_global(grip_local)-origin).slide(Vector3.UP)
		if is_instance_valid(p.equipment) and is_instance_valid(p.equipment.rig):
			var rig=p.equipment.rig
			for i in rig.get_bone_count():
				match p.avatar.Motion.tag(rig.get_bone_name(i)):
					"hips": hips=i
					"spine": spine=i
	# Walk round the open leaf, never through its back. The penultimate
	# point on the rail still belongs to the bathroom floor.
	var rim=frame.affine_inverse()*points[3]
	if rim.z>.36 and absf(rim.x)<.92:
		var x=-.70 if rim.x<0. else .70
		points.insert(3,frame*Vector3(x,rim.y,.18))
		if absf(rim.x)<.64 and rim.z>.50: points.insert(4,frame*Vector3(x,rim.y,rim.z))

func step_at(feet: Vector3) -> int:
	return clampi(floori((Iron.FIRST-feet.y)/Iron.PITCH),-1,Iron.RUNG_COUNT-1)

func advance(c,p,s: Dictionary,dt: float):
	var feet=frame.affine_inverse()*p.global_position
	var stamp=step_at(feet)
	var total=lead+c.access.OPEN_TIME
	var before=opened
	opened=clampf(s.clock/total,0.,1.) if s.phase=="opening" else 1.
	var closing=shut
	shut=clampf(s.clock/c.access.OPEN_TIME,0.,1.) if s.phase=="closing" else 0.
	pull=0.
	lean=0.
	if down and s.phase=="opening":
		var near=1.-smoothstep(.94,1.23,grip_offset.length())
		var lift=s.clock-lead
		lean=near*smoothstep(0.,lead,s.clock)*(1.-smoothstep(.01,.41,lift))
		pull=near*smoothstep(.08,lead,s.clock)*(1.-smoothstep(.28,.59,lift))
	if before<.39 and opened>=.39:
		p.game.sound.spatial("drawer_catch",frame.origin,-13)
	if closing<.87 and shut>=.87:
		p.game.sound.spatial("locker_tap",frame.origin,-10)
	sound_delay=maxf(0.,sound_delay-dt)
	if stamp!=previous_step and sound_delay<=0.:
		var at=frame*Vector3(0,Iron.FIRST-maxi(stamp,0)*Iron.PITCH,Iron.BAR)
		p.game.sound.spatial("step_metal",at,-17 if stamp%2==0 else -20)
		sound_delay=.125
	previous_step=stamp
	dawn(c,p,s,feet,dt)

# The optional photograph can be found just below the second knot. Keep S
# held and it passes overhead. Stopping or looking never delays dismount.
func dawn(c,p,s: Dictionary,feet: Vector3,dt: float):
	var w=c.five_day
	var f=c.public.five_day
	clue=(down and s.phase=="climbing" and f.event=="E-01" and f.done.has("open") and not f.done.has("steps")
		and feet.y<Iron.KNOT-2.04 and feet.y>bottom+1.1 and not c.public.evidence.has("five_borrowed_rung"))
	if clue and not heard:
		heard=true
		p.game.sound.spatial("step_metal",frame*Vector3(0,Iron.KNOT,Iron.BAR),-8)
	if clue or echo>0.:
		echo=move_toward(echo,1. if clue else 0.,dt*2.15)
		iron.answer(echo,s.clock)
	if not p.game.authority: return
	var watching=clue and s.input_age<c.access.INPUT_TIMEOUT and absf(s.input)<.01 and p.pitch>.84 and not p.focus_blocked
	if p.local: watching=watching and not p.game.ui_block and p.game.pointer.gameplay()
	if watching:
		var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
		var eye=feet+Vector3(0,1.55,.045)
		var sight=frame.basis*eye.direction_to(Vector3(0,Iron.KNOT,Iron.BAR))
		watching=forward.dot(sight)>.88
	inspect=inspect+dt if watching else 0.
	if inspect<1.13: return
	inspect=0.
	if w.air.lost.available(c,Path.LADDER) and w.air.lost.record(w,{"kind":Path.LADDER,"up":false,"ending":"alone"}):
		w.commit()

func pose(p):
	var feet=frame.affine_inverse()*p.global_position
	var rim=smoothstep(.0,.78,Vector2(feet.x,feet.z-.08).length()) if feet.y> -1. else 0.
	var seat=smoothstep(.0,.93,opened)*(1.-smoothstep(0.,1.,shut))
	var vertical=smoothstep(.1,1.48,-feet.y)
	var floor_step=clampf((feet.z-.08)/.97,0.,1.) if feet.y<bottom+1. else 0.
	var fall=clampf(1.-(feet.y-bottom)/1.64,0.,1.)
	# Look over the shoulder first. Turn the hips only after the last
	# hand and boot are clear; finish turning during the lid's return.
	var leave=smoothstep(0.,1.,.42*fall+.32*floor_step+.26*shut*floor_step)
	var high=(1.-vertical)*seat
	var toward=atan2(feet.x,feet.z+.21)*rim if rim>.01 else 0.
	var body=lerp_angle(start.x,facing+toward,smoothstep(.0,1.,opened))
	var view=body
	if down:
		view-=PI*leave
		body-=PI*smoothstep(.24,1.,floor_step*(.70+.30*shut))
	if p.local:
		# Only guide an untouched view. Once the player turns, their
		# heading belongs to them, including on release, reversal and exit.
		if absf(angle_difference(previous.x,p.yaw))>.0001 or absf(previous.y-p.pitch)>.0001:
			guided=false
		if guided:
			var look=lerpf(-1.12,-.66,vertical) if down else lerpf(-.89,.56,vertical)
			if down: look=lerpf(look,-.08,leave)
			p.yaw=view
			p.pitch=lerpf(start.y,look,smoothstep(0.,1.,opened))
			if feet.y> -1.: p.pitch=lerpf(p.pitch,-.21,smoothstep(.02,1.,shut))
			previous=Vector2(p.yaw,p.pitch)
		# Settle to the exact walking basis before control is handed back.
		body=lerp_angle(body,p.yaw,smoothstep(.0,1.,shut))
	p.face_yaw(body)
	p.avatar.moving=false
	p.avatar.locomotion="crouch_idle" if maxf(high,lean)>.29 else "idle"
	if not p.local: return
	var height=lerpf(eyes,1.55,smoothstep(.0,1.,opened))-.59*high
	# Give the far edge of the rotating lid enough room when the
	# interaction started on the panel itself, not beside it.
	if down and absf(origin.x)<.58 and absf(origin.z)<.58:
		height+=.24*high*(1.-smoothstep(.82,1.,opened))
	height+=.29*high*smoothstep(.16,.44,feet.z)
	height=lerpf(height,1.04 if p.crouching else 1.64,smoothstep(0.,1.,shut))
	var angle=(feet.y-Iron.FIRST)*PI/Iron.PITCH
	var sway=vertical*(1.-leave)*seat if p.game.head_bob else 0.
	var offset=Vector3(.016*sin(angle)*sway,height+.012*cos(2.*angle)*sway,.045*vertical*(1.-leave)*seat)
	offset-=Vector3(feet.x,0,feet.z)*(.18*rim*high)
	if lean>0.: offset=offset.lerp(Vector3.UP*.81+grip_offset.limit_length(.34),lean)
	p.camera.position=p.global_basis.inverse()*(frame.basis*offset)
	p.camera.rotation=Vector3(p.pitch,wrapf(p.yaw-body,-PI,PI),.012*sin(angle)*sway)

func has_case(p) -> bool:
	var c=p.game.campaign
	return p.inventory.equipped=="evac_toolbox" and c.five_day.evacuation.route.carrying(c.public,p.peer_id)

func hands(p) -> Dictionary:
	var feet=frame.affine_inverse()*p.global_position
	var loaded=has_case(p)
	var pair=Contacts.rungs(frame,feet,loaded)
	if pull>.001 and is_instance_valid(grip):
		var sign_x=-1. if loaded else 1.
		pair[sign_x]=Contacts.grasp(grip.to_global(grip_local),grip.global_basis,pull,1.-pull)
	return pair

func skeleton(eq):
	var pair=hands(eq.player)
	if lean>.001 and hips>=0 and spine>=0 and not pair.is_empty():
		Contacts.kneel(eq,hips,spine,pair.values()[0].at,lean)
	Contacts.solve(eq,frame,pair)

func first_person(arms,dt: float):
	Contacts.show_hands(arms,hands(arms.player),dt)

func release(p):
	if p.local:
		p.face_yaw(p.yaw)
		p.camera.position=Vector3(0,1.04 if p.crouching else 1.64,0)
		p.camera.rotation=Vector3(p.pitch,0,0)
		p.arm_motion.conceal()
	p.update_locomotion()
